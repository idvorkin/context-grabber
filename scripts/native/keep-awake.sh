#!/usr/bin/env bash
# Stories 1956, 1957 (bead context-grabber-1rit): keep the Mac awake while work is running. 28 hours of one week were
# "stalled" inside agent calls, and the largest were the Mac asleep (pmset -g log, 2026-12-13).
#
#   keep-awake.sh watch       holds a caffeinate assertion (-i -s: no idle sleep, and no system sleep on power) while
#                             any no-mistakes run is at work (below), in any repo, and lets it go when none is. Each change is a
#                             line in KEEP_AWAKE_LOG (~/tmp/agent/keep-awake.log). Run by launchd (just keep-awake-install).
#   keep-awake.sh install     the LaunchAgent (from the primary checkout); uninstall removes it
#
# The build lanes and host slots hold their own assertion for each job (build-lane.sh, host-lane.sh, story 1957).
# Neither can stop the sleep of a closed lid on battery: macOS sleeps a closed laptop with no external display whatever
# an assertion says; only `sudo pmset -a disablesleep 1` does, which is Igor's call.
# Environment: NO_MISTAKES_STATE (~/.no-mistakes/state.sqlite, read only), CAFFEINATE (caffeinate), KEEP_AWAKE_POLL (30 s).
set -uo pipefail
state=${NO_MISTAKES_STATE:-$HOME/.no-mistakes/state.sqlite}
caff=${CAFFEINATE:-caffeinate}
poll=${KEEP_AWAKE_POLL:-30}
log=${KEEP_AWAKE_LOG:-$HOME/tmp/agent/keep-awake.log}
label=com.idvorkin.pipeline-keep-awake
plist=$HOME/Library/LaunchAgents/$label.plist

say() { mkdir -p "${log%/*}" && printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >>"$log"; }

# A run counts while one of its steps is working (not CI's wait for someone to merge, which can last days), or while it
# has been parked on a decision for under KEEP_AWAKE_PARKED seconds (1800): a run left parked or open for days doesn't
# keep the Mac up.
running() {  # the number of runs at work, or 0 when the daemon's database can't be read
  local n
  n=$(sqlite3 -readonly "$state" "select count(*) from runs r where r.status = 'running' and (
        exists (select 1 from step_results s where s.run_id = r.id and s.status in ('running', 'fixing')
                and s.step_name != 'ci')
        or (r.awaiting_agent_since is not null
            and r.awaiting_agent_since > cast(strftime('%s', 'now') as integer) - ${KEEP_AWAKE_PARKED:-1800}))" \
    2>/dev/null) || n=0
  [[ $n =~ ^[0-9]+$ ]] && echo "$n" || echo 0
}

watch() {
  local holder= n
  trap '[ -n "$holder" ] && kill "$holder" 2>/dev/null; say "released: watcher stopped"; exit 0' TERM INT HUP
  say "watching $state"
  while :; do
    n=$(running)
    if [ "$n" -gt 0 ]; then
      if [ -z "$holder" ] || ! kill -0 "$holder" 2>/dev/null; then
        # -w: the assertion ends with this watcher, whatever stops it.
        "$caff" -i -s -w $$ &
        holder=$!
        say "held: $n run(s) at work (caffeinate $holder)"
      fi
    elif [ -n "$holder" ]; then
      kill "$holder" 2>/dev/null
      wait "$holder" 2>/dev/null
      holder=
      say "released: no run at work"
    fi
    sleep "$poll"
  done
}

install() {
  if [ "$(git rev-parse --absolute-git-dir)" != "$(cd "$(git rev-parse --git-common-dir)" && pwd -P)" ]; then
    echo "keep-awake: install from the primary checkout, not a worktree (a pool slot changes branch or is pruned)" >&2
    exit 1
  fi
  mkdir -p "${plist%/*}" "${log%/*}"
  cat >"$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key><array><string>$PWD/scripts/native/keep-awake.sh</string><string>watch</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>${log%/*}/keep-awake.launchd.log</string>
  <key>StandardErrorPath</key><string>${log%/*}/keep-awake.launchd.log</string>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin</string></dict>
</dict></plist>
PLIST
  launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist"
  echo "keep-awake: watching from $plist; changes in $log"
}

case ${1:-} in
  watch) watch ;;
  running) running ;;
  install) install ;;
  uninstall) launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null; rm -f "$plist" ;;
  *) sed -n '2,/^set /p' "$0" | sed -e '$d' -e 's/^# *//' >&2; exit 2 ;;
esac
