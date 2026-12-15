#!/usr/bin/env bash
# Stories 1956, 1957 (bead context-grabber-1rit): the Mac kept awake while a pipeline run or a lane job runs, and let
# go after. A fixture no-mistakes database and a stand-in caffeinate that writes down when it holds and lets go.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/keep-awake-test.XXXXXX")
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$tmp"' EXIT
export PIPELINE_TRACES= BEAD=  # no spans from these jobs
failed=0
check() { if eval "$2"; then echo "ok   keep-awake: $1"; else echo "FAIL keep-awake: $1 ($3)"; failed=1; fi; }
wait_for() { local i; for ((i = 0; i < 100; i++)); do eval "$1" 2>/dev/null && return 0; sleep 0.1; done; return 1; }

rec=$tmp/caffeinate.log
: >"$rec"
cat >"$tmp/caffeinate" <<'FAKE'
#!/usr/bin/env bash
echo "start $*" >>"$REC"
w=; while [ $# -gt 0 ]; do [ "$1" = -w ] && w=$2; shift; done
trap 'echo "stop: let go" >>"$REC"; exit 0' TERM
while kill -0 "$w" 2>/dev/null; do sleep 0.1; done
echo "stop: watched process ended" >>"$REC"
FAKE
chmod +x "$tmp/caffeinate"
export CAFFEINATE=$tmp/caffeinate REC=$rec
db=$tmp/state.sqlite
# The fixture's writes wait out the watcher's read rather than fail "database is locked" (seen under a loaded `just test`).
sqlite3() { command sqlite3 -cmd '.timeout 5000' "$@"; }
sqlite3 "$db" "create table runs (id text, status text, awaiting_agent_since integer);
  create table step_results (run_id text, step_name text, status text);
  insert into runs values ('R1', 'completed', null); insert into step_results values ('R1', 'review', 'completed');
  insert into runs values ('OLD', 'running', strftime('%s', 'now') - 86400);
  insert into step_results values ('OLD', 'review', 'awaiting_approval');
  insert into runs values ('CI', 'running', null); insert into step_results values ('CI', 'ci', 'running');"
export NO_MISTAKES_STATE=$db KEEP_AWAKE_POLL=0.2 KEEP_AWAKE_LOG=$tmp/keep-awake.log

# Story 1956: the watcher holds while a run runs, lets go when none does, and its assertion ends with it.
"$here/keep-awake.sh" watch &
watcher=$!
disown "$watcher"
sleep 0.6
check "no run at work (one parked a day, one waiting for its merge): nothing held" '[ ! -s "$rec" ]' "$(cat "$rec")"
sqlite3 "$db" "update runs set status = 'running' where id = 'R1'; update step_results set status = 'running' where run_id = 'R1'"
check "a run starts: an assertion against idle and system sleep, tied to the watcher" \
  'wait_for "grep -q \"^start -i -s -w $watcher\$\" \"$rec\""' "$(cat "$rec")"
sleep 0.6
check "held once while the run runs" '[ "$(grep -c ^start "$rec")" -eq 1 ]' "$(cat "$rec")"
sqlite3 "$db" "update step_results set status = 'awaiting_approval' where run_id = 'R1';
  update runs set awaiting_agent_since = strftime('%s', 'now') where id = 'R1'"
sleep 0.6
check "parked on a decision a moment ago: still held" '! grep -q "^stop" "$rec"' "$(cat "$rec")"
sqlite3 "$db" "update runs set status = 'completed' where id = 'R1'"
check "the run ends: let go" 'wait_for "grep -q \"^stop: let go\" \"$rec\""' "$(cat "$rec")"
check "the log says when it held and let go" \
  'grep -q "held: 1 run(s) at work" "$KEEP_AWAKE_LOG" && grep -q "released: no run at work" "$KEEP_AWAKE_LOG"' \
  "$(cat "$KEEP_AWAKE_LOG")"
: >"$rec"
sqlite3 "$db" "update runs set status = 'running', awaiting_agent_since = null where id = 'R1'; update step_results set status = 'running' where run_id = 'R1'"
wait_for "grep -q ^start \"$rec\""
kill -9 "$watcher" 2>/dev/null
check "the watcher killed outright: the assertion still ends" \
  'wait_for "grep -q \"^stop: watched process ended\" \"$rec\""' "$(cat "$rec")"
sqlite3 "$db" "update runs set status = 'completed' where id = 'R1'"

# Story 1957: a host slot's and a build lane's job hold the Mac awake for their own life.
: >"$rec"
HOST_LANES=1 BUILD_LOCK_DIR=$tmp/locks HOST_LANE= HOST_LANE_HELD= "$here/host-lane.sh" run sleep 0.5 >/dev/null 2>&1
check "a host slot's job: held while it ran, let go when it ended" \
  'wait_for "grep -q \"^stop: watched process ended\" \"$rec\"" && grep -q "^start -i -s -w " "$rec"' "$(cat "$rec")"
: >"$rec"
BUILD_LANES=1 BUILD_LOCK_DIR=$tmp/locks BUILD_LANE= "$here/build-lane.sh" run sleep 0.5 >/dev/null 2>&1
check "a build lane's job: held while it ran, let go when it ended" \
  'wait_for "grep -q \"^stop: watched process ended\" \"$rec\"" && grep -q "^start -i -s -w " "$rec"' "$(cat "$rec")"
exit "$failed"
