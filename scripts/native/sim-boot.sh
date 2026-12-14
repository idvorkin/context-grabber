#!/usr/bin/env bash
# Story 980: makes this simulator the booted one for its build lane, booting it only if it isn't up, and leaves it
# booted afterwards for the lane's next run: an iOS 27 boot writes about 300 MB of wallpaper snapshots that are never
# evicted, and spikes the CPU. One booted simulator takes about 10 GB, so no more stay booted than the Mac has build
# lanes (story 985, #954; scripts/native/build-lane.sh). On a one-lane Mac every other booted simulator of this app is
# shut down first, as before lanes. With more lanes: the lane's other device is shut down, a busy lane's simulator never
# is, and an idle lane's only to keep the booted count at or under the lane count.
# Story 1934 (bug-kit bug-9b5): a simulator of no lane is another app's. It is never shut down here and counts toward
# the booted total. Story 1936: the count and the boot happen under BugKit's shared gate lock, sim-gate.lock
# (SIM_GATE_WAIT seconds, 600, then exit 75), so this and another app's with-simulator.sh never both take the last room.
# For a lane's simulator, run it inside the owning lane (build-lane.sh run).
# Bead context-grabber-wm8y: it boots on a locked Mac too. Only a test that opens the mic crashes on one, and the test
# run's wrapper skips those (scripts/native/mic-tests.txt).
# Usage: sim-boot.sh <simulator name or udid>
set -uo pipefail
here=$(dirname "$0")
udid=$("$here/sim-udid.sh" "${1:?simulator name or udid}") || exit
# Story 1517: a lane's simulator can be booted only from its owning lane (exit 64 otherwise).
# shellcheck source=scripts/native/sim-lane.sh
. "$here/sim-lane.sh"
sim_lane_guard "$udid" "sim-boot" || exit
if [ -z "${SIM_BOOT_GATED:-}" ]; then
  # Story 1934: the count and the boot under the shared gate; the slimming after it, outside.
  gate=${BUILD_LOCK_DIR:-$HOME/tmp/agent/locks}/sim-gate.lock
  mkdir -p "${gate%/*}"
  lockf -k -t "${SIM_GATE_WAIT:-600}" "$gate" env SIM_BOOT_GATED=1 bash "$0" "$udid"
  status=$?
  [ "$status" -ne 75 ] || echo "sim-boot: the shared simulator gate ($gate) stayed held for ${SIM_GATE_WAIT:-600}s; nothing booted" >&2
  [ "$status" -eq 0 ] || exit "$status"
  # Story 1627: the lane's simulator runs slim (simslim, when it's installed; a no-op otherwise). Only a simulator that
  # isn't slim yet is changed, and that reboots it once; sim-slim.sh waits for it to be booted again, and fails only if
  # it isn't.
  "$here/sim-slim.sh" "$udid" || exit 1
  exit 0
fi
lanes=$("$here/build-lane.sh" count)
phone=${SIM:-iPhone 17} pad=${WHITEBOARD_SIM:-iPad Pro 11-inch (M5)}
laned='^(.+) lane ([0-9]+)$'
ours() {  # <name>: one of this app's lane simulators (lane 1's named ones or a lane's copy)
  local base=$1
  [[ $base =~ $laned ]] && base=${BASH_REMATCH[1]}
  case $base in "$phone" | "$pad" | "iPhone 17" | "iPad Pro 11-inch (M5)") return 0 ;; esac
  return 1
}
if [ "$lanes" -le 1 ]; then
  while IFS=' ' read -r other name; do
    [ -n "$other" ] && [ "$other" != "$udid" ] || continue
    if ours "$name"; then
      "$here/simctl-timed.sh" "${SIMCTL_SHUTDOWN_S:-120}" shutdown "$other" 2>/dev/null
    else
      echo "sim-boot: leaving '$name' booted: another app's simulator (story 1934)"
    fi
  done < <("$here/simctl-timed.sh" "${SIMCTL_LIST_S:-60}" list devices booted | sed -nE 's/^ +(.+) \(([0-9A-F-]{36})\) \(Booted\).*$/\2 \1/p')
else
  own=${BUILD_LANE:-}  # unset: a run outside any lane, which owns none of them
  idle=() busy=0
  while IFS=' ' read -r other name; do
    [ -n "$other" ] && [ "$other" != "$udid" ] || continue
    if ! ours "$name"; then
      busy=$((busy + 1))
      echo "sim-boot: leaving '$name' booted: another app's simulator (story 1934)"
      continue
    fi
    lane=1
    [[ $name =~ $laned ]] && lane=${BASH_REMATCH[2]}
    if [ "$lane" = "$own" ]; then
      "$here/simctl-timed.sh" "${SIMCTL_SHUTDOWN_S:-120}" shutdown "$other" 2>/dev/null  # this lane's other device
    elif "$here/build-lane.sh" busy "$lane"; then
      busy=$((busy + 1))
      echo "sim-boot: leaving '$name' booted: build lane $lane is busy"
    else
      idle+=("$lane $other $name")
    fi
  done < <("$here/simctl-timed.sh" "${SIMCTL_LIST_S:-60}" list devices booted | sed -nE 's/^ +(.+) \(([0-9A-F-]{36})\) \(Booted\).*$/\2 \1/p')
  # Idle lanes keep theirs booted for their next run while there is room: this one, the busy ones and the idle ones
  # within the lane count. Each shutdown holds that lane's lock, so a job starting there meanwhile keeps its simulator.
  over=$((1 + busy + ${#idle[@]} - lanes))
  for entry in ${idle[@]+"${idle[@]}"}; do
    [ "$over" -gt 0 ] || break
    read -r lane other name <<<"$entry"
    if lockf -k -t 0 "$("$here/build-lane.sh" lock "$lane")" "$here/simctl-timed.sh" "${SIMCTL_SHUTDOWN_S:-120}" shutdown "$other" 2>/dev/null; then
      echo "sim-boot: shut down '$name' (build lane $lane is idle) to keep no more than $lanes booted"
      over=$((over - 1))
    fi
  done
fi
# Story 984: a boot grows the wallpaper snapshots by about 300 MB and nothing evicts them, so the shut-down simulators'
# are pruned first, the target among them while it is still shut down. A failed prune never stops the boot.
"$here/simctl-timed.sh" "${SIMCTL_LIST_S:-60}" list devices booted | grep -qF "($udid)" || "$here/sim-poster-prune.sh" || true
# -b boots it only if it isn't booted, and returns at once if it is; a bare bootstatus after a failed boot waits forever.
# Story 1972: with a time limit, as a wedged CoreSimulatorService never answers (its problem says so; 124).
"$here/simctl-timed.sh" "${SIMCTL_BOOT_S:-600}" bootstatus "$udid" -b >/dev/null
status=$?
[ "$status" -eq 0 ] || { echo "the simulator $udid did not boot (exit $status)" >&2; exit "$status"; }
