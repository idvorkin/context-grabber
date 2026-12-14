#!/usr/bin/env bash
# Story 1940 (bead context-grabber-f36q): the host rung's checks, side by side. One after another they took about 540 s
# (2026-12-10), the gate's whole test step; the three slowest alone were 510 s of it, waiting, not computing.
#
#   host-checks.sh < checks     one command a line, run with bash -c from here; blank lines and # comments are skipped
#
# Each check runs in a host slot of its own (scripts/native/host-lane.sh run), so the Mac-wide cap holds across every
# agent's checks, not per agent; a check that takes a slot itself (ContextCore's tests, the iOS cross-build) runs in the
# one it is already in. At most HOST_CHECK_JOBS start at once (default: the host slot count); the rest queue here,
# and a started one waiting for a slot says so in its output. The slowest of the last run start first: each
# check's time is kept in HOST_CHECK_TIMES (native/Build/logs/host-check-times.tsv; "off" keeps none). A check's output
# is printed whole when it ends, under a line with its result and time, so two checks never interleave. Every check
# runs even when one fails; the run then exits 1 and its last lines name each failed check. Stopped (TERM, INT, HUP),
# it stops every check it started and what they started, and exits 143, 130 or 129.
# Bash 3.2 (macOS's /usr/bin/env bash): no wait -n and no associative arrays, so the loop polls its children.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
# Story 1960: in the gate's checkout, each check hangs under the report's "just test: N checks" span.
[ -n "${SPAN_PARENT:-}" ] || { SPAN_PARENT=$("$here/span.py" parent command 2>/dev/null) && [ -n "$SPAN_PARENT" ] && export SPAN_PARENT; } || true
# Story 1966: run on its own (not under `just test`, whose test-select.py already opened the span and named it), with
# a bead found and no parent named, the run is a "just test" span of its own that the checks nest under.
if [ -z "${SPAN_PARENT:-}" ] && [ -z "${HOST_CHECKS_SPAN:-}" ] && [ -x "$here/span.py" ]; then
  b=${BEAD:-$("$here/span.py" bead 2>/dev/null)}
  [ -z "$b" ] || HOST_CHECKS_SPAN=1 BEAD=$b exec "$here/span.py" "$b" "just test" step=test kind=check -- "$0" "$@"
fi
jobs=${HOST_CHECK_JOBS:-$("$here/host-lane.sh" count)}
[[ $jobs =~ ^[0-9]+$ ]] && [ "$jobs" -ge 1 ] || { echo "host-checks: HOST_CHECK_JOBS=$jobs is not a count" >&2; exit 2; }
times=${HOST_CHECK_TIMES:-$here/../../native/Build/logs/host-check-times.tsv}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/host-checks.XXXXXX") || exit 2

cmds=()
while IFS= read -r line || [ -n "$line" ]; do
  line=${line#"${line%%[![:space:]]*}"}
  case $line in '' | '#'*) continue ;; esac
  cmds+=("$line")
done
n=${#cmds[@]}
[ "$n" -gt 0 ] || { echo "host-checks: no checks on stdin" >&2; rm -rf "$tmp"; exit 2; }

# The order: the last run's time, longest first; a check it didn't time keeps its place among those after them.
for ((i = 0; i < n; i++)); do
  t=0
  if [ "$times" != off ] && [ -f "$times" ]; then
    t=$(awk -F'\t' -v c="${cmds[$i]}" '$2 == c {print $1; exit}' "$times")
    [[ $t =~ ^[0-9]+$ ]] || t=0
  fi
  printf '%s\t%s\n' "$t" "$i"
done | sort -t$'\t' -k1,1nr -k2,2n | cut -f2 >"$tmp/order"
order=()
while IFS= read -r i; do order+=("$i"); done <"$tmp/order"

pids=() started=() names=() secs=() failed=()
for ((i = 0; i < n; i++)); do pids[i]=0; done
# Give each background check its own process group so we can still reach its children after it exits.
set -m
stop() {
  trap '' TERM INT HUP
  local roots index attempt count groups=()
  roots=$(jobs -p)
  if [ -n "$roots" ]; then
    # Include groups made by descendants (for example by time-limit.sh). Find their leaders before TERM can
    # reparent them, and signal only groups owned by these jobs.
    groups=($(ps -axo pid=,ppid=,pgid= | awk -v roots="$roots" '
      BEGIN {
        split(roots, jobs)
        for (i in jobs) owned[jobs[i]] = 1
      }
      { parent[$1] = $2; group[$1] = $3 }
      END {
        for (pid in owned) print "-" pid
        for (pid in parent) {
          if (pid != group[pid] || pid in owned) continue
          for (p = parent[pid]; p > 0 && p in parent; p = parent[p]) {
            if (p in owned || group[p] in owned) { print "-" pid; break }
          }
        }
      }'))
  fi
  count=${#groups[@]}
  if [ "$count" -gt 0 ]; then
    kill -TERM -- "${groups[@]}" 2>/dev/null
    for ((attempt = 0; attempt < 20; attempt++)); do
      sleep 0.1
      for index in "${!groups[@]}"; do
        kill -0 -- "${groups[index]}" 2>/dev/null || unset 'groups[index]'
      done
      [ "${#groups[@]}" -gt 0 ] || break
    done
    [ "${#groups[@]}" -eq 0 ] || kill -KILL -- "${groups[@]}" 2>/dev/null
  fi
  echo "host-checks: stopped, with $count process group(s) of its checks" >&2
  rm -rf "$tmp"
}
trap 'stop; exit 143' TERM
trap 'stop; exit 130' INT
trap 'stop; exit 129' HUP

start=$SECONDS
next=0 running=0 done_count=0
report() {  # <index> <status>
  local i=$1 st=$2 took=$((SECONDS - started[$1]))
  secs[i]=$took
  if [ "$st" -eq 0 ]; then echo "── ok   ${cmds[i]} (${took} s)"; else
    echo "── FAIL ${cmds[i]} (exit $st, ${took} s)"
    failed+=("${cmds[i]} (exit $st)")
  fi
  cat "$tmp/$i.out"
}
while [ "$done_count" -lt "$n" ]; do
  while [ "$running" -lt "$jobs" ] && [ "$next" -lt "$n" ]; do
    i=${order[next]}
    started[i]=$SECONDS
    # Story 1966: the check is traced, its own fixtures (fake lanes, fake deploys) never are.
    SPAN_CHILDREN_OFF=1 "$here/host-lane.sh" run bash -c "${cmds[i]}" </dev/null >"$tmp/$i.out" 2>&1 &
    pids[i]=$!
    next=$((next + 1)) running=$((running + 1))
  done
  # Bash's own table of its running jobs, not kill -0: a reaped check's number may already be another process's.
  live=" $(jobs -rp | tr '\n' ' ') "
  for ((i = 0; i < n; i++)); do
    [ "${pids[i]}" -gt 0 ] || continue
    case $live in *" ${pids[i]} "*) continue ;; esac
    wait "${pids[i]}"
    st=$?
    pids[i]=-1
    running=$((running - 1)) done_count=$((done_count + 1))
    report "$i" "$st"
  done
  [ "$done_count" -lt "$n" ] && sleep 0.2
done

if [ "$times" != off ]; then
  mkdir -p "$(dirname "$times")" &&
    for ((i = 0; i < n; i++)); do printf '%s\t%s\n' "${secs[i]}" "${cmds[i]}"; done >"$tmp/times" &&
    mv -f "$tmp/times" "$times"
fi
rm -rf "$tmp"
echo "host-checks: $n check(s), ${#failed[@]} failed, in $((SECONDS - start)) s ($jobs at a time)"
[ ${#failed[@]} -eq 0 ] && exit 0
for f in "${failed[@]}"; do echo "FAIL $f"; done
exit 1
