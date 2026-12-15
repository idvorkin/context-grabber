#!/usr/bin/env bash
# Stories 1027-1029: recipe arguments, profile validation, publication and the watcher against a local origin.
set -uo pipefail
# Bead context-grabber-bt1g (D10): this check's fake installs never reach the real collector (empty is off).
export PIPELINE_TRACES=
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit
trap 'rm -rf "$tmp"' EXIT
fails=0
ok() { echo "ok   $1"; }
bad() {
  echo "FAIL $1"
  fails=$((fails + 1))
}
out=$tmp/out
expect() { # <exit> <name> <exit wanted> <text wanted>
  local code=$1 name=$2 want=$3 text=$4
  if [ "$code" = "$want" ] && grep -qF -- "$text" "$out"; then ok "$name"; else
    echo "     exit $code, wanted $want and: $text"
    sed 's/^/     /' "$out"
    bad "$name"
  fi
}
absent() { # <name> <text that must not appear>
  if grep -qF -- "$2" "$out"; then
    sed 's/^/     /' "$out"
    bad "$1"
  else ok "$1"; fi
}
g() { git -c user.name=t -c user.email=t@t "$@"; }

T0=1795000000
origin=$tmp/origin.git
producer=$tmp/producer
repo=$tmp/repo
git init -q --bare -b main "$origin" || exit
git clone -q "$origin" "$producer" 2>/dev/null || exit
mkdir -p "$producer/scripts/native" "$producer/native" "$tmp/bin"
cp -f "$here/ota.sh" "$here/ota-watch.sh" "$here/testflight.sh" "$here/asc-key.sh" "$here/hot.py" "$producer/scripts/native/"
cp -f "$here/../../justfile" "$producer/"
printf 'native/Build/\nscripts/native/ipad-udid.local\n' >"$producer/.gitignore"
printf 'settings:\n  base:\n    DEVELOPMENT_TEAM: TEAM\n    MARKETING_VERSION: "2.0.0"\n' >"$producer/native/project.yml"
cat >"$producer/scripts/native/xcodebuild-log.sh" <<'STUB'
#!/usr/bin/env bash
[ -z "${XCB_ARGS_LOG:-}" ] || printf '%s\n' "$@" >"$XCB_ARGS_LOG"
while [ $# -gt 1 ]; do
  if [ "$1" = -exportPath ]; then
    cp -f "$FAKE_IPA" "$2/GrabberNative.ipa"
    exit
  fi
  shift
done
exit 1
STUB
chmod +x "$producer/scripts/native/xcodebuild-log.sh"
merge() { # <pr> <title> <commit time>
  (
    cd "$producer" &&
    g checkout -q -b "pr$1" &&
    g commit -q --allow-empty -m "work for $1" &&
    g checkout -q main &&
    GIT_COMMITTER_DATE="@$3 +0000" g merge -q --no-ff --no-edit "pr$1" -m "Merge pull request #$1 from someone/pr$1" -m "$2"
  )
}
publish_main() { g -C "$producer" push -q origin main; }
(cd "$producer" && g add -A && GIT_COMMITTER_DATE="@$((T0 - 9000)) +0000" g commit -qm base) &&
  publish_main && git clone -q "$origin" "$repo" || exit 1
base=$(git -C "$repo" rev-parse HEAD)
short=$(git -C "$repo" rev-parse --short HEAD)

fake_id=00008888-0123456789ABCDEF
ota() { (cd "$repo" && just ota "$@") >"$out" 2>&1; }
ota --bogus
expect $? "ota: an unknown argument" 64 "unknown argument --bogus"
ota --help
expect $? "ota: --help" 0 "--check-ipa"
IPAD=$fake_id ota --dry-run
expect $? "ota: the id must come from the local file" 78 "scripts/native/ipad-udid.local"
echo "$fake_id" >"$repo/scripts/native/ipad-udid.local"
IPAD=STALE OTA_HOST=me@box OTA_DIR=builds/here ota --dry-run
expect $? "ota: the dry run names the chosen destination" 0 "copy:    me@box:builds/here/grabber-$short.ipa"
expect 0 "ota: the dry run masks the iPad id from the local file" 0 "the iPad (0000…CDEF)"
absent "ota: the full iPad id stays private" "$fake_id"
ota --check-ipa "$tmp/iPad Builds/none.ipa"
expect $? "ota: the recipe forwards a path with spaces" 66 "$tmp/iPad Builds/none.ipa"
ota --check-ipa
expect $? "ota: --check-ipa needs a path" 64 "needs a path"

# The IPA has a readable app profile and a widget profile. A CRC failure in the widget must reject the whole IPA.
package=$tmp/package
app=Payload/GrabberNative.app
widget=$app/PlugIns/Widgets.appex
mkdir -p "$package/$widget"
for bundle in "$app" "$widget"; do
  cat >"$package/$bundle/embedded.mobileprovision" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Name</key><string>${bundle##*/}</string>
<key>ProvisionedDevices</key><array><string>$fake_id</string></array>
<key>ExpirationDate</key><date>2027-11-20T00:00:00Z</date>
</dict></plist>
PLIST
done
cat >"$package/$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleShortVersionString</key><string>2.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>GitSha</key><string>$short</string>
</dict></plist>
PLIST
cat >"$tmp/bin/security" <<'STUB'
#!/usr/bin/env bash
cat "$4"
STUB
chmod +x "$tmp/bin/security"
ipa=$tmp/complete.ipa
corrupt=$tmp/corrupt.ipa
cp -f /usr/bin/true "$package/$app/GrabberNative"
(cd "$package" && zip -q -0 "$ipa" "$app/GrabberNative" "$app/Info.plist" "$app/embedded.mobileprovision" "$widget/embedded.mobileprovision") || exit
python3 - "$ipa" "$corrupt" "$widget/embedded.mobileprovision" <<'PY' || exit
import struct
import sys
import zipfile
from pathlib import Path

source, dest, entry = sys.argv[1:]
with zipfile.ZipFile(source) as archive:
    offset = archive.getinfo(entry).header_offset
data = bytearray(Path(source).read_bytes())
name_length, extra_length = struct.unpack_from("<HH", data, offset + 26)
data[offset + 30 + name_length + extra_length] ^= 1
Path(dest).write_bytes(data)
PY
PATH="$tmp/bin:$PATH" ota --check-ipa "$ipa"
expect $? "ota: a complete IPA lists the iPad in both profiles" 0 'profile "Widgets.appex" lists the iPad'
absent "ota: the profile check masks the iPad id" "$fake_id"
PATH="$tmp/bin:$PATH" ota --check-ipa "$corrupt"
expect $? "ota: one failed extraction rejects a partially readable IPA" 78 "can't extract and enumerate"

cat >"$tmp/bin/just" <<'STUB'
#!/usr/bin/env bash
# ota archives only: it must never ask testflight for the App Store export (a distribution certificate it can't get
# with a Developer-role key; 2026-12-01). Any other call fails the run.
printf '%s\n' "$*" >>"${JUST_CALLS:-/dev/null}"
[ "$*" = 'testflight --archive-only' ] || exit 1
made=$(scripts/native/testflight.sh --archive-only --dry-run | sed -n 's#^  archive: ##p')/Products/Applications/GrabberNative.app
/bin/mkdir -p "$made" && cp -f /usr/bin/true "$made/"
STUB
cat >"$tmp/bin/mkdir" <<'STUB'
#!/usr/bin/env bash
[ "$*" != "-p $HOME/tmp/agent/notes" ] || exit 1
exec /bin/mkdir "$@"
STUB
cat >"$tmp/bin/scp" <<'STUB'
#!/usr/bin/env bash
dest=${@: -1}
dest=${dest#*:}
echo scp >>"${SCP_CALLS:-/dev/null}"
if [ "${FAIL_COPY:-0}" = 1 ] || { [ "${FAIL_COPY:-0}" = once ] && [ "$(grep -c . "$SCP_CALLS")" = 1 ]; }; then
  printf 'partial' >"$dest"
  exit 1
fi
cp -f "${@: -2:1}" "$dest"
STUB
cat >"$tmp/bin/ssh" <<'STUB'
#!/usr/bin/env bash
if [ "${FAKE_TAILSCALE:-0}" = 1 ]; then
  printf '# Tailscale SSH requires an additional check.\n# To authenticate, visit: https://login.tailscale.com/a/abc123\n' >&2
  exit 255
fi
[ "${FAKE_UNREACHABLE:-0}" = 0 ] || { echo "ssh: connect to host box port 22: Operation timed out" >&2; exit 255; }
exec /bin/sh -c "${@: -1}"
STUB
chmod +x "$tmp/bin/"*
builds="$tmp/iPad's Builds"
mkdir -p "$builds"
published=$builds/grabber-$short.ipa
printf 'known good' >"$published"
run_ota() {
  env -u ASC_KEY_ID -u ASC_ISSUER_ID -u ASC_KEY_PATH TESTFLIGHT_LOCAL="$tmp/no-local" \
    PATH="$tmp/bin:$PATH" OTA_LOCKED=1 OTA_HOST=me@box OTA_DIR="$builds" FAKE_IPA="$1" JUST_CALLS="$tmp/just-calls" \
    OTA_COPY_BACKOFF=0 SCP_CALLS="$tmp/scp-calls" "$repo/scripts/native/ota.sh" >"$out" 2>&1
}
run_ota "$corrupt"
expect $? "ota: the shared profile check also blocks publication" 78 "can't extract and enumerate"
[ "$(cat "$published")" = "known good" ] && ok "ota: validation leaves the published build intact" ||
  bad "ota: validation leaves the published build intact"
: >"$tmp/scp-calls"
FAIL_COPY=1 run_ota "$ipa"
expect $? "ota: a copy that keeps failing fails after three tries" 1 "failed 3 times"
[ "$(grep -c . "$tmp/scp-calls")" = 3 ] && ok "ota: a failed copy is tried three times" ||
  bad "ota: a failed copy is tried three times ($(grep -c . "$tmp/scp-calls"))"
[ "$(cat "$published")" = "known good" ] && ok "ota: interrupted copy leaves the published build intact" ||
  bad "ota: interrupted copy leaves the published build intact"
# Story 1976: a copy that fails once is tried again on the same package, without a second archive.
: >"$tmp/scp-calls" && : >"$tmp/just-calls"
FAIL_COPY=once run_ota "$ipa"
expect $? "ota: a copy that fails once is published on the next try" 0 "try 1 of 3"
[ "$(grep -c . "$tmp/just-calls")" = 1 ] && cmp -s "$published" "$ipa" &&
  ok "ota: the retried copy publishes the one archive" || bad "ota: the retried copy publishes the one archive"
# A pending Tailscale SSH check: found before the archive, its link printed, exit 76; an unreachable Cockpit is 69.
: >"$tmp/just-calls"
FAKE_TAILSCALE=1 run_ota "$ipa"
expect $? "ota: a Tailscale approval stops it with the login link" 76 "open https://login.tailscale.com/a/abc123 on this Mac"
[ ! -s "$tmp/just-calls" ] && ok "ota: nothing is archived while the Cockpit waits for an approval" ||
  bad "ota: nothing is archived while the Cockpit waits for an approval"
FAKE_UNREACHABLE=1 run_ota "$ipa"
expect $? "ota: an unreachable Cockpit is 69, before the archive" 69 "can't reach me@box"
run_ota "$ipa"
expect $? "ota: a complete copy is published" 0 "ota-built: 2.0.0 1 $short $base"
cmp -s "$published" "$ipa" && ok "ota: the published bytes match the complete export" ||
  bad "ota: the published bytes match the complete export"
grep -qx 'testflight --archive-only' "$tmp/just-calls" && ! grep -qv -x 'testflight --archive-only' "$tmp/just-calls" &&
  ok "ota: archives with --archive-only and never asks for the App Store export" ||
  bad "ota: archives with --archive-only and never asks for the App Store export ($(tr '\n' ';' <"$tmp/just-calls"))"

# The App Store Connect key (asc-key.sh): without one the export is unchanged; with one it carries all three flags,
# so a locked Mac doesn't hold it (BugKit's guard, bug-kit story 028), and never prints the key's ids or path.
args_log=$tmp/xcb-args
XCB_ARGS_LOG=$args_log run_ota "$ipa"
expect $? "ota: no key: the export still runs" 0 "provisioning with Xcode's Apple ID"
grep -qx -- '-authenticationKeyPath' "$args_log" && bad "ota: no key: no key flags" || ok "ota: no key: no key flags"
mkdir -p "$tmp/keys" && echo 'not a real key' >"$tmp/keys/AuthKey_FAKE.p8"
XCB_ARGS_LOG=$args_log PATH="$tmp/bin:$PATH" OTA_LOCKED=1 OTA_HOST=me@box OTA_DIR="$builds" FAKE_IPA="$ipa" \
  ASC_KEY_ID=FAKEKEYID9 ASC_ISSUER_ID=fake-issuer-9 ASC_KEY_PATH="$tmp/keys/AuthKey_FAKE.p8" \
  TESTFLIGHT_LOCAL="$tmp/no-local" "$repo/scripts/native/ota.sh" >"$out" 2>&1
expect $? "ota: with a key: the export runs" 0 "provisioning with the App Store Connect key"
want=$(printf '%s\n' -allowProvisioningUpdates -authenticationKeyPath "$tmp/keys/AuthKey_FAKE.p8" \
  -authenticationKeyID FAKEKEYID9 -authenticationKeyIssuerID fake-issuer-9)
[ "$(grep -x -A6 -- -allowProvisioningUpdates "$args_log")" = "$want" ] &&
  ok "ota: with a key: the export carries all three key flags" ||
  bad "ota: with a key: the export carries all three key flags"
absent "ota: with a key: its ids and path are never printed" "FAKEKEYID9"
absent "ota: with a key: the issuer is never printed" "fake-issuer-9"

cat >"$tmp/ota" <<'STUB'
#!/usr/bin/env bash
echo "ota: run" >>"$FAKE_LOG"
if [ "${ADVANCE_MAIN:-0}" = 1 ]; then
  git -C "$PRODUCER" push -q origin main || exit
  git fetch -q origin +refs/heads/main:refs/remotes/origin/main || exit
fi
if [ "${FAKE_OTA_EXIT:-0}" != 0 ]; then
  echo "ota: local-only build error"
  [ "$FAKE_OTA_EXIT" != 76 ] || echo "ota: Tailscale SSH waits for an approval: open https://login.tailscale.com/a/${FAKE_TS_LINK:-xyz789} on this Mac"
  exit "$FAKE_OTA_EXIT"
fi
full=$(git rev-parse refs/remotes/origin/main)
echo "ota-built: 2.0.0 $(git rev-list --count "$full") ${full:0:8} $full 0123456789abcdef me@box:builds/grabber-${full:0:8}.ipa"
STUB
cat >"$tmp/larry" <<'STUB'
#!/usr/bin/env bash
echo "larry $* :: $(cat)" >>"$FAKE_LOG"
exit "${FAKE_POST_EXIT:-0}"
STUB
cat >"$tmp/open" <<'STUB'
#!/usr/bin/env bash
echo "open $*" >>"$FAKE_LOG"
STUB
chmod +x "$tmp/ota" "$tmp/larry" "$tmp/open"
log=$tmp/calls
last=$tmp/state/last-sha
failed=$tmp/state/failed
watch() {
  local at=$1
  shift
  : >"$log"
  PATH="$tmp/bin:$PATH" OTA_LOCKED=1 OTA_WATCH_TEST_DIR=$tmp OTA_NOW=$at FAKE_LOG=$log PRODUCER=$producer \
    "$repo/scripts/native/ota-watch.sh" "$@" >"$out" 2>&1
}

for option in --once --dry-run --quiet --interval; do
  watch "$T0" "$option"
  expect $? "watch: rejects $option" 64 "unknown argument $option"
done
watch "$T0"
expect $? "watch: the first run starts from main" 0 "starting from main at ${base:0:8}"
[ "$(cat "$last")" = "$base" ] && [ ! -s "$log" ] && ok "watch: the first run remembers main without building" ||
  bad "watch: the first run remembers main without building"

# Story 1975: two quiet minutes end a batch.
merge 101 "feat: the first change" $((T0 - 900)) && merge 102 "fix: the second change" $((T0 - 60)) && publish_main || exit
watch "$T0"
expect $? "watch: a one-minute-old remote merge leaves a minute to wait" 0 "60 s remaining"
[ ! -s "$log" ] && ok "watch: no build while the batch is open" || bad "watch: no build while the batch is open"

for code in 75 80; do
  FAKE_OTA_EXIT=$code watch $((T0 + 60))
  expect $? "watch: exit $code defers until the next poll" 0 "trying again at the next poll"
  [ "$(cat "$last")" = "$base" ] && ! grep -q '^larry' "$log" && [ ! -e "$failed" ] &&
    ok "watch: exit $code leaves the checkpoint, the thread and the failures alone" ||
    bad "watch: exit $code leaves the checkpoint, the thread and the failures alone"
done

# Story 1976: a failed publish never stops the watcher. It is written up, the lead is told once, and it is tried again
# later: three times for a build failure, then not until main moves.
head=$(git -C "$origin" rev-parse main)
FAKE_OTA_EXIT=1 watch $((T0 + 60))
expect $? "watch: a failed build doesn't stop the watcher" 0 "the publish failed (exit 1, try 1)"
grep -qF -- "--thread igor2-88g.1620 --id cc-ota-problem-${head:0:8}-1 :: OTA watcher (grabber): can't publish main ${head:0:8}" "$log" &&
  ok "watch: the lead is told of the failure" || { cat "$log"; bad "watch: the lead is told of the failure"; }
grep -qF "ota: local-only build error" "$tmp/state/problems.log" && grep -qF "context: the OTA watcher" "$tmp/state/problems.log" &&
  ok "watch: the problem is written up with its context and the publish's own lines" ||
  bad "watch: the problem is written up with its context and the publish's own lines"
FAKE_OTA_EXIT=1 watch $((T0 + 120))
expect $? "watch: a failed commit waits before its next try" 0 "trying again at"
! grep -q '^ota: run' "$log" && ok "watch: no rebuild at every poll" || bad "watch: no rebuild at every poll"
FAKE_OTA_EXIT=1 watch $((T0 + 700))
expect $? "watch: the second try" 0 "(exit 1, try 2)"
! grep -q '^larry' "$log" && ok "watch: the lead is told only once" || bad "watch: the lead is told only once"
FAKE_OTA_EXIT=1 watch $((T0 + 1400))
expect $? "watch: the third try" 0 "(exit 1, try 3)"
FAKE_OTA_EXIT=1 watch $((T0 + 9000))
expect $? "watch: after three failures it waits for a merge" 0 "waiting for the next merge"
! grep -q '^ota: run' "$log" && ok "watch: three failures, then no more builds of that commit" ||
  bad "watch: three failures, then no more builds of that commit"

# A Tailscale approval: the link reaches the lead, and the watcher keeps trying, at most every two minutes.
merge 103 "feat: the merge racing OTA" $((T0 + 9000)) && publish_main || exit
head=$(git -C "$origin" rev-parse main)
FAKE_OTA_EXIT=76 watch $((T0 + 9200))
expect $? "watch: a Tailscale approval is a problem, not a stop" 0 "open https://login.tailscale.com/a/xyz789 on this Mac"
grep -qF -- "--id cc-ota-problem-${head:0:8}-76 :: OTA watcher (grabber): can't publish main ${head:0:8}: Tailscale SSH waits for an approval" "$log" &&
  grep -qF "https://login.tailscale.com/a/xyz789" "$log" && ok "watch: the lead gets the approval link" ||
  { cat "$log"; bad "watch: the lead gets the approval link"; }
[ "$(grep -c '^open ' "$log")" = 1 ] && grep -qxF "open https://login.tailscale.com/a/xyz789" "$log" &&
  ok "watch: the approval link opens on this Mac" || { cat "$log"; bad "watch: the approval link opens on this Mac"; }
FAKE_OTA_EXIT=76 watch $((T0 + 9330))
expect $? "watch: an approval is checked again two minutes later" 0 "(exit 76, try 2)"
! grep -q '^open ' "$log" && ok "watch: the same link isn't opened again" || bad "watch: the same link isn't opened again"

# A merge that lands while the publish waits for a lane is in the build, and in its log line. Story 1029: a published
# build posts nothing to the thread (as BugKit's watcher, bug-kit #205); only failures do.
merge 104 "feat: landed during the wait" $((T0 + 9300)) || exit
ADVANCE_MAIN=1 watch $((T0 + 9500))
rc=$?
head=$(git -C "$origin" rev-parse main)
expect $rc "watch: the publish's log line names the build and every PR in it, the late one too" 0 \
  "published ${head:0:8}: 2.0.0 (9), with: #104 feat: landed during the wait; #103 feat: the merge racing OTA; #102 fix: the second change; #101 feat: the first change"
! grep -q '^larry' "$log" && [ "$(cat "$last")" = "$head" ] &&
  ok "watch: a published build posts nothing to the thread and records the commit" ||
  { cat "$log"; bad "watch: a published build posts nothing to the thread and records the commit"; }
[ ! -e "$failed" ] && ok "watch: a publish clears the failure" || bad "watch: a publish clears the failure"
# Story 1977: one line per publish, with merge -> /builds.
grep -qF "\"sha\":\"$head\"" "$tmp/state/publishes.jsonl" && grep -qF '"prs":[104,103,102,101]' "$tmp/state/publishes.jsonl" &&
  grep -qF '"newest_merge_to_published_s":200,' "$tmp/state/publishes.jsonl" &&
  grep -qF '"oldest_merge_to_published_s":10400,' "$tmp/state/publishes.jsonl" &&
  ok "watch: the publish log has its PRs and merge -> published" ||
  { cat "$tmp/state/publishes.jsonl"; bad "watch: the publish log has its PRs and merge -> published"; }
# A success post an older watcher left pending is never sent.
printf '%s\ncc-ota-%s\nNew build on /builds: 2.0.0 (9) %s\n' "$head" "${head:0:8}" "${head:0:8}" >"$last"
watch $((T0 + 9560))
expect $? "watch: a pending success post from an older watcher is dropped" 0 "nothing new since ${head:0:8}"
! grep -q '^larry' "$log" && ! grep -q '^ota: run' "$log" &&
  ok "watch: the restart neither posts nor rebuilds" || { cat "$log"; bad "watch: the restart neither posts nor rebuilds"; }
watch $((T0 + 9620))
expect $? "watch: a second restart finds nothing new" 0 "nothing new since ${head:0:8}"
[ ! -s "$log" ] && ok "watch: a published build stays quiet after restart" ||
  bad "watch: a published build stays quiet after restart"

merge 105 "feat: the next batch" $((T0 + 9700)) && publish_main || exit
watch $((T0 + 10000))
expect $? "watch: a batch that ended while no watcher ran builds on the first poll" 0 "with: #105 feat: the next batch"
! grep -qF "#104" "$out" && ! grep -q '^larry' "$log" &&
  ok "watch: the next publish names only its own PRs, and posts nothing" ||
  bad "watch: the next publish names only its own PRs, and posts nothing"

# Story 1975: a build posted by hand (just ota, in the deploys ledger) counts as published: not rebuilt, not posted.
merge 106 "feat: published by hand" $((T0 + 10100)) && publish_main || exit
head=$(git -C "$origin" rev-parse main)
printf '{"at":"x","app":"context-grabber","device":"ipad","sha":"%s","kind":"ota_posted"}\n' "$head" >>"$tmp/ledger.jsonl"
watch $((T0 + 10500))
expect $? "watch: a hand-run publish moves the checkpoint" 0 "was published by hand"
[ "$(cat "$last")" = "$head" ] && ! grep -q '^ota: run' "$log" && ! grep -q '^larry' "$log" &&
  ok "watch: a hand-run publish is neither rebuilt nor posted" ||
  bad "watch: a hand-run publish is neither rebuilt nor posted"

# Story 1976: a new Tailscale approval link opens too; only a link already opened is skipped.
merge 107 "feat: after a new approval" $((T0 + 10600)) && publish_main || exit
FAKE_TS_LINK=new456 FAKE_OTA_EXIT=76 watch $((T0 + 10800))
expect $? "watch: a new approval link" 0 "(exit 76, try 1)"
[ "$(grep -c '^open ' "$log")" = 1 ] && grep -qxF "open https://login.tailscale.com/a/new456" "$log" &&
  ok "watch: a new link opens" || { cat "$log"; bad "watch: a new link opens"; }

# The LaunchAgent: what it runs and that it comes back.
thread='a & <b> thread'
OTA_WATCH_THREAD=$thread watch "$T0" install
expect $? "watch: install writes the LaunchAgent" 0 "wrote"
agent=$tmp/com.idvorkin.ota-watch.grabber.plist
plutil -lint -s "$agent" &&
  [ "$(plutil -extract ProgramArguments.0 raw "$agent")" = "$repo/scripts/native/ota-watch.sh" ] &&
  [ "$(plutil -extract KeepAlive raw "$agent")" = true ] &&
  [ "$(plutil -extract EnvironmentVariables.OTA_WATCH_THREAD raw "$agent")" = "$thread" ] &&
  [[ ":$(plutil -extract EnvironmentVariables.PATH raw "$agent"):" == *":$HOME/.local/bin:"* ]] &&
  ok "watch: the agent runs this watcher, kept alive, with larry on its PATH and its settings as given" ||
  { cat "$agent"; bad "watch: the agent runs this watcher, kept alive, with larry on its PATH and its settings as given"; }
watch "$T0" status
expect $? "watch: status names the last publish" 0 "last publishes:"
[ "$fails" = 0 ] || exit 1
