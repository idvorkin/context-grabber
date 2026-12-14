#!/usr/bin/env bash
# Story 1992 (bead context-grabber-e1bz): removes the simulator Inbox's GRABBER_INBOX_FIXTURE items. They are never
# sent (their ids start `fixture-`), so every launch with the hook adds three more that stay, and the chat list grows a
# *Not sent yet* section that pushes rows under the floating voice and + buttons (q6ly, PR #1826). Only an item whose
# file is `fixture-<id>.json` and whose own id is that name goes, with what lies beside it under its id; nothing else
# in the Inbox is touched. Prints how many it removed.
# The simulator must be booted (simctl cannot look a container up otherwise) and the app not running.
# Usage: forget-inbox-fixtures.sh <simulator udid> <bundle id>
set -euo pipefail
udid=$1 bundle=$2
command -v jq >/dev/null || { echo "forget-inbox-fixtures: needs jq" >&2; exit 1; }
# The App Group is the bundle id's (InboxStore.appGroup), as in forget-chat-thread.sh.
container=$(xcrun simctl get_app_container "$udid" "$bundle" "group.$bundle" 2>/dev/null || true)
if [ -z "$container" ]; then
  # No group and no app: a fresh simulator, no fixture was ever written. No group with the app installed is a failure.
  if xcrun simctl get_app_container "$udid" "$bundle" app >/dev/null 2>&1; then
    echo "forget-inbox-fixtures: $bundle is installed on $udid but its group.$bundle container was not found" >&2
    exit 1
  fi
  echo 0; exit 0
fi
[ -d "$container/Inbox" ] || { echo 0; exit 0; }
removed=0
for item in "$container/Inbox"/fixture-*.json; do
  [ -f "$item" ] || continue
  id=$(basename "$item" .json)
  # The store names each item's file by its id: a file whose id says otherwise is not a fixture item, and stays.
  jq -e --arg id "$id" '.id == $id' "$item" >/dev/null 2>&1 || continue
  rm -f "${item%.json}".*  # the item and what lies beside it under its id (a picture, strokes, a file)
  removed=$((removed + 1))
done
echo "$removed"
