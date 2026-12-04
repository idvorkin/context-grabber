#!/usr/bin/env bash
# Story 1920: Igor's own builds come with his trace collector's address, from a file git never sees
# (scripts/native/tracing.local, one line; else the main checkout's copy, since a pool slot has none). Without it the
# app is built with no address: tracing off. The address is inside the built app, so whoever has the .ipa can read it.
# Usage (a build phase, after the Info.plist is processed and before signing): bundle-tracing.sh <built Info.plist>
# Never fails a build and never prints the address.
set -uo pipefail
plist=${1:?the built Info.plist}
here=$(cd "$(dirname "$0")" && pwd)
[ -f "$plist" ] || { echo "bundle-tracing: no Info.plist; tracing off"; exit 0; }
buddy=/usr/libexec/PlistBuddy
"$buddy" -c "Delete :TraceCollector" "$plist" >/dev/null 2>&1 || true
main=$(dirname "$(git -C "$here" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || echo /nowhere/.git)")
for file in "${TRACING_LOCAL:-$here/tracing.local}" "$main/scripts/native/tracing.local"; do
  [ -s "$file" ] || continue
  address=$(head -1 "$file" | tr -d '[:space:]')
  case $address in
    https://[A-Za-z0-9]*)
      if [[ $address =~ ^https://[A-Za-z0-9./:_-]+$ ]]; then
        "$buddy" -c "Add :TraceCollector string $address" "$plist" >/dev/null && echo "bundle-tracing: address set" && exit 0
      fi
      ;;
  esac
  echo "bundle-tracing: the private file holds no https address; tracing off"
  exit 0
done
echo "bundle-tracing: no private file; tracing off"
