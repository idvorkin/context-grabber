#!/usr/bin/env bash
# Host test for the host slots (stories 795, 797, 798; context-grabber-mkd0): scripts/native/host-lane.sh with real lockf in a temp
# lock directory, so it never takes or waits on this Mac's own slots.
#   the slot count from the cores and from HOST_LANES; six jobs on four slots never more than four at once, all six run,
#   and the ones that queue say they are waiting for a host slot; the command's own exit status (75 included) kept
#   apart from a busy lock; a holder killed with kill -9 frees its slot at once, and a lock file left behind holds
#   nothing; every slot held past HOST_LANE_WAIT is exit 75 with nothing run.
set -uo pipefail
# Story 1948: the lanes find a bead from the branch; these fake jobs send nothing to a real collector.
export PIPELINE_TRACES=
# The slot settings come from each case, never from this shell or from a host slot this check runs in.
unset HOST_LANES HOST_LANE HOST_LANE_WAIT HOST_LANE_POLL HOST_LANE_HELD
cd "$(dirname "$0")/../.."
gate=$PWD/scripts/native/host-lane.sh
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cg-host-lane-test.XXXXXX")
pids=()
cleanup() { local p; for p in "${pids[@]}"; do kill -9 "$p" 2>/dev/null; done; [ ! -s "$tmp/held-pid" ] || kill -9 "$(cat "$tmp/held-pid")" 2>/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT
export BUILD_LOCK_DIR=$tmp/locks HOST_LANE_POLL=0.1
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else echo "     wanted: $3"; echo "     got:    $2"; bad "$1"; fi; }
# Waits for a condition, polling. Bead context-grabber-srvp: what it waits for comes, so its 300 s is a guard only a
# hang reaches, not a speed test (4ytu: a 30 s wait for something that came ran out under load).
until_() { local i; for ((i = 0; i < 3000; i++)); do eval "$1" && return 0; sleep 0.1; done; return 1; }

# --- the count
fakes=$tmp/bin
mkdir -p "$fakes"
printf '#!/usr/bin/env bash\n[ "$*" = "-n hw.ncpu" ] && [ -n "${FAKE_CORES:-}" ] && echo "$FAKE_CORES"\n' >"$fakes/sysctl"
chmod +x "$fakes/sysctl"
is "18 cores: four slots" "$(PATH=$fakes:$PATH FAKE_CORES=18 "$gate" count)" 4
is "64 cores: still four" "$(PATH=$fakes:$PATH FAKE_CORES=64 "$gate" count)" 4
is "8 cores: two" "$(PATH=$fakes:$PATH FAKE_CORES=8 "$gate" count)" 2
is "2 cores: at least one" "$(PATH=$fakes:$PATH FAKE_CORES=2 "$gate" count)" 1
is "HOST_LANES names the count" "$(PATH=$fakes:$PATH FAKE_CORES=18 HOST_LANES=6 "$gate" count)" 6
is "HOST_LANES=0 is one" "$(HOST_LANES=0 "$gate" count)" 1
is "a HOST_LANES that is no number counts the cores" "$(PATH=$fakes:$PATH FAKE_CORES=18 HOST_LANES=many "$gate" count 2>/dev/null)" 4

# --- six jobs, four slots: each job marks itself running, records how many are, and holds until released.
run=$tmp/running go=$tmp/go
mkdir -p "$run"
job() {  # <n>
  HOST_LANES=4 "$gate" run bash -c '
    mkdir "$0/$1"; ls "$0" | wc -l | tr -d " " >>"$0.peaks"; echo "$HOST_LANE" >>"$0.slots"
    while [ ! -e "$2" ]; do sleep 0.05; done; sleep 0.2; rmdir "$0/$1"' "$run" "$1" "$go" 2>"$tmp/err-$1"
  echo $? >"$tmp/exit-$1"
}
for n in 1 2 3 4 5 6; do job "$n" & pids+=($!); done
until_ '[ "$(ls "$run" | wc -l | tr -d " ")" -ge 4 ]' || bad "four jobs started"
# the other two have polled the slots and are waiting: wait for both to say so, not a fixed second (a loaded Mac
# under the gate's `just test` missed it in one second, 2026-11-24)
until_ '[ "$(cat "$tmp"/err-* 2>/dev/null | grep -c "waiting for a host slot")" -ge 2 ]'
is "four slots, four jobs running" "$(ls "$run" | wc -l | tr -d ' ')" 4
is "the other two said they are waiting for a host slot" "$(cat "$tmp"/err-* | grep -c 'waiting for a host slot')" 2
: >"$go"
until_ '[ "$(ls "$tmp" | grep -c "^exit-")" -eq 6 ]' || bad "all six jobs finished"
is "all six ran" "$(wc -l <"$run.peaks" | tr -d ' ')" 6
is "never more than four at once" "$(sort -n "$run.peaks" | tail -1)" 4
is "every job exited 0" "$(cat "$tmp"/exit-* | sort -u | tr -d '\n')" 0
is "the jobs ran in slots 1 to 4" "$(sort -u "$run.slots" | tr -d '\n')" 1234

# --- the command's own exit status, 75 included, is the command's
HOST_LANES=1 "$gate" run bash -c 'exit 75' 2>"$tmp/err-own"
status=$?
is "a command's own exit 75 comes back once, not retried" "$status" 75
if grep -q 'busy' "$tmp/err-own"; then bad "the command's 75 was not read as a busy slot"; else ok "the command's 75 was not read as a busy slot"; fi
HOST_LANES=1 "$gate" run bash -c 'exit 3' 2>/dev/null
is "a failing command's status" "$?" 3

# --- a stale holder: killed with kill -9, its slot is free at once; a lock file left behind holds nothing
# The holder's command writes its pid and sleeps; killing lockf leaves it running, unseen by the slots, as a killed
# holder's swift would be, so the check kills it itself.
hold() {
  HOST_LANES=1 "$gate" run bash -c 'echo $$ >"$0"; while kill -0 "$1" 2>/dev/null; do sleep 1; done' \
    "$tmp/held-pid" "$$" 2>/dev/null &
  holder=$!
  pids+=($holder)
}
drop() { pkill -9 -P "$holder" 2>/dev/null; kill -9 "$holder" "$(cat "$tmp/held-pid" 2>/dev/null)" 2>/dev/null; { wait "$holder"; } 2>/dev/null; }
hold
until_ '"$gate" busy 1 && [ -s "$tmp/held-pid" ]' || bad "the holder took slot 1"
pids+=($(cat "$tmp/held-pid" 2>/dev/null))
pkill -9 -P "$holder" 2>/dev/null  # lockf, under the gate: the kernel lets its lock go
kill -9 "$holder" 2>/dev/null
{ wait "$holder"; } 2>/dev/null
until_ '! "$gate" busy 1' && ok "a killed holder's slot is free" || bad "a killed holder's slot is free"
[ -e "$("$gate" lock 1)" ] && ok "its lock file is still there" || bad "its lock file is still there"
# Bead context-grabber-srvp: "it did not wait" is what the gate says, never how fast: it prints its waiting line before
# its first poll, so any wait shows here, and a slot busy past HOST_LANE_WAIT is exit 75 with nothing run: that wait
# is the hang guard. A 3 s wall-clock bound failed under load (2026-12-10); the wall clock moves on
# 600 s here, as a Mac asleep for ten minutes leaves it, so a bound on it can't come back unseen.
out=$(HOST_LANES=1 HOST_LANE_WAIT=5 "$gate" run echo ran 2>"$tmp/err-stale")
status=$?
SECONDS=$((SECONDS + 600))
is "the next job runs at once in the left-behind lock" "$out" ran
is "its exit status is the job's" "$status" 0
if grep -q 'waiting' "$tmp/err-stale"; then bad "it did not wait"; else ok "it did not wait"; fi

# --- every slot held past HOST_LANE_WAIT: exit 75, nothing run
kill -9 "$(cat "$tmp/held-pid" 2>/dev/null)" 2>/dev/null
rm -f "$tmp/held-pid"
hold
until_ '"$gate" busy 1 && [ -s "$tmp/held-pid" ]' || bad "the holder took slot 1 again"
HOST_LANES=1 HOST_LANE_WAIT=1 "$gate" run touch "$tmp/should-not" 2>"$tmp/err-wait"
is "all slots busy past the wait: exit 75" "$?" 75
[ -e "$tmp/should-not" ] && bad "nothing ran" || ok "nothing ran"
grep -q 'still busy' "$tmp/err-wait" && ok "it says the slots stayed busy" || bad "it says the slots stayed busy"

# Bead context-grabber-9e5c: a Mac asleep while a job waits. BASH_ENV gives the script a sleep that moves its wall
# clock (SECONDS) on 600 s each poll and sleeps only 0.1 s, as a Mac asleep through each poll leaves it; uptime moves
# only the 0.1 s. A wait timed by wall time gives up at the first poll; one timed by uptime waits on.
printf 'sleep() { command sleep 0.1; SECONDS=$((SECONDS + 600)); }\n' >"$tmp/slept.bash"
BASH_ENV=$tmp/slept.bash bash -c "sleep 1; [ \$SECONDS -ge 600 ]" || bad "the faked Mac sleep moves the wall clock on"
# A real hang still ends: the slot stays held, and the wait runs out on uptime.
BASH_ENV=$tmp/slept.bash HOST_LANES=1 HOST_LANE_WAIT=2 HOST_LANE_POLL=0.1 "$gate" run touch "$tmp/should-not" 2>"$tmp/err-slept-hang"
is "asleep while every slot stays busy: still exit 75 once the wait runs out" "$?" 75
[ -e "$tmp/should-not" ] && bad "asleep, busy: nothing ran" || ok "asleep, busy: nothing ran"
# The holder lets go after about 2 s: the job runs then, not 75 at the first poll.
(command sleep 2; drop) &
pids+=($!)
out=$(BASH_ENV=$tmp/slept.bash HOST_LANES=1 HOST_LANE_WAIT=60 HOST_LANE_POLL=0.1 "$gate" run echo ran 2>"$tmp/err-slept")
status=$?
is "asleep while it waits: the job runs once the slot frees" "$out" ran
is "asleep while it waits: exit 0, not 75" "$status" 0
drop

# Story 1940: a job inside a slot it holds runs there, not waiting on a second (one slot: a second would never come).
out=$(HOST_LANES=1 HOST_LANE_WAIT=2 "$gate" run bash -c '"$0" run bash -c "echo inner \$HOST_LANE"' "$gate" 2>"$tmp/err-nested")
is "inside its own slot: the nested job runs in it, exit 0" "$?" 0
is "and in that slot" "$out" "inner 1"
# A marker whose slot is no longer held (a job's leftover environment) is not a slot: the job takes one as usual.
out=$(HOST_LANE=1 HOST_LANE_HELD="$("$gate" lock 1)" HOST_LANES=1 "$gate" run bash -c 'echo took $HOST_LANE' 2>/dev/null)
is "a marker for a free slot: it takes the slot" "$out" "took 1"
# A slot held by someone else, with a marker naming it, is not this job's: it waits, and gives up.
rm -f "$tmp/held-pid"; hold
until_ '"$gate" busy 1 && [ -s "$tmp/held-pid" ]' || bad "the other holder took slot 1"
env -u HOST_LANE_HELD HOST_LANE=1 HOST_LANES=1 HOST_LANE_WAIT=1 "$gate" run touch "$tmp/should-not" 2>/dev/null
is "no marker, another's slot busy: exit 75" "$?" 75
HOST_LANE=1 HOST_LANE_HELD=/elsewhere/host-1.lock HOST_LANES=1 HOST_LANE_WAIT=1 "$gate" run touch "$tmp/should-not" 2>/dev/null
is "a marker for another lock folder's slot: exit 75" "$?" 75
[ -e "$tmp/should-not" ] && bad "neither ran" || ok "neither ran"
drop

exit "$fail"
