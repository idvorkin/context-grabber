#!/usr/bin/env bash
# Story 1913 (bead context-grabber-h0ma): ContextCore's `swift test` output, read on stdin, cut to what a person reads.
# A passing run prints its suite totals, as the old `tail -20` did. A failing one ends with every failing test's name
# and its assertion lines (and any compile error), then where the whole output was kept, so the cause never scrolls
# off behind thirty lines of other bundles' totals.
#
#   swift test 2>&1 | scripts/native/host-test-summary.sh [log]
#
# The log defaults to $HOST_TEST_LOG or native/Build/logs/host-tests.log (from the repo root). This script always
# exits 0: the caller's pipefail carries swift test's own status.
here=$(cd "$(dirname "$0")/../.." && pwd)
log=${1:-${HOST_TEST_LOG:-$here/native/Build/logs/host-tests.log}}
mkdir -p "$(dirname "$log")"
cat >"$log"
plain=$(sed -E $'s/\x1b\\[[0-9;]*m//g' "$log")

# Each test bundle's totals: its "All tests" line and the Executed line under it (a failing bundle among several
# passing ones stays in view, which a tail of every suite's Executed line did not keep).
printf '%s\n' "$plain" | grep -A1 -E "^Test Suite 'All tests' (passed|failed)" | grep -vE '^--$'

# XCTest on the Mac: "<file>:<line>: error: -[Module.Class testName] : XCTAssert… failed …" for each assertion, and
# "Test Case '-[Module.Class testName]' failed (…)" for each failing test. Swift Testing: "✘ Test name() …".
# A compile error is "<file>:<line>:<col>: error: …", SwiftPM's own (a crash, a link failure) "error: …", a crash in the
# test "Fatal error: …"; swift test colours them even into a pipe, so they are matched with the colour stripped.
failures=$(printf '%s\n' "$plain" | grep -E ": error: |^error: |Test Case '.*' failed|^✘ |[Ff]atal error: " | awk '!seen[$0]++' | head -200)
if [ -z "$failures" ]; then
  printf '%s\n' "$plain" | grep -qE "^Test Suite 'All tests' passed" && exit 0
  echo
  echo "── No test totals (the whole output: $log) ──"
  printf '%s\n' "$plain" | tail -20
  exit 0
fi
names=$(printf '%s\n' "$plain" | grep -oE "Test Case '-\[[^]]+\]' failed" | sed -E "s/^Test Case '-\[(.*)\]' failed$/\1/" | awk '!seen[$0]++')
echo
echo "── Failures (the whole output: $log) ──"
if [ -n "$names" ]; then
  echo "Failing tests ($(printf '%s\n' "$names" | wc -l | tr -d ' ')):"
  printf '%s\n' "$names" | sed 's/^/  /'
  echo
fi
printf '%s\n' "$failures" | grep -vE "Test Case '.*' failed"
exit 0
