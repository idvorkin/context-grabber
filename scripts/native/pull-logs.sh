#!/usr/bin/env bash
# Copies Grabber Native's session logs, bug reports (with their screenshots) and crash files from the device named, and
# no other, to ~/tmp/agent/grabber-logs/<phone|ipad>/ (story 1915, bead context-grabber-0um2).
# Usage: pull-logs.sh [phone] [ipad]      nothing named: the phone
#   DEVICE=<id> pull-logs.sh              that one device, into the folder its kind says
# Ids: PHONE_ID / IPAD_ID, else the gitignored phone-udid.local / ipad-udid.local.
# ponytail: copies itself, as Think a Card's recipe does, because BugKit's pull-reports.sh can't be told which device to
# read; go back to it when it can.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$HOME/tmp/agent/grabber-logs
bundle=com.idvorkin.grabbernative
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

configured() {  # phone|ipad
  local id
  if [ "$1" = phone ]; then id=${PHONE_ID:-}; else id=${IPAD_ID:-}; fi
  [ -n "$id" ] || id=$(tr -d '[:space:]' 2>/dev/null <"$here/$1-udid.local")
  [ -n "$id" ] || { echo "pull-logs: no id for the $1: set DEVICE=<id> or write it to scripts/native/$1-udid.local" >&2; return 1; }
  echo "$id"
}

copy() {  # device, source, destination
  xcrun devicectl device copy from --device "$1" --domain-type appDataContainer --domain-identifier "$bundle" \
    --source "$2" --destination "$3" --timeout 90 >/dev/null 2>"$tmp/err"
}

why() {  # device; its id never reaches the screen
  local line
  line=$(grep -m1 -i error "$tmp/err")
  printf '%s\n' "${line//"$1"/(id)}" | sed -E 's/[0-9A-Fa-f]{8}-[0-9A-Fa-f-]{16,27}|[0-9A-Fa-f]{40}/(id)/g' | cut -c1-140
}

# A file or folder the app never made (no report or crash yet) is no failure; devicectl says 7000 for it.
# Only the file's own errors: "the specified device was not found" is a device that can't be reached.
missing() {
  ! grep -q -i 'device was not found' "$tmp/err" && grep -q -i -E 'No such file|Failed to retrieve the file node|error 7000' "$tmp/err"
}

pull() {  # folder, device
  local out=$root/$1 new=$tmp/new index=/dev/null name
  rm -rf "$new"
  mkdir -p "$new"
  mkdir -p "$out"
  if copy "$2" Documents/bugs.jsonl "$tmp/bugs.jsonl"; then
    cp -f "$tmp/bugs.jsonl" "$out/bugs.jsonl"; index=$out/bugs.jsonl
  elif missing; then
    echo "== $1: no report yet"
  else
    echo "== $1: not reachable ($(why "$2"))" >&2; return 1
  fi
  local logs_ok=1
  if ! copy "$2" Documents/logs "$new/logs"; then echo "   $1: logs not copied ($(why "$2"))" >&2; failed=1 logs_ok=0; fi
  for name in bugs crashes; do
    copy "$2" "Documents/$name" "$new/$name" || missing || { echo "   $1: $name not copied ($(why "$2"))" >&2; failed=1; }
  done
  cp -Rpf "$new/." "$out/" || failed=1
  # Old files on the Mac are never counted as this pull's.
  [ "$logs_ok" = 0 ] || echo "== $1: $(ls "$new/logs" 2>/dev/null | wc -l | tr -d ' ') logs, $(ls "$new/crashes" 2>/dev/null | wc -l | tr -d ' ') crash files in ${out/#$HOME/~}"
  tail -3 "$index" | jq -c '{reported_at, note: ((.note // "")[0:70]), log, screen}' 2>/dev/null || true
  rm -f "$tmp/bugs.jsonl"
}

for word in "$@"; do
  case $word in phone | ipad) ;; *) echo "pull-logs: name phone or ipad, not $word" >&2; exit 64 ;; esac
done
failed=0
if [ -n "${DEVICE:-}" ]; then
  [ $# -eq 0 ] || { echo "pull-logs: name devices by DEVICE or by phone / ipad, not both" >&2; exit 64; }
  if ! xcrun devicectl device info details --device "$DEVICE" --json-output "$tmp/details.json" >/dev/null 2>"$tmp/err"; then
    echo "pull-logs: DEVICE: $(why "$DEVICE")" >&2; exit 1
  fi
  case $(jq -r .result.hardwareProperties.deviceType "$tmp/details.json") in
    iPhone) pull phone "$DEVICE" || failed=1 ;;
    iPad) pull ipad "$DEVICE" || failed=1 ;;
    *) echo "pull-logs: DEVICE is not an iPhone or iPad" >&2; exit 1 ;;
  esac
  exit "$failed"
fi
[ $# -gt 0 ] || set -- phone
for folder in "$@"; do
  id=$(configured "$folder") && pull "$folder" "$id" || failed=1
done
exit "$failed"
