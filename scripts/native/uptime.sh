# shellcheck shell=bash
# Sourced by the lane scripts (host-lane.sh, build-lane.sh, lease-slot.sh, deploy.sh) and the script checks. Seconds of
# uptime, a clock that stops while the Mac sleeps: CLOCK_UPTIME_RAW, or CLOCK_MONOTONIC where there is none (it stops in
# a Linux suspend too). Bash's SECONDS is wall time, so a wait timed by it gives up at wake, after no time of its own
# (beads context-grabber-dbmd, context-grabber-9e5c). It needs python3: without it uptime_s says so and fails.
uptime_s() {
  python3 -c 'import time; print(int(time.clock_gettime(getattr(time, "CLOCK_UPTIME_RAW", time.CLOCK_MONOTONIC))))' 2>/dev/null \
    || { echo "uptime.sh: python3 needed for the sleep-proof clock" >&2; return 1; }
}
