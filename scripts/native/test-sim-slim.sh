#!/usr/bin/env bash
# Story 1627: sim-slim.sh slims a lane simulator with the profile it is given and never fails its caller. Story 1932: the
# profile is the union of committed ones (sim-profiles/), fully slim when none is named (bead context-grabber-c7wt; the
# kit before), and a booted simulator switches in
# place, rebooting only when that doesn't reach the profile. A fake simslim and a fake xcrun record their calls.
set -uo pipefail
unset SIM_SLIM SIMSLIM SIM_PROFILES SIM_PROFILE_DIR
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fails=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }

# The fake: the first `verify` exits $VERIFY (0 in the profile already, 1 not), a later one $VERIFY2 (after the switch
# in place); `on` exits $ON. Every call is appended to calls, and the profile a verify or on was given to profile.
cat >"$tmp/simslim" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$CALLS"
case $1 in
  verify | on) [ "$3" = --profile ] && cp -f "$4" "$PROFILE_COPY" ;;
esac
case $1 in
  verify) if [ -e "$CALLS.verified" ]; then exit "${VERIFY2:-1}"; fi; : >"$CALLS.verified"; exit "${VERIFY:-1}" ;;
  on) exit "${ON:-0}" ;;
esac
EOF
# A fake xcrun too: `simctl list devices booted` lists UDID-1 when BOOTED=1, `simctl bootstatus` exits $BOOT.
cat >"$tmp/xcrun" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  "simctl list devices booted") [ "${BOOTED:-0}" = 1 ] && echo "    iPad (UDID-1) (Booted)"; exit 0 ;;
esac
echo "xcrun $*" >>"$CALLS"
exit "${BOOT:-0}"
EOF
chmod +x "$tmp/simslim" "$tmp/xcrun"
export CALLS=$tmp/calls PROFILE_COPY=$tmp/profile PATH="$tmp:$PATH"
run() { : >"$CALLS"; rm -f "$CALLS.verified" "$PROFILE_COPY"; out=$(SIMSLIM=$tmp/simslim "$here/sim-slim.sh" UDID-1 "$@" 2>&1); status=$?; }
kept() { jq -c '[.except, .keep]' "$PROFILE_COPY"; }

VERIFY=1 ON=0 run
check "with no profile named, a stock simulator runs fully slim (bead context-grabber-c7wt)" \
  '[ "$(kept)" = "[[],[]]" ] && grep -q "^on UDID-1 --profile " "$CALLS" && [ $status -eq 0 ] && [[ $out == *"slimmed UDID-1 to slim (rebooted)"* ]]'

VERIFY=1 ON=0 run kit
check "the kit, named, is story 1627's keep-list" \
  '[ "$(kept)" = "[[\"health\",\"icloud\",\"photos\",\"siri\",\"widgets\"],[\"com.apple.linkd\"]]" ] && [[ $out == *"slimmed UDID-1 to kit (rebooted)"* ]]'
check "the slim's reboot is waited for" '[ "$(tail -1 "$CALLS")" = "xcrun simctl bootstatus UDID-1 -b" ]'

VERIFY=1 run slim
check "slim keeps nothing" '[ "$(kept)" = "[[],[]]" ]'

VERIFY=1 run widgets health
check "two profiles are their union" '[ "$(kept)" = "[[\"health\",\"widgets\"],[\"com.apple.linkd\"]]" ] && [[ $out == *"to health+widgets"* ]]'

: >"$CALLS"; rm -f "$CALLS.verified"
out=$(SIM_PROFILES="widgets,health" SIMSLIM=$tmp/simslim "$here/sim-slim.sh" UDID-1 2>&1)
check "SIM_PROFILES names them when the arguments don't" '[ "$(kept)" = "[[\"health\",\"widgets\"],[\"com.apple.linkd\"]]" ]'

BOOTED=1 VERIFY=1 VERIFY2=0 run widgets
check "a booted simulator switches in place: the kit's other services off, the profile's on, no reboot" \
  'grep -qx "disable UDID-1 health,icloud,photos,siri" "$CALLS" && grep -qx "enable UDID-1 widgets com.apple.linkd" "$CALLS" && ! grep -q -e "^on " -e "^xcrun " "$CALLS" && [[ $out == *"switched UDID-1 to widgets in place"* ]]'

BOOTED=1 VERIFY=1 VERIFY2=0 run slim
check "switching to slim in place turns the whole kit off and nothing on" \
  'grep -qx "disable UDID-1 health,icloud,photos,siri,widgets com.apple.linkd" "$CALLS" && ! grep -q "^enable " "$CALLS"'

BOOTED=1 VERIFY=1 VERIFY2=1 run slim
check "a switch in place that doesn't reach the profile falls back to the reboot" \
  'grep -q "^disable " "$CALLS" && grep -q "^on UDID-1 --profile " "$CALLS" && [[ $out == *"(rebooted)"* ]]'

VERIFY=1 ON=0 BOOT=1 run
check "a simulator that doesn't come back after its slim fails, and says so" \
  '[ $status -ne 0 ] && [[ $out == *"did not boot after its slim"* ]]'

VERIFY=0 run
check "a simulator already in the profile is left alone, and not waited for again" \
  '! grep -q -e "^on " -e "^xcrun " -e "^enable " -e "^disable " "$CALLS" && [ $status -eq 0 ] && [ -z "$out" ]'

VERIFY=1 ON=1 run
check "a failed slim never fails the caller, and says so" \
  '[ $status -eq 0 ] && [[ $out == *"couldn'"'"'t slim UDID-1"* ]] && ! grep -q "^xcrun " "$CALLS"'

run no-such-profile
check "an unknown profile leaves the simulator alone and never fails the caller" \
  '[ $status -eq 0 ] && [[ $out == *"no profile '"'"'no-such-profile'"'"'"* ]] && [ ! -s "$CALLS" ]'

: >"$CALLS"; out=$(SIM_SLIM=0 SIMSLIM=$tmp/simslim "$here/sim-slim.sh" UDID-1 2>&1); status=$?
check "SIM_SLIM=0 skips it" '[ ! -s "$CALLS" ] && [ $status -eq 0 ]'

: >"$CALLS"; out=$(SIMSLIM=$tmp/no-such-simslim "$here/sim-slim.sh" UDID-1 2>&1); status=$?
check "no simslim installed is a quiet no-op" '[ ! -s "$CALLS" ] && [ $status -eq 0 ] && [ -z "$out" ]'

[ "$fails" -eq 0 ] && echo "sim-slim: all passed" || { echo "sim-slim: $fails failed"; exit 1; }
