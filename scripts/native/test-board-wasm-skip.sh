#!/usr/bin/env bash
# Story 1931 (bead context-grabber-nidy): just wasm-test with no wasm Swift SDK prints SKIP and exits 3, and
# exits 0 with SKIP only when WASM_TEST_SKIP_OK=1. A fake swift whose `swift sdk list` shows no wasm SDK
# stands in (through LINUX_SWIFT_BIN, as build-wasm.sh reads it), so nothing is built: wasm runs on Larry's VM.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 2
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cg-wasm-skip.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
printf '#!/bin/sh\n[ "$1 $2" = "sdk list" ] && { echo "swift-6.4.3-RELEASE_static-linux-0.0.1"; exit 0; }\nexit 1\n' >"$tmp/swift"
chmod +x "$tmp/swift"
fail=0
ok() { if [ "$1" = 0 ]; then echo "ok   $2"; else echo "FAIL $2"; echo "$out" | sed 's/^/     /'; fail=1; fi; }

out=$(env -u WASM_SDK -u WASM_TEST_SKIP_OK LINUX_SWIFT_BIN="$tmp" just wasm-test 2>&1); st=$?
[ $st -eq 3 ] && grep -q '^SKIP board wasm: no wasm Swift SDK' <<<"$out"
ok $? "no wasm SDK: SKIP and exit 3"

out=$(env -u WASM_SDK WASM_TEST_SKIP_OK=1 LINUX_SWIFT_BIN="$tmp" just wasm-test 2>&1); st=$?
[ $st -eq 0 ] && grep -q '^SKIP board wasm: no wasm Swift SDK' <<<"$out"
ok $? "no wasm SDK with WASM_TEST_SKIP_OK=1: SKIP and exit 0"

out=$(env -u WASM_SDK WASM_TEST_SKIP_OK=yes LINUX_SWIFT_BIN="$tmp" just wasm-test 2>&1); st=$?
[ $st -eq 3 ] && grep -q '^SKIP board wasm: no wasm Swift SDK' <<<"$out"
ok $? "only WASM_TEST_SKIP_OK=1 opts out"
# Larry's VM with LINUX_LIB_DIR unset: swift itself can't run, so `swift sdk list` fails rather than list nothing.
printf '#!/bin/sh\necho "error while loading shared libraries" >&2\nexit 127\n' >"$tmp/swift"
out=$(env -u WASM_SDK -u WASM_TEST_SKIP_OK LINUX_SWIFT_BIN="$tmp" just wasm-test 2>&1); st=$?
[ $st -eq 3 ] && grep -q '^SKIP board wasm: no wasm Swift SDK' <<<"$out"
ok $? "a swift that can't run: SKIP and exit 3"
exit $fail
