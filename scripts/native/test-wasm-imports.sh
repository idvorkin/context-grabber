#!/usr/bin/env bash
# Story 1930 (bead context-grabber-nidy): run the import check on the real package and a fixture that exercises
# which targets, defines, dependency modules, and imports are visible in the board's WASI release build.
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
mkdir -p "$pkg/Sources/"{BoardWasm,Board,Wire,App,Apple}
cat >"$pkg/Package.swift" <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription
let essentialsOnly: [SwiftSetting] = [.define("FOUNDATION_ESSENTIALS_ONLY", .when(platforms: [.wasi]))]
let package = Package(
  name: "Fixture",
  targets: [
    .executableTarget(name: "BoardWasm", dependencies: ["Board"], swiftSettings: essentialsOnly),
    .target(name: "Board", dependencies: [
      .target(name: "Wire", condition: .when(platforms: [.wasi])),
      .target(name: "Apple", condition: .when(platforms: [.macOS])),
    ], swiftSettings: essentialsOnly + [
      .define("RELEASE_BRANCH", .when(platforms: [.wasi], configuration: .release)),
      .define("HOST_BRANCH", .when(platforms: [.macOS], configuration: .release)),
      .define("DEBUG_BRANCH", .when(platforms: [.wasi], configuration: .debug)),
    ]),
    .target(name: "Wire", swiftSettings: [
      .define("FOUNDATION_ESSENTIALS_ONLY", .when(platforms: [.macOS])),
      .define("FOUNDATION_ESSENTIALS_ONLY", .when(configuration: .debug)),
    ]),
    .target(name: "Apple"),
    .target(name: "App", dependencies: ["Board"], swiftSettings: essentialsOnly),
  ])
SWIFT
cat >"$pkg/Sources/Board/Guarded.swift" <<'SWIFT'
#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif
import RegexBuilder
#if os(macOS) || DEBUG || HOST_BRANCH || DEBUG_BRANCH || canImport(Apple) || !canImport(Wire)
  import Foundation
#endif
SWIFT
cat >"$pkg/Sources/BoardWasm/main.swift" <<'SWIFT'
#if !canImport(Board) || !canImport(Wire)
  import Foundation
#endif
SWIFT
printf 'import Foundation\n' >"$pkg/Sources/Wire/OtherBuild.swift"
printf 'import Foundation\n' >"$pkg/Sources/App/Unrelated.swift"
printf 'import Foundation\n' >"$pkg/Sources/Apple/Apple.swift"

out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -eq 0 ]; ok $? "only full Foundation in essentials-only WASI release sources is checked"

printf 'import Foundation\nlet ticker = 1\n' >"$pkg/Sources/Board/BoardPlaybackTicker.swift"
printf '#if canImport(Foundation)\n  import struct Foundation.Date\n#endif\n' >"$pkg/Sources/Board/SDK.swift"
printf '#if os(WASI) && !canImport(App)\n  import Foundation\n#endif\n' >"$pkg/Sources/Board/Dependency.swift"
printf '#if RELEASE_BRANCH\n  import Foundation\n#endif\n' >"$pkg/Sources/Board/Release.swift"
out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -eq 1 ] && [ "$(grep -c '^FAIL ' <<<"$out")" -eq 4 ]
ok $? "exactly four active Foundation imports fail"
for source in BoardPlaybackTicker SDK Dependency Release; do
  grep -q "$source.swift imports Foundation in the wasm build (Board builds" <<<"$out"
  ok $? "the active Foundation import in $source.swift is reported"
done

sed -i.bak 's/^let essentialsOnly:.*/let essentialsOnly: [SwiftSetting] = []/' "$pkg/Package.swift"
out=$(python3 "$check" "$pkg" 2>&1); st=$?
[ $st -eq 1 ] && grep -q "no BoardWasm release target in .* defines FOUNDATION_ESSENTIALS_ONLY" <<<"$out"
ok $? "a package with no essentials-only target fails rather than pass with nothing checked"
exit $fail
