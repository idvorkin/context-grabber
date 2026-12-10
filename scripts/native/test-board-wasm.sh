#!/usr/bin/env bash
# Story 1503: builds the board's rules as WebAssembly (scripts/native/build-wasm.sh, same settings) and replays the
# recorded board sessions through the module under node (scripts/native/test-board-wasm.mjs).
# Story 1931 (bead context-grabber-nidy): on a box with no wasm Swift SDK it prints SKIP as its last line and exits 3,
# so a skip never reads as a pass (Larry, 2026-12-09: an earlier "pass" was a skip that exited 0). Set
# WASM_TEST_SKIP_OK=1 when a skip is fine (a box that never builds wasm); it then prints the same SKIP and exits 0.
# Any other failure fails.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=${WASM_OUT:-$here/../../native/Build/wasm/BoardWasm.wasm}
"$here/build-wasm.sh"
status=$?
if [ $status -eq 3 ]; then
  if [ "${WASM_TEST_SKIP_OK:-}" = 1 ]; then
    echo "SKIP board wasm: no wasm Swift SDK (WASM_TEST_SKIP_OK=1, so not a failure; nothing was tested)"
    exit 0
  fi
  echo "SKIP board wasm: no wasm Swift SDK found, nothing was tested. This is not a pass. Install the SDK, or set"
  echo "     WASM_SDK, LINUX_SWIFT_BIN or LINUX_LIB_DIR so swift can list it (scripts/native/build-wasm.sh lists the"
  echo "     settings), or set WASM_TEST_SKIP_OK=1 where a skip is fine."
  echo "SKIP board wasm: failing (exit 3)"
  exit 3
fi
[ $status -eq 0 ] || exit $status
command -v node >/dev/null || { echo "FAIL board wasm: no node on PATH"; exit 1; }
WASM_OUT="$out" node --no-warnings "$here/test-board-wasm.mjs" "$out"
