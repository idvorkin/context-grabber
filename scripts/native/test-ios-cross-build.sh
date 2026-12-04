#!/usr/bin/env bash
# ContextCore and its tests compiled for the iOS simulator, not run, in a host slot (stories 795, 797, 798). The Linux
# rung cross-builds them for iOS too; an API only macOS has, used where iOS sees it, failed there first on 2026-12-04
# (Process in InboxUploadLiveTests). The build folder is kept between runs, so a run after the first is seconds.
set -uo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path) || { echo "FAIL ios cross-build: no iOS simulator SDK"; exit 1; }
scratch=$root/native/Build/ios-sim-tests
log=$scratch.log
mkdir -p "$(dirname "$scratch")"
: >"$log"
started=$SECONDS
if scripts/native/host-lane.sh run bash -c "cd native/ContextCore && swift build --build-tests \
  --triple arm64-apple-ios18.0-simulator --sdk '$sdk' --scratch-path '$scratch' >'$log' 2>&1"; then
  echo "ok   ios cross-build: ContextCore and its tests compile for the iOS simulator ($((SECONDS - started)) s)"
else
  if grep -q "error:" "$log" 2>/dev/null; then
    grep -E "error:" "$log" | sed 's/\x1b\[[0-9;]*m//g' | sort -u | head -10
  else
    tail -10 "$log" 2>/dev/null
  fi
  echo "FAIL ios cross-build: ContextCore or its tests don't compile for the iOS simulator (log: $log)"
  exit 1
fi
