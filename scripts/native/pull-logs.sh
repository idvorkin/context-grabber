#!/usr/bin/env bash
# Copies Grabber Native's session logs, bug reports (with their screenshots) and crash files from each reachable
# iPhone and iPad to ~/tmp/agent/grabber-logs/<phone|ipad>/, through BugKit's shared pull-reports.sh (bug-kit #159,
# story 049 there): --roles names each device phone or ipad, so device-build-check, pen-latency and deploy keep
# reading the same folders. A device that is not reachable is named and skipped.
# The script is the pinned BugKit's (SwiftPM's checkout beside native/Build), else BUG_KIT or ~/gits/bug-kit.
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -P) || exit 1
ROOT=${GRABBER_LOGS:-$HOME/tmp/agent/grabber-logs}
script=""
for kit in "$repo/native/Build/SourcePackages/checkouts/bug-kit" "${BUG_KIT:-$HOME/gits/bug-kit}"; do
  if [ -x "$kit/scripts/pull-reports.sh" ] && grep -q -- '--roles' "$kit/scripts/pull-reports.sh"; then
    script="$kit/scripts/pull-reports.sh"
    break
  fi
done
[ -n "$script" ] || {
  echo "pull-logs: no BugKit 0.3.22+ pull-reports.sh (build once to resolve packages, or set BUG_KIT)" >&2
  exit 69
}
"$script" --roles --dest "$ROOT" context-grabber || exit $?
for d in "$ROOT"/*/; do
  [ -s "$d/bugs.jsonl" ] || continue
  echo "== $(basename "$d"): newest reports"
  tail -3 "$d/bugs.jsonl" | jq -c '{reported_at, note: (.note[0:70]), log, screen}' 2>/dev/null || true
done
