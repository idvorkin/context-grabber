#!/usr/bin/env bash
# Story 1913 (bead context-grabber-h0ma): the host rung's `swift test` summary. The fixture is a real failing run
# (one assertion in MirrorLockedTests broken on purpose, 2026-12-06), with the per-test started/passed lines and the
# build's progress dropped; its failure sits ~1,100 lines before the end, under three other bundles' totals.
cd "$(dirname "$0")/../.." || exit 1
summary=scripts/native/host-test-summary.sh
fixture=scripts/native/fixtures/host-tests-failing.txt
tmp=$(mktemp -d "${TMPDIR:-/tmp}/host-test-summary.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
has() { grep -qF -- "$2" "$1"; }

name="ContextCoreTests.MirrorLockedTests testMixedErrorsReportOnlyTheOthers"
assertion='MirrorLockedTests.swift:36: error: -[ContextCoreTests.MirrorLockedTests testMixedErrorsReportOnlyTheOthers] : XCTAssertEqual failed: ("11") is not equal to ("99")'

# The bug: the old filter's last 20 lines on this run never reach the failure.
grep -E "Test Suite 'All tests'|Executed|failed|error" "$fixture" | tail -20 >"$tmp/old"
if has "$tmp/old" "$assertion"; then bad "the fixture still shows the bug: the old tail hides the assertion"
else ok "the fixture still shows the bug: the old tail hides the assertion"; fi

"$summary" "$tmp/failing.log" <"$fixture" >"$tmp/out"
status=$?
if [ "$status" -eq 0 ]; then ok "a failing run: the summary exits 0 (pipefail carries swift test's status)"
else bad "a failing run: the summary exits 0, got $status"; fi
if has "$tmp/out" "  $name"; then ok "a failing run: names the failing test"; else bad "a failing run: names the failing test"; fi
if has "$tmp/out" "$assertion"; then ok "a failing run: prints the assertion line"; else bad "a failing run: prints the assertion line"; fi
if has "$tmp/out" "Failing tests (1):"; then ok "a failing run: counts the failing tests"; else bad "a failing run: counts the failing tests"; fi
if has "$tmp/out" "the whole output: $tmp/failing.log"; then ok "a failing run: says where the whole output is"
else bad "a failing run: says where the whole output is"; fi
if cmp -s "$fixture" "$tmp/failing.log"; then ok "a failing run: the whole output is kept"; else bad "a failing run: the whole output is kept"; fi
if has "$tmp/out" "Executed 2081 tests, with 1 test skipped and 1 failure"; then ok "a failing run: the failing bundle's totals stay"
else bad "a failing run: the failing bundle's totals stay"; fi
if tail -1 "$tmp/out" | grep -qF -- "$assertion"; then ok "a failing run: the assertion is the last thing printed"
else bad "a failing run: the assertion is the last thing printed ($(tail -1 "$tmp/out"))"; fi

# A passing run: the fixture's passing bundles alone print their totals and no failures section.
grep -vE ": error: |' failed|failed at" "$fixture" >"$tmp/passing.txt"
"$summary" "$tmp/passing.log" <"$tmp/passing.txt" >"$tmp/out"
if has "$tmp/out" "Executed 1193 tests, with 0 failures"; then ok "a passing run: prints the totals"; else bad "a passing run: prints the totals"; fi
if has "$tmp/out" "Failures"; then bad "a passing run: no failures section"; else ok "a passing run: no failures section"; fi

# A compile error: no suite ran, and the error line is what shows. swift test colours it even into a pipe, as the
# fixture's warnings are ("<file>:<line>:<col>: ESC[1;33mwarning: ESC[1;39m…"), and SwiftPM's own line follows.
e=$'\033'
printf '%s\n' "Building for debugging..." \
  "/repo/native/ContextCore/Sources/ContextCore/Mirror/MirrorGrab.swift:74:5: ${e}[1;31merror: ${e}[1;39mcannot find 'fial' in scope${e}[0;0m" \
  "${e}[1;31merror: ${e}[0mfatalError" >"$tmp/compile.txt"
"$summary" "$tmp/compile.log" <"$tmp/compile.txt" >"$tmp/out"
if has "$tmp/out" "MirrorGrab.swift:74:5: error: cannot find 'fial' in scope"; then ok "a compile error: prints it"
else bad "a compile error: prints it"; fi
if has "$tmp/out" "the whole output: $tmp/compile.log"; then ok "a compile error: says where the whole output is"
else bad "a compile error: says where the whole output is"; fi

# A test that crashes: SwiftPM's own "error: Exited with unexpected signal code 11", no assertion, no totals.
printf '%s\n' "Test Suite 'All tests' started at 2026-12-06 10:00:00.000." \
  "${e}[1;31merror: ${e}[0mExited with unexpected signal code 11" >"$tmp/crash.txt"
"$summary" "$tmp/crash.log" <"$tmp/crash.txt" >"$tmp/out"
if has "$tmp/out" "error: Exited with unexpected signal code 11"; then ok "a crash: prints SwiftPM's error"
else bad "a crash: prints SwiftPM's error"; fi

# Output with no totals and nothing recognised as a failure still names the kept output, never prints nothing.
printf '%s\n' "Building for debugging..." "something unexpected" >"$tmp/odd.txt"
"$summary" "$tmp/odd.log" <"$tmp/odd.txt" >"$tmp/out"
if has "$tmp/out" "the whole output: $tmp/odd.log" && has "$tmp/out" "something unexpected"; then
  ok "no totals: names the kept output and shows its end"
else bad "no totals: names the kept output and shows its end"; fi

# The log's place by default, from anywhere.
(cd "$tmp" && HOST_TEST_LOG="$tmp/env.log" "$OLDPWD/$summary" <"$OLDPWD/$fixture" >/dev/null)
if [ -s "$tmp/env.log" ]; then ok "HOST_TEST_LOG names the kept output"; else bad "HOST_TEST_LOG names the kept output"; fi

exit $fail
