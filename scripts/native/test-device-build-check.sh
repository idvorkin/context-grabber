#!/usr/bin/env bash
# Story 1511 (bead context-grabber-yfsz): device-build-check.py against a fake deploys ledger and fake pulled session
# logs (a match, the night's mismatch, no session since the install, a build posted over the air, nothing recorded),
# and deploy.sh with a fake BugKit deploy-all and log puller: each installed device in the ledger, then checked.
set -uo pipefail
# Story 1966: this check's fake ladder runs and deploys never reach the real collector (empty is off; unset falls back).
export PIPELINE_TRACES=
# Story 1973: deploy.sh never picks up the real App Store Connect key here; only the key cases below set one.
unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH
export TESTFLIGHT_LOCAL=/nonexistent/testflight.local
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/cg-device-build.XXXXXX")
trap 'rm -rf "$dir"' EXIT
fail=0
out=$dir/out
ok() { echo "ok   device build check: $1"; }
bad() { echo "FAIL device build check: $1"; sed 's/^/     /' "$out"; fail=1; }
has() { if grep -qF -- "$2" "$out"; then ok "$1"; else echo "     wanted: $2"; bad "$1"; fi; }
exits() { if [ "$status" -eq "$2" ]; then ok "$1"; else echo "     wanted exit $2, got $status"; bad "$1"; fi; }

ledger=$dir/deploys.jsonl logs=$dir/logs
entry() { printf '{"at":"%s","app":"context-grabber","device":"%s","sha":"%s","kind":"%s"}\n' "$1" "$2" "$3" "$4" >>"$ledger"; }
session() {  # device file started sha
  mkdir -p "$logs/$1/logs"
  printf '{"app":"2.0.0","branch":"main","device":"x","sha":"%s","started":"%s","t":95,"type":"session_start"}\n{"t":100,"type":"ui"}\n' \
    "$4" "$3" >"$logs/$1/logs/$2"
}
check() { "$here/device-build-check.py" "$@" --ledger "$ledger" --logs "$logs" >"$out" 2>&1; status=$?; }

# The night of 2026-11-22: the ledger said b3e9de18 at 21:27, the iPad ran 5569178f from 22:56.
entry 2026-11-23T05:27:00Z ipad b3e9de18aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa network
session ipad grabber-20261122-212405.jsonl 2026-11-23T05:24:05Z b3e9de18
session ipad grabber-20261122-225645.jsonl 2026-11-23T06:56:45Z 5569178f
check ipad
has "a session on another build after the install is named" "ipad: MISMATCH: the device runs 5569178f"
has "with the build we think, and when" "but the last install was b3e9de18 at 2026-11-23 05:27:00Z by network"
exits "a mismatch exits 1" 1

entry 2026-11-23T06:55:00Z ipad 5569178fbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb network
check ipad
has "the newest session on the last install matches" "ipad: MATCH 5569178f"
exits "a match exits 0" 0

entry 2026-11-23T07:30:00Z ipad 1111111fcccccccccccccccccccccccccccccccc cable
check ipad
has "no session since the install is no session yet, not an older match" "ipad: NO SESSION YET since the install of 1111111f"
exits "no session yet doesn't fail" 0

entry 2026-11-23T08:00:00Z ipad 2222222fdddddddddddddddddddddddddddddddd ota_posted
session ipad grabber-20261123-001000.jsonl 2026-11-23T08:10:00Z 2222222f
check ipad
has "a build posted over the air that the iPad then runs matches" "ipad: MATCH 2222222f (posted over the air"
exits "an over-the-air build doesn't fail" 0

check phone
has "a device with no install recorded is unknown" "phone: UNKNOWN: no install recorded"
exits "unknown doesn't fail" 0

entry 2026-11-23T08:00:00Z phone 3333333feeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee cable
check phone
has "an install with no pulled session is unknown" "phone: UNKNOWN: no session log pulled (run just pull-logs phone)"

# just deploy: a fake deploy-all that installs the iPad and refuses the phone; a fake puller that writes the iPad's
# next session on the installed commit; the check then matches.
repo=$dir/repo logs=$dir/logs2
git init -q "$repo" && git -C "$repo" -c user.email=t@t -c user.name=t commit -q --allow-empty -m one
want=$(git -C "$repo" rev-parse HEAD)
cat >"$dir/deploy-all" <<F
#!/usr/bin/env bash
echo "args: \$*"
echo "== ipad-air-11-inch-m3: installed and launched"
echo "== iphone-17-pro: install failed: error 1"
echo "== iphone-16e: install did not finish within 300 s (device asleep or unreachable?)"
F
cat >"$dir/pull" <<F
#!/usr/bin/env bash
echo "\$*\${DEVICE:+ DEVICE}" >"$dir/pulled"
mkdir -p "$logs/ipad/logs"
sleep 1; printf '{"sha":"%s","started":"%s","type":"session_start"}\n' "${want:0:8}" "\$(date -u +%Y-%m-%dT%H:%M:%SZ)" >"$logs/ipad/logs/grabber-29991231-235959.jsonl"
F
chmod +x "$dir/deploy-all" "$dir/pull"
: >"$dir/deploys2.jsonl"
DEVICE=some-phone DEPLOY_ALL=$dir/deploy-all PULL_LOGS=$dir/pull DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=30 LEAD_TIMES_DEPLOYS=$dir/deploys2.jsonl \
  GRABBER_LOGS=$logs "$here/deploy.sh" --only ipad,phone >"$out" 2>&1
status=$?
has "deploy names devices by their folders" "--only ipad-air-11-inch-m3,iphone-17-pro"
if grep -q "\"device\":\"ipad\",\"sha\":\"$want\",\"kind\":\"network\"" "$dir/deploys2.jsonl"; then ok "the installed device is in the ledger"; else cp "$dir/deploys2.jsonl" "$out"; bad "the installed device is in the ledger"; fi
if grep -q '"device":"phone"' "$dir/deploys2.jsonl"; then cp "$dir/deploys2.jsonl" "$out"; bad "a refused install isn't recorded"; else ok "a refused install isn't recorded"; fi
has "deploy then checks the device's next session" "ipad: MATCH ${want:0:8}"
exits "a deploy that matches exits as deploy-all did" 0
# Story 1915: the check reads only the devices that took the build.
if [ "$(cat "$dir/pulled")" = ipad ]; then ok "deploy reads only the device it installed on, whatever DEVICE says"; else bad "deploy reads only the device it installed on, whatever DEVICE says"; fi

if grep -q 'last log pull' "$out"; then bad "a match shows no pull error"; else ok "a match shows no pull error"; fi
# Story 1982 (bead context-grabber-bt1g): each attempt, per device, in the attempts log beside the ledger: the iPad's
# launch and its check, the phone's failure with its one-word reason.
attempt_has() {  # name, file, python condition on the rows `r`
  if python3 -c 'import json,sys; r=[json.loads(l) for l in open(sys.argv[1]) if l.strip()]; sys.exit(0 if eval(sys.argv[2]) else 1)' "$2" "$3" 2>/dev/null
  then ok "$1"; else cp "$2" "$out" 2>/dev/null; bad "$1"; fi
}
attempt_has "an install's attempt: confirmed by the app's session, launched, with the check's line" "$dir/deploy-attempts.jsonl" \
  "any(x['device']=='ipad' and x['outcome']=='confirmed' and x['launch']=='launched' and x['check'].startswith('ipad: MATCH') and x['pull']=='ok' for x in r)"
attempt_has "a device deploy-all couldn't install: a failed attempt with its reason, not a ledger row" "$dir/deploy-attempts.jsonl" \
  "any(x['device']=='phone' and x['outcome']=='failed' and x['error']=='install' for x in r)"
attempt_has "a device whose install never finished: a failed attempt, error timeout" "$dir/deploy-attempts.jsonl" \
  "any(x['device']=='phone' and x['outcome']=='failed' and x['error']=='timeout' for x in r)"

# Bead context-grabber-9e5c: a Mac asleep while deploy waits for the device's session. BASH_ENV gives deploy.sh a sleep
# that moves its wall clock (SECONDS) on 600 s each poll and sleeps only 0.1 s, as a Mac asleep through each poll leaves
# it. The puller writes the session only on its third pull: a wait timed by wall time stops after the first, unchecked.
printf 'sleep() { command sleep 0.1; SECONDS=$((SECONDS + 600)); }\n' >"$dir/slept.bash"
BASH_ENV=$dir/slept.bash bash -c "sleep 1; [ \$SECONDS -ge 600 ]" || bad "the faked Mac sleep moves the wall clock on"
cat >"$dir/pull-third" <<F
#!/usr/bin/env bash
n=\$(( \$(cat "$dir/pulls" 2>/dev/null || echo 0) + 1 )); echo \$n >"$dir/pulls"
[ \$n -ge 3 ] || exit 0
mkdir -p "$dir/logs5/ipad/logs"
printf '{"sha":"%s","started":"%s","type":"session_start"}\n' "${want:0:8}" "\$(date -u -v+1M +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '+1 min' +%Y-%m-%dT%H:%M:%SZ)" >"$dir/logs5/ipad/logs/grabber-29991231-235959.jsonl"
F
chmod +x "$dir/pull-third"
: >"$dir/deploys5.jsonl"
BASH_ENV=$dir/slept.bash DEPLOY_ALL=$dir/deploy-all PULL_LOGS=$dir/pull-third DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=60 \
  LEAD_TIMES_DEPLOYS=$dir/deploys5.jsonl GRABBER_LOGS=$dir/logs5 "$here/deploy.sh" --only ipad >"$out" 2>&1
status=$?
has "asleep while deploy waits: it checks on until the device's session comes" "ipad: MATCH ${want:0:8}"
# A device that never reports still ends: the wait runs out on uptime.
printf '#!/usr/bin/env bash\nexit 0\n' >"$dir/pull-never" && chmod +x "$dir/pull-never"
: >"$dir/deploys6.jsonl"
BASH_ENV=$dir/slept.bash DEPLOY_ALL=$dir/deploy-all PULL_LOGS=$dir/pull-never DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=2 \
  LEAD_TIMES_DEPLOYS=$dir/deploys6.jsonl GRABBER_LOGS=$dir/logs6 "$here/deploy.sh" --only ipad >"$out" 2>&1
status=$?
has "asleep, no session ever: the wait still ends, unknown" "ipad: UNKNOWN: no session log pulled"

# Story 1919: a pull that fails says why when the check ends without a MATCH.
cat >"$dir/pull-fails" <<F
#!/usr/bin/env bash
echo "a report's words"
echo "pull-logs: no id for the ipad" >&2
exit 1
F
chmod +x "$dir/pull-fails"
: >"$dir/deploys4.jsonl"
DEPLOY_ALL=$dir/deploy-all PULL_LOGS=$dir/pull-fails DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=1 LEAD_TIMES_DEPLOYS=$dir/deploys4.jsonl \
  GRABBER_LOGS=$dir/logs4 /bin/bash "$here/deploy.sh" --only ipad >"$out" 2>&1
status=$?
has "a check with nothing pulled is unknown" "ipad: UNKNOWN: no session log pulled (run just pull-logs ipad)"
has "and the pull's error is shown" "pull-logs: no id for the ipad"
if grep -q "a report's words" "$out"; then bad "but not what it copied"; else ok "but not what it copied"; fi
exits "unknown exits as deploy-all did" 0
attempt_has "an unconfirmed attempt keeps the pull's error, the evidence for 'installed, never reported'" "$dir/deploy-attempts.jsonl" \
  "any(x['outcome']=='unconfirmed' and 'no id for the ipad' in x.get('pull','') for x in r)"

# Story 1982: with two devices installed, one device's pull error stays on its own attempt row, never the other's.
printf '#!/usr/bin/env bash\necho "== ipad-air-11-inch-m3: installed and launched"\necho "== iphone-17-pro: installed and launched"\n' >"$dir/deploy-two" && chmod +x "$dir/deploy-two"
printf '#!/usr/bin/env bash\necho "== ipad: not reachable (asleep?)" >&2\nexit 1\n' >"$dir/pull-ipad-fails" && chmod +x "$dir/pull-ipad-fails"
: >"$dir/deploy-attempts.jsonl"
DEPLOY_ALL=$dir/deploy-two PULL_LOGS=$dir/pull-ipad-fails DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=1 LEAD_TIMES_DEPLOYS=$dir/deploys8.jsonl \
  GRABBER_LOGS=$dir/logs8 /bin/bash "$here/deploy.sh" --only ipad,phone >"$out" 2>&1
attempt_has "two devices, only the iPad's pull fails: the iPad's row has its error" "$dir/deploy-attempts.jsonl" \
  "any(x['device']=='ipad' and 'not reachable' in x.get('pull','') for x in r)"
attempt_has "and the phone's row has a clean pull, not the iPad's error" "$dir/deploy-attempts.jsonl" \
  "any(x['device']=='phone' and x.get('pull')=='ok' for x in r)"

# Story 1980: deploy-all failing before any install (the device locked, exit 79) is a failed attempt per device named.
printf '#!/usr/bin/env bash\necho "building GrabberNative once, for iphone"\nexit 79\n' >"$dir/deploy-locked" && chmod +x "$dir/deploy-locked"
: >"$dir/deploys7.jsonl"
DEPLOY_ALL=$dir/deploy-locked PULL_LOGS=$dir/pull DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=0 LEAD_TIMES_DEPLOYS=$dir/deploys7.jsonl \
  GRABBER_LOGS=$logs /bin/bash "$here/deploy.sh" --only phone >"$out" 2>&1
status=$?
exits "a locked device: deploy exits as deploy-all did" 79
attempt_has "a locked device: a failed attempt, error locked, and no ledger row" "$dir/deploy-attempts.jsonl" \
  "any(x['device']=='phone' and x['outcome']=='failed' and x['error']=='locked' and x['exit']=='79' for x in r) and not open('$dir/deploys7.jsonl').read()"

# Bead context-grabber-hb5y: plain `just deploy` (no options) under macOS's bash 3.2, where set -u fails on an empty
# array; it must reach deploy-all with nothing after the app's name.
: >"$dir/deploys3.jsonl"
DEPLOY_ALL=$dir/deploy-all PULL_LOGS=$dir/pull DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=0 LEAD_TIMES_DEPLOYS=$dir/deploys3.jsonl \
  GRABBER_LOGS=$logs /bin/bash "$here/deploy.sh" >"$out" 2>&1
status=$?
if grep -qx 'args: context-grabber' "$out"; then
  ok "deploy with no options passes deploy-all only the app"
else bad "deploy with no options passes deploy-all only the app"; fi
exits "deploy with no options exits as deploy-all did" 0


# Story 1973: with a usable key, deploy-all (and so BugKit's guard) gets it in the environment; it is never printed.
mkdir -p "$dir/key"
echo 'not a real key' >"$dir/key/AuthKey_FAKE.p8"
cat >"$dir/deploy-all-env" <<'F'
#!/usr/bin/env bash
echo "key in env: ${ASC_KEY_ID:+id}${ASC_ISSUER_ID:+,issuer}${ASC_KEY_PATH:+,path}"
F
chmod +x "$dir/deploy-all-env"
(cd "$repo" && ASC_KEY_ID=FAKEKEY77 ASC_ISSUER_ID=fake-issuer-77 ASC_KEY_PATH="$dir/key/AuthKey_FAKE.p8" \
  DEPLOY_ALL=$dir/deploy-all-env PULL_LOGS=$dir/pull DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=0 \
  LEAD_TIMES_DEPLOYS=$dir/deploys7.jsonl GRABBER_LOGS=$logs /bin/bash "$here/deploy.sh" --only ipad) >"$out" 2>&1
has "a usable key reaches deploy-all" "key in env: id,issuer,path"
has "deploy says it provisions with the key" "provisioning with the App Store Connect key"
if grep -qE 'FAKEKEY77|fake-issuer-77|AuthKey_FAKE' "$out"; then bad "the key's values are never printed"; else ok "the key's values are never printed"; fi
(cd "$repo" && ASC_KEY_ID=FAKEKEY77 ASC_ISSUER_ID=fake-issuer-77 ASC_KEY_PATH="$dir/key/missing.p8" \
  DEPLOY_ALL=$dir/deploy-all-env PULL_LOGS=$dir/pull DEPLOY_REPO=$repo DEPLOY_CHECK_WAIT=0 \
  LEAD_TIMES_DEPLOYS=$dir/deploys8.jsonl GRABBER_LOGS=$logs /bin/bash "$here/deploy.sh" --only ipad) >"$out" 2>&1
has "an unreadable key file passes no key to deploy-all" "key in env: "
if grep -q 'key in env: id' "$out"; then bad "an unreadable key passes nothing"; else ok "an unreadable key passes nothing"; fi
has "and deploy says it provisions with Xcode's Apple ID" "provisioning with Xcode's Apple ID"

exit $fail
