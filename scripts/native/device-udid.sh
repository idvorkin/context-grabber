#!/usr/bin/env bash
# Story 1985: the hardware UDID `just device [target]` installs on. No target: the phone, as phone-udid.sh finds it
# (DEVICE=<udid>, else the untracked scripts/native/phone-udid.local). `phone`: phone-udid.local, whatever DEVICE says.
# `ipad`: the untracked scripts/native/ipad-udid.local. Anything else is a UDID, printed as given.
# The ids are not committed: the repo is public.
set -euo pipefail
here="$(dirname "$0")"
case "${1:-}" in
  "") exec "$here/phone-udid.sh" ;;
  phone) DEVICE='' exec "$here/phone-udid.sh" ;;
  ipad)
    FILE="$here/ipad-udid.local"
    if [ -s "$FILE" ]; then
      tr -d '[:space:]' <"$FILE"
      echo
    else
      echo "no iPad id: write it to scripts/native/ipad-udid.local, or run just device <udid> (\`xcrun devicectl list devices\` shows it)" >&2
      exit 1
    fi
    ;;
  *) echo "$1" ;;
esac
