#!/usr/bin/env bash
# Story 1940 (bead context-grabber-f36q): scripts/native/host-checks.sh on stand-in checks: never more at once than it is
# given, every check run and its output whole, the slowest of the last run first, the times kept, a failure named at the
# end and failing the run, and a stopped run leaving none of its checks (or what they started) running.
set -uo pipefail
# Bead context-grabber-19i4: no spans from this check's jobs to the real collector (empty is off; unset falls back).
export PIPELINE_TRACES=
cd "$(dirname "$0")/../.."
runner=$PWD/scripts/native/host-checks.sh
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cg-host-checks-test.XXXXXX")
bg= other=
cleanup() {
  local pidfile
  for pidfile in "$tmp/grandchild" "$tmp/independent"; do
    [ ! -s "$pidfile" ] || kill -KILL "$(cat "$pidfile")" 2>/dev/null
  done
  [ -z "$bg" ] || kill -TERM "$bg" 2>/dev/null
  [ -z "$other" ] || kill -TERM "$other" 2>/dev/null
  wait
  rm -rf "$tmp"
}
trap cleanup EXIT
unset HOST_CHECK_JOBS HOST_CHECK_TIMES HOST_LANES HOST_LANE HOST_LANE_HELD
# Each check takes a host slot: these take theirs in a lock folder of their own, never this Mac's.
export BUILD_LOCK_DIR=$tmp/locks HOST_LANE_POLL=0.1
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else echo "     wanted: $3"; echo "     got:    $2"; bad "$1"; fi; }
# Waits for what comes; 300 s is a guard only a hang reaches (bead context-grabber-srvp).
until_() { local i; for ((i = 0; i < 3000; i++)); do eval "$1" && return 0; sleep 0.1; done; return 1; }

# A stand-in check: marks itself running, records how many are, says two lines with a pause between, and leaves.
run=$tmp/running
mkdir -p "$run"
cat >"$tmp/check" <<'F'
#!/usr/bin/env bash
mkdir "$RUN/$1"; ls "$RUN" | wc -l | tr -d " " >>"$RUN.peaks"; echo "$1" >>"$RUN.starts"
echo "first line of $1"; sleep 0.3; echo "second line of $1"
rmdir "$RUN/$1"
exit "${2:-0}"
F
chmod +x "$tmp/check"
export RUN=$run
list() { local c; for c in "$@"; do echo "$tmp/check $c"; done; }

# --- six checks, two at a time
out=$( { echo "# a comment"; echo; list a b c d e f; } | HOST_CHECK_JOBS=2 HOST_CHECK_TIMES=$tmp/times "$runner")
status=$?
is "six passing checks: exit 0" "$status" 0
is "all six ran" "$(wc -l <"$run.starts" | tr -d ' ')" 6
is "never more than two at once" "$(sort -n "$run.peaks" | tail -1)" 2
# A host slot can be claimed after the availability probe. If lockf reports "already locked", host-lane retries.
# Ignore that diagnostic when checking that both lines from the check appear together.
is "each check's output whole, under its own line" \
  "$(grep -v '^lockf: .*: already locked$' <<<"$out" | grep -A2 -F -- "── ok   $tmp/check c" | tail -2 | tr '\n' '|')" \
  "first line of c|second line of c|"
grep -qE '^host-checks: 6 check\(s\), 0 failed, in [0-9]+ s \(2 at a time\)$' <<<"$out" && ok "and the totals said last" ||
  bad "the totals: $(tail -1 <<<"$out")"
is "the times are kept, one a check" "$(cut -f2 "$tmp/times" | sort | tr '\n' ' ')" \
  "$(list a b c d e f | sort | tr '\n' ' ')"

# --- each check in a host slot: two slots hold the run to two at once though four may start, and a check that takes a
# slot itself runs in its own
rm -f "$run.peaks" "$run.starts"
list a b c d | HOST_LANES=2 HOST_CHECK_JOBS=4 HOST_CHECK_TIMES=off "$runner" >/dev/null
is "two host slots: never more than two running" "$(sort -n "$run.peaks" | tail -1)" 2
is "and all four ran" "$(wc -l <"$run.starts" | tr -d ' ')" 4
out=$(echo "scripts/native/host-lane.sh run bash -c 'echo nested in \$HOST_LANE'" | HOST_LANES=1 HOST_CHECK_TIMES=off \
  HOST_LANE_WAIT=5 "$runner" 2>&1)
is "a check that takes a slot runs in the one it holds, not waiting on a second" "$?" 0
grep -qx "nested in 1" <<<"$out" && ok "and it is that slot" || bad "the nested check said: $out"

# --- the slowest of the last run first
printf '0\t%s\n50\t%s\n' "$tmp/check b" "$tmp/check c" >"$tmp/times"
rm -f "$run.starts"
list a b c | HOST_CHECK_JOBS=1 HOST_CHECK_TIMES=$tmp/times "$runner" >/dev/null
is "the last run's slowest starts first, the rest in their order" "$(tr '\n' ' ' <"$run.starts")" "c a b "

# --- one fails: the others still run, the run fails, and the end names it
rm -f "$run.starts"
out=$(printf '%s\n' "$tmp/check a" "$tmp/check b 3" "$tmp/check c" | HOST_CHECK_JOBS=2 HOST_CHECK_TIMES=off "$runner")
status=$?
is "a failing check fails the run" "$status" 1
is "and every other check still ran" "$(wc -l <"$run.starts" | tr -d ' ')" 3
is "the last line names it and its exit" "$(tail -1 <<<"$out")" "FAIL $tmp/check b 3 (exit 3)"
grep -qF -- "── FAIL $tmp/check b 3 (exit 3," <<<"$out" && ok "and its output is under a FAIL line" || bad "no FAIL line over its output"
[ ! -e off ] && ok "HOST_CHECK_TIMES=off keeps no times" || bad "HOST_CHECK_TIMES=off wrote times"

# --- story 1942: cancellation stops even a child that ignores TERM, and leaves a second run alone.
cat >"$tmp/hang" <<'F'
#!/usr/bin/env bash
(
  if [ "$2" = resistant ]; then trap '' TERM; fi
  # Publish the PID only after setting the signal disposition. exec keeps that PID and an ignored TERM.
  exec bash -c 'echo "$$" >"$1"; exec sleep 3600' _ "$1"
) &
wait
F
chmod +x "$tmp/hang"
HOST_LANES=2 HOST_CHECK_JOBS=1 HOST_CHECK_TIMES=off "$runner" >/dev/null 2>"$tmp/other-err" \
  <<<"$tmp/hang $tmp/independent ordinary" &
other=$!
HOST_LANES=2 HOST_CHECK_JOBS=1 HOST_CHECK_TIMES=off "$runner" >/dev/null 2>"$tmp/stop-err" \
  <<<"$tmp/hang $tmp/grandchild resistant" &
bg=$!
until_ '[ -s "$tmp/grandchild" ] && [ -s "$tmp/independent" ]' || { bad "both hanging checks started"; exit 1; }
grandchild=$(cat "$tmp/grandchild")
independent=$(cat "$tmp/independent")
alive() { ps -o stat= -p "$1" | awk '$1 !~ /^Z/ { live = 1 } END { exit !live }'; }
kill -TERM "$bg"
wait "$bg"
is "a stopped run exits 143" "$?" 143
bg=
for ((i = 0; i < 50; i++)); do
  alive "$grandchild" || break
  sleep 0.1
done
if alive "$grandchild"; then bad "the check's TERM-resistant child $grandchild still runs"
else
  ok "and the check's TERM-resistant child stopped"
  rm -f "$tmp/grandchild"
fi
if kill -0 "$other" 2>/dev/null && alive "$independent"; then ok "the independent check is still running"
else bad "cancellation stopped the independent check"; fi
grep -q "host-checks: stopped" "$tmp/stop-err" && ok "and it says it stopped" || bad "nothing said on a stop"
kill -TERM "$other" 2>/dev/null
wait "$other"
is "the independent run can be stopped separately" "$?" 143
other=
if ! alive "$independent"; then rm -f "$tmp/independent"; fi

# --- what it refuses
echo "$tmp/check a" | HOST_CHECK_JOBS=0 "$runner" >/dev/null 2>&1
is "HOST_CHECK_JOBS=0 is refused" "$?" 2
printf '# only a comment\n' | HOST_CHECK_TIMES=off "$runner" >/dev/null 2>&1
is "no checks is refused" "$?" 2
exit $fail
