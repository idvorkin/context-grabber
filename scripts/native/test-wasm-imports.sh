#!/usr/bin/env bash
# Story 1930 (bead context-grabber-nidy): check-wasm-imports.py passes on the real package, and on a fixture package
# fails a plain Foundation import (BoardPlaybackTicker.swift's before #1728) and one behind `#if canImport`, naming the
# file, passes the guarded import every board file uses, and leaves targets without FOUNDATION_ESSENTIALS_ONLY alone.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 2
check=scripts/native/check-wasm-imports.py
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cg-wasm-imports.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { if [ "$1" = 0 ]; then echo "ok   $2"; else echo "FAIL $2"; echo "$out" | sed 's/^/     /'; fail=1; fi; }

out=$(python3 "$check" 2>&1); st=$?
[ $st -eq 0 ]; ok $? "the board wasm's real targets pass"

pkg=$tmp/pkg
mkdir -p "$pkg/Sources/Board" "$pkg/Sources/App"
cat >"$pkg/Package.swift" <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription
let essentialsOnly: [SwiftSetting] = [.define("FOUNDATION_ESSENTIALS_ONLY", .when(platforms: [.wasi]))]
let package = Package(
  name: "Fixture",
  targets: [
    .target(name: "Board", swiftSettings: essentialsOnly),
    .target(name: "App", dependencies: ["Board"]),
  ])
SWIFT
guarded='#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif
let a = 1'
printf '%s\n' "$guarded" >"$pkg/Sources/Board/Guarded.swift"
printf 'import Foundation\nlet b = 1\n' >"$pkg/Sources/App/Plain.swift"
printf '#if canImport(CoreGraphics)\n  import CoreGraphics\n#endif\nimport Board\nlet c = 1\n' >"$pkg/Sources/Board/Apple.swift"

out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -eq 0 ]; ok $? "the guarded import passes; a plain one in a target without the define is not checked"

printf '// The ticker before #1728.\n\nimport Foundation\n\nlet ticker = 1\n' >"$pkg/Sources/Board/Ticker.swift"
out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -ne 0 ] && grep -q "Ticker.swift imports Foundation in the wasm build (Board builds" <<<"$out" \
  && ! grep -q "Guarded.swift\|Plain.swift\|Apple.swift" <<<"$out"
ok $? "a plain import Foundation fails, naming that file alone"

printf '#if canImport(Foundation)\n  import Foundation\n#endif\nlet d = 1\n' >"$pkg/Sources/Board/Ticker.swift"
out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -ne 0 ] && grep -q "Ticker.swift imports Foundation" <<<"$out"
ok $? "an import behind #if canImport(Foundation) fails: the wasm toolchain has Foundation"

printf '#if os(macOS)\n  import Foundation\n#endif\nlet d = 1\n' >"$pkg/Sources/Board/Ticker.swift"
out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -eq 0 ]; ok $? "an import the wasm build never sees passes"

printf 'import CoreGraphics\nlet d = 1\n' >"$pkg/Sources/Board/Ticker.swift"
out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -ne 0 ] && grep -q "Ticker.swift imports CoreGraphics.*not on this check's list of modules the wasm has" <<<"$out"
ok $? "a module not on the wasm list fails too, saying so rather than giving the Foundation guard"

sed -i.bak 's/, swiftSettings: essentialsOnly//' "$pkg/Package.swift"
out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -ne 0 ] && grep -q "no target in .* defines FOUNDATION_ESSENTIALS_ONLY" <<<"$out"
ok $? "a package with no essentials-only target fails rather than pass with nothing checked"
exit $fail
