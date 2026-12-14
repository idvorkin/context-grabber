#!/usr/bin/env bash
# Story 1972 (beads context-grabber-cd3c.1, context-grabber-8qtw): one `xcrun simctl` call with a time limit. A wedged
# CoreSimulatorService stalls every simctl call with no end: on the store walk of 2026-12-13 one `simctl shutdown` of
# the iPad sat 2 h, until the rung's own limit killed the whole rung. Past the limit the call is stopped, and a
# copyable problem names the simulator, says the service looks wedged, and lists any simulator spinning its CPU (the
# stray of 8qtw had backboardd at 99% for 22 h). It never restarts CoreSimulatorService or shuts a stray down: that
# drops every lane's booted simulator, and only someone who sees every lane is idle can choose it.
#   scripts/native/simctl-timed.sh <shutdown|boot|bootstatus|list> <simctl arguments...>
# The limits: SIMCTL_SHUTDOWN_S (120) for a shutdown, SIMCTL_BOOT_S (600) for a boot, SIMCTL_LIST_S (60) for a
# list. SIMCTL_NAME names the simulator in the problem.
# Exits with simctl's status, or 124 after the problem.
set -u
case ${1:-} in
  shutdown) secs=${SIMCTL_SHUTDOWN_S:-120} ;;
  boot | bootstatus) secs=${SIMCTL_BOOT_S:-600} ;;
  list) secs=${SIMCTL_LIST_S:-60} ;;
  *) echo "usage: simctl-timed.sh <shutdown|boot|bootstatus|list> <simctl arguments...>" >&2; exit 2 ;;
esac
if ! [[ $secs =~ ^[0-9]+$ ]]; then
  echo "simctl-timed: $1 requires a positive timeout in seconds" >&2
  exit 2
fi
secs=${secs#"${secs%%[!0]*}"}
if [ -z "$secs" ] || [ "$secs" != "$((secs))" ]; then
  echo "simctl-timed: $1 requires a positive timeout in range" >&2
  exit 2
fi
here=$(dirname "$0")
# time-limit.sh's own lines ("ran past N min; the lane is free") are about a rung, not one call: this says its own.
TIME_LIMIT_UNIT_S=1 "$here/time-limit.sh" "$secs" xcrun simctl "$@" 2> >(grep -v '^time-limit: ' >&2)
status=$?
[ "$status" -eq 124 ] || exit "$status"
sim=${SIMCTL_NAME:-}
for a in "$@"; do
  if [[ $a =~ ^[0-9A-Fa-f]{8}-([0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}$ ]]; then
    sim="${sim:+$sim }$a"
    break
  fi
done
{
  echo "simctl-timed: PROBLEM: 'xcrun simctl $*' did not return within ${secs}s, so it was stopped."
  echo "  simulator: ${sim:-(none named)}"
  echo "  CoreSimulatorService looks wedged. The service is still running and may carry out the stopped client's request later."
  # Bead context-grabber-8qtw: a simulator whose processes spin (a stray one stalled the service on 2026-12-13). Its
  # launchd_sim names the device; the processes under it carry its load.
  spinning=$(LC_ALL=C /bin/ps -Ao pid=,ppid=,pcpu=,etime=,comm= 2>/dev/null | LC_ALL=C awk '
    { pid[$1] = $1; ppid[$1] = $2; cpu[$1] = $3; et[$1] = $4; c = $5; for (i = 6; i <= NF; i++) c = c " " $i; n = split(c, part, "/"); cmd[$1] = part[n] }
    END { for (p in pid) if (cpu[p] + 0 >= 50 && cmd[ppid[p]] == "launchd_sim") print ppid[p], cpu[p] "%", et[p], cmd[p] }')
  if [ -n "$spinning" ]; then
    echo "  simulator processes at 50% CPU or more (device, CPU, running for, process):"
    while read -r lpid rest; do
      dev=$(/bin/ps -o args= -p "$lpid" 2>/dev/null | grep -oE 'Devices/[0-9A-Fa-f-]{36}' | cut -d/ -f2)
      echo "    ${dev:-launchd_sim $lpid}: $rest"
    done <<<"$spinning"
  else
    echo "  no simulator process is at 50% CPU or more"
  fi
} >&2
exit 124
