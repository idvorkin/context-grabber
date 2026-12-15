#!/usr/bin/env bash
# Publishes main over the air after each merge batch, posting only failures to Igor's Cockpit thread (bead context-grabber-omes,
# stories 1029, 1975-1977; docs/DEPLOYING.md). Polls origin/main every 30 s; a batch ends two minutes after its last
# merge. Runs as a LaunchAgent (install) or in the foreground, one watcher per app.
#
# Usage: ota-watch.sh [install | uninstall | status | --help]
#   (none)      watch in the foreground: what the LaunchAgent runs
#   install     the LaunchAgent, from the primary checkout: it starts at login and comes back if it stops
#   uninstall   removes it
#   status      whether it runs, the last publishes and any open problem
#
# Environment (defaults in brackets); another app runs its own watcher by setting the first three at install:
#   OTA_WATCH_APP [grabber]        names the LaunchAgent (com.idvorkin.ota-watch.<app>), the lock and the state folder
#   OTA_WATCH_REPO [this checkout] the app's primary checkout; its origin/main is watched
#   OTA_WATCH_CMD [scripts/native/build-lane.sh run nice -n 10 scripts/native/ota.sh]  the publish, run in the repo:
#       it builds origin/main and prints "ota-built: <version> <build> <short sha> <full sha> …"; exit 75 or 80 is
#       tried again at the next poll, 69 (the Cockpit unreachable), 76 (Tailscale SSH waits for an approval) and 78
#       (a person must act) every OTA_WATCH_RETRY; any other failure three times, then not until main moves
#   OTA_WATCH_THREAD [igor2-88g.1620]  the Cockpit thread for builds and problems
#   OTA_WATCH_QUIET [120] seconds with no merge that end a batch; OTA_WATCH_POLL [30]; OTA_WATCH_RETRY [600]
#   OTA_WATCH_STATE [~/tmp/agent/ota-watch/<app>]  last-sha, failed, publishes.jsonl, problems.log, opened-links,
#       builds/, launchd.log
#   OTA_WATCH_LEDGER [~/tmp/agent/notes/lead-times/deploys.jsonl], OTA_WATCH_LEDGER_APP [context-grabber]: a build
#       posted by hand (kind ota_posted) counts as published, so the watcher never rebuilds or re-announces it
set -uo pipefail
self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
case "${1:-}" in
  -h | --help)
    sed -n '2,/^set /p' "$0" | sed -e '$d' -e 's/^# \{0,1\}//'
    exit 0
    ;;
  '' | install | uninstall | status | _loop | _poll)
    [ $# -le 1 ] || { echo "ota-watch: one command at a time (--help)" >&2; exit 64; }
    [ "${1-x}" != '' ] || { echo "ota-watch: empty argument (--help)" >&2; exit 64; }
    ;;
  *)
    echo "ota-watch: unknown argument $1 (--help)" >&2
    exit 64
    ;;
esac
cmd=${1:-watch}

app=${OTA_WATCH_APP:-grabber}
[[ $app =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || { echo "ota-watch: OTA_WATCH_APP must be letters, digits, . _ -" >&2; exit 64; }
repo=${OTA_WATCH_REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
cd "$repo" || exit 1
state=${OTA_WATCH_STATE:-$HOME/tmp/agent/ota-watch/$app}
ota_cmd=${OTA_WATCH_CMD:-scripts/native/build-lane.sh run nice -n 10 scripts/native/ota.sh}
thread=${OTA_WATCH_THREAD:-igor2-88g.1620}
quiet=${OTA_WATCH_QUIET:-120}
poll_s=${OTA_WATCH_POLL:-30}
retry=${OTA_WATCH_RETRY:-600}
ledger=${OTA_WATCH_LEDGER:-$HOME/tmp/agent/notes/lead-times/deploys.jsonl}
ledger_app=${OTA_WATCH_LEDGER_APP:-context-grabber}
label=com.idvorkin.ota-watch.$app
plist=$HOME/Library/LaunchAgents/$label.plist
lock=$HOME/tmp/agent/locks/ota-watch-$app.lock
larry=larry
opener=open
test_dir=${OTA_WATCH_TEST_DIR:-}
if [ -n "$test_dir" ]; then
  state=$test_dir/state
  lock=$test_dir/watch.lock
  ota_cmd=$test_dir/ota
  larry=$test_dir/larry
  opener=$test_dir/open
  ledger=$test_dir/ledger.jsonl
  plist=$test_dir/$label.plist
fi
last_file=$state/last-sha
failed_file=$state/failed
mkdir -p "$state/builds" || exit

now() {
  if [ -n "$test_dir" ]; then echo "$OTA_NOW"; else date +%s; fi
}
say() { echo "ota-watch $(date '+%F %H:%M:%S'): $*"; }
iso() { date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ; }

# "#1231 feat(native): search Larry's asks …; #1230 …": each merge's PR number and title (a GitHub merge commit's
# subject names the PR; the first line of its body is the PR's title), newest first.
titles() { # <from> <to>
  local h subject title n out=""
  for h in $(git log --merges --first-parent --format=%H "$1..$2"); do
    subject=$(git log -1 --format=%s "$h")
    title=$(git log -1 --format=%b "$h" | sed -n '/./{p;q;}')
    n=$(sed -n 's/^Merge pull request \(#[0-9][0-9]*\).*/\1/p' <<<"$subject")
    [ -n "$title" ] || title=$subject
    out="$out${out:+; }${n:+$n }$title"
  done
  echo "$out"
}

save_checkpoint() {
  printf '%s\n' "$@" >"$last_file.tmp" && mv -f "$last_file.tmp" "$last_file"
}

announce() { # <full commit> <post id> <message>
  if printf '%s\n' "$3" | "$larry" post --thread "$thread" --id "$2" >/dev/null; then
    save_checkpoint "$1" || return
    say "posted the build of ${1:0:8}"
  else
    say "the post $2 failed; trying again at the next poll"
  fi
}

# Story 1975: the newest build posted to /builds by hand (`just ota`, kind ota_posted in the deploys ledger), when it
# is newer than <last> and on main up to <head>, so a hand-run build is never rebuilt or announced again.
newer_by_hand() { # <last> <head>
  local sha
  [ -r "$ledger" ] || return 0
  sha=$(grep -F "\"app\":\"$ledger_app\"" "$ledger" | grep -F '"kind":"ota_posted"' | tail -1 |
    sed -n 's/.*"sha":"\([0-9a-f]\{7,40\}\)".*/\1/p')
  [ -n "$sha" ] && git cat-file -e "$sha^{commit}" 2>/dev/null || return 0
  sha=$(git rev-parse "$sha^{commit}") || return 0
  [ "$sha" != "$1" ] || return 0
  git merge-base --is-ancestor "$sha" "$2" 2>/dev/null || return 0
  [ -z "$1" ] || git merge-base --is-ancestor "$1" "$sha" 2>/dev/null || return 0
  echo "$sha"
}

# Story 1977: one line per publish: when each of its merges landed, when the publish started and when it reached
# /builds, so merge -> published is measured, not guessed.
log_publish() { # <from> <to> <version> <build> <started> <published>
  local times first newest n prs
  times=$(git log --merges --first-parent --format=%ct "$1..$2")
  n=$(grep -c . <<<"$times")
  first=$(sort -n <<<"$times" | head -1)
  newest=$(sort -n <<<"$times" | tail -1)
  prs=$(git log --merges --first-parent --format=%s "$1..$2" | sed -n 's/^Merge pull request #\([0-9][0-9]*\).*/\1/p' |
    paste -sd, -)
  [ -n "$first" ] || first=$5 newest=$5
  printf '{"at":"%s","app":"%s","sha":"%s","version":"%s","build":"%s","prs":[%s],"merges":%s,"oldest_merge":"%s","newest_merge":"%s","started":"%s","published":"%s","quiet_s":%s,"newest_merge_to_published_s":%s,"oldest_merge_to_published_s":%s,"build_s":%s}\n' \
    "$(iso "$6")" "$app" "$2" "$3" "$4" "$prs" "$n" "$(iso "$first")" "$(iso "$newest")" "$(iso "$5")" "$(iso "$6")" \
    "$quiet" $(($6 - newest)) $(($6 - first)) $(($6 - $5)) >>"$state/publishes.jsonl"
  say "published ${2:0:8}: newest merge -> /builds $(($6 - newest)) s, oldest $(($6 - first)) s, build $(($6 - $5)) s ($n merges)"
}

# Story 1976: a Tailscale approval link opens in this Mac's browser, once per link, so approving it is one click here.
# A link is remembered only once it opened, so one that failed to open is tried again at the next retry.
open_link() { # <url>
  local opened=$state/opened-links
  [ -n "$1" ] || return 0
  ! grep -qxF -- "$1" "$opened" 2>/dev/null || return 0
  if "$opener" "$1" >/dev/null 2>&1; then
    printf '%s\n' "$1" >>"$opened"
    say "opened the Tailscale approval link $1 on this Mac"
  else
    say "couldn't open $1 on this Mac; the lead has it on $thread"
  fi
}

# Story 1976: a publish that failed is remembered by the commit it was for, written up as a copyable problem, and told
# to the lead once; it is tried again later rather than at every poll, and a new merge starts afresh.
fail() { # <head> <exit> <log>
  local head=$1 rc=$2 log=$3 attempts=1 at next reason url detail problem f_head f_rc f_attempts
  at=$(now)
  if [ -s "$failed_file" ]; then
    read -r f_head f_rc f_attempts _ <"$failed_file"
    [ "$f_head" != "$head" ] || [ "$f_rc" != "$rc" ] || attempts=$((f_attempts + 1))
  fi
  case $rc in
    76)
      url=$(grep -o 'https://login\.tailscale\.com/[^[:space:]]*' "$log" | tail -1)
      reason="Tailscale SSH waits for an approval before the Cockpit takes the package: open ${url:-the login link} on this Mac"
      next=$((at + (retry < 120 ? retry : 120)))
      ;;
    69) reason="the Cockpit can't be reached" next=$((at + retry)) ;;
    78) reason="a person must act (the Xcode account, the profile or the iPad's id)" next=$((at + retry)) ;;
    *)
      reason="the publish failed"
      if [ "$attempts" -lt 3 ]; then next=$((at + retry)); else next=0; fi
      ;;
  esac
  printf '%s %s %s %s\n' "$head" "$rc" "$attempts" "$next" >"$failed_file.tmp" && mv -f "$failed_file.tmp" "$failed_file"
  detail=$(grep -E '^(ota|ota-build|build-lane|ota-watch)[^ ]*: |error' "$log" | tail -8)
  problem="OTA watcher ($app): can't publish main ${head:0:8}: $reason (exit $rc, try $attempts)
context: the OTA watcher in $repo, publishing origin/main $head after a merge batch, with: $ota_cmd
state: next try $([ "$next" = 0 ] && echo "after the next merge" || echo "at $(iso "$next")"); the full output is $log
${detail}"
  { echo "--- $(iso "$at")"; echo "$problem"; } >>"$state/problems.log"
  say "$reason (exit $rc, try $attempts); written up in $state/problems.log"
  if [ "$attempts" = 1 ]; then
    printf '%s\n' "$problem" | "$larry" post --thread "$thread" --id "cc-ota-problem-${head:0:8}-$rc" >/dev/null ||
      say "telling the lead on $thread failed; the problem is in $state/problems.log"
  fi
  [ "$rc" != 76 ] || open_link "$url"
}

poll() {
  local head last="" post_id="" message="" newest remaining hand f_head f_rc f_attempts f_next
  if [ -s "$last_file" ]; then
    {
      IFS= read -r last
      IFS= read -r post_id
      IFS= read -r message
    } <"$last_file"
    if [ -n "$post_id" ]; then
      announce "$last" "$post_id" "$message"
      return
    fi
  fi

  git fetch -q origin +refs/heads/main:refs/remotes/origin/main 2>/dev/null || {
    say "can't fetch origin/main; trying again at the next poll"
    return 0
  }
  head=$(git rev-parse refs/remotes/origin/main) || return
  hand=$(newer_by_hand "$last" "$head")
  if [ -n "$hand" ]; then
    save_checkpoint "$hand" || return
    say "${hand:0:8} was published by hand; counting from it"
    last=$hand
  fi
  if [ -z "$last" ]; then
    save_checkpoint "$head" || return
    say "starting from main at ${head:0:8}; the next merge batch builds"
    return 0
  fi

  newest=$(git log --merges --first-parent --format=%ct -1 "$last..$head") || return
  if [ -z "$newest" ]; then
    [ -z "$test_dir" ] || say "nothing new since ${last:0:8}"
    return 0
  fi
  remaining=$((quiet - ($(now) - newest)))
  if [ "$remaining" -gt 0 ]; then
    say "a batch is open: $remaining s remaining before the build, if no other merge comes"
    # Story 1975: the Mac stays awake until the batch is built (the build lane holds its own assertion after that).
    [ -n "$test_dir" ] || ! command -v caffeinate >/dev/null || { caffeinate -i -s -t $((remaining + poll_s + 60)) >/dev/null 2>&1 & }
    return 0
  fi
  if [ -s "$failed_file" ]; then
    read -r f_head f_rc f_attempts f_next <"$failed_file"
    if [ "$f_head" = "$head" ]; then
      if [ "$f_next" = 0 ]; then
        say "${head:0:8} failed $f_attempts times (exit $f_rc); waiting for the next merge ($state/problems.log)"
        return 0
      elif [ "$(now)" -lt "$f_next" ]; then
        say "${head:0:8} failed (exit $f_rc); trying again at $(iso "$f_next")"
        return 0
      fi
    fi
  fi
  build "$last" "$head"
}

build() { # <last> <head>
  local last=$1 head=$2 out rc line version num sha full post_id message started
  started=$(now)
  out=$state/builds/${head:0:12}-$(date +%Y%m%d-%H%M%S).log
  say "the batch is done; publishing main (${head:0:8}; $out)"
  bash -c "$ota_cmd" </dev/null 2>&1 | tee "$out"
  rc=${PIPESTATUS[0]}
  line=$(grep '^ota-built: ' "$out" | tail -1)
  case "$rc" in
    0) ;;
    75 | 80)
      say "the publish was deferred (exit $rc); trying again at the next poll"
      return 0
      ;;
    *)
      fail "$head" "$rc" "$out"
      return 0
      ;;
  esac
  read -r _ version num sha full _ <<<"$line"
  # The publish builds main as it is when it starts (story 1975): a merge that came while it waited for a lane is in it.
  if ! [[ "$full" =~ ^[0-9a-f]{40}$ ]] || ! git cat-file -e "$full^{commit}" 2>/dev/null ||
    ! git merge-base --is-ancestor "$last" "$full" 2>/dev/null; then
    echo "ota-watch: the publish reported no build of main after ${last:0:8} (its line: ${line:-none})" >>"$out"
    fail "$head" 1 "$out"
    return 0
  fi
  rm -f "$failed_file"
  log_publish "$last" "$full" "$version" "$num" "$started" "$(now)"
  post_id=cc-ota-$sha
  message="New build on /builds: $version ($num) $sha, with: $(titles "$last" "$full")"
  save_checkpoint "$full" "$post_id" "$message" || return
  announce "$full" "$post_id" "$message"
}

primary_checkout() {
  [ "$(git rev-parse --absolute-git-dir)" = "$(cd "$(git rev-parse --git-common-dir)" && pwd -P)" ]
}

xml() { # <text>: escaped for a plist string
  sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' <<<"$1"
}
install() {
  local var env=""
  if ! primary_checkout || ! (cd "$(dirname "$self")" && primary_checkout); then
    echo "ota-watch: install from the primary checkout, not a worktree (a pool slot changes branch or is pruned)" >&2
    exit 1
  fi
  for var in OTA_WATCH_APP OTA_WATCH_REPO OTA_WATCH_CMD OTA_WATCH_THREAD OTA_WATCH_QUIET OTA_WATCH_POLL OTA_WATCH_RETRY \
    OTA_WATCH_STATE OTA_WATCH_LEDGER OTA_WATCH_LEDGER_APP; do
    [ -z "${!var:-}" ] || env="$env<key>$var</key><string>$(xml "${!var}")</string>"
  done
  mkdir -p "${plist%/*}" || exit
  cat >"$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$(xml "$label")</string>
  <key>ProgramArguments</key><array><string>$(xml "$self")</string></array>
  <key>WorkingDirectory</key><string>$(xml "$repo")</string>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>120</integer>
  <key>StandardOutPath</key><string>$(xml "$state/launchd.log")</string>
  <key>StandardErrorPath</key><string>$(xml "$state/launchd.log")</string>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>/opt/homebrew/bin:$(xml "$HOME")/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>$env</dict>
</dict></plist>
PLIST
  [ -z "$test_dir" ] || { echo "ota-watch: wrote $plist"; return 0; }
  launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist" || exit
  echo "ota-watch: $label watches origin/main of $repo; its log is $state/launchd.log (just ota-watch status)"
}

status() {
  local f_head f_rc f_attempts f_next
  if [ -z "$test_dir" ]; then
    launchctl print "gui/$(id -u)/$label" 2>/dev/null | grep -E '^[[:space:]]*(state|pid|last exit code) =' | sed 's/^[[:space:]]*/service: /' ||
      echo "service: not installed ($label)"
  fi
  [ -s "$last_file" ] && echo "last built: $(head -1 "$last_file")"
  if [ -s "$state/publishes.jsonl" ]; then
    echo "last publishes:"
    tail -3 "$state/publishes.jsonl" | sed 's/^/  /'
  fi
  if [ -s "$failed_file" ]; then
    read -r f_head f_rc f_attempts f_next <"$failed_file"
    echo "open problem: ${f_head:0:8} exit $f_rc, $f_attempts tries; the write-up is the end of $state/problems.log"
  fi
  [ ! -s "$state/launchd.log" ] || { echo "log ($state/launchd.log):"; tail -5 "$state/launchd.log" | sed 's/^/  /'; }
}

case $cmd in
  install) install; exit ;;
  uninstall)
    launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null || true
    rm -f "$plist"
    echo "ota-watch: removed $label"
    exit 0
    ;;
  status) status; exit 0 ;;
  _poll) poll; exit ;;
esac

if [ -n "$test_dir" ]; then
  poll
  exit
fi
if [ -z "${OTA_WATCH_LOCKED:-}" ]; then
  mkdir -p "$(dirname "$lock")" || exit
  OTA_WATCH_LOCKED=1 lockf -k -t 0 "$lock" "$self" _loop
  rc=$?
  [ "$rc" = 75 ] && echo "ota-watch: another $app watcher is running (the lock $lock; the service? just ota-watch status)" >&2
  exit "$rc"
fi
say "watching origin/main of $repo every $poll_s s; a batch ends $quiet s after its last merge"
while :; do
  # A fresh process each poll: the publish fast-forwards this checkout, and the next poll runs the watcher it brought.
  "$self" _poll || say "the poll stopped with exit $?; polling again"
  sleep "$poll_s"
done
