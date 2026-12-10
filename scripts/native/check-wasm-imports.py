#!/usr/bin/env python3
"""Story 1930 (bead context-grabber-nidy): the board wasm's targets never import full Foundation where the wasm sees it.

ChatWireKit, BoardCore and BoardWasm build for WASI with FOUNDATION_ESSENTIALS_ONLY defined and import
FoundationEssentials alone. One plain `import Foundation` in any of their files compiles on the Mac and Linux, and on
wasm makes Foundation's and FoundationEssentials' members ambiguous across the whole module: main 4d92b0cec went red
on Larry's VM that way on 2026-12-09 (BoardPlaybackTicker.swift, fixed in #1728), and the Mac can't build wasm.

The targets are read from the package (`swift package dump-package`): every one whose Swift settings define
FOUNDATION_ESSENTIALS_ONLY, so a new one is checked without editing this. Their files come from `swift package
describe`, as SwiftPM expands them. Each target's imports are judged by swiftc's import prescan for a wasm32-wasi
target with that define set, so `#if` branches count as the wasm build sees them, not as a line match would. The wasm
toolchain has Foundation, so `#if canImport(Foundation)` is true there and an import behind it fails too.
Fails naming each file and the module it imports that an essentials-only wasm build can't have.
Usage: check-wasm-imports.py [package-dir]   (default native/ContextCore)
"""
import json
import os
from pathlib import Path
import subprocess
import sys

DEFINE = "FOUNDATION_ESSENTIALS_ONLY"
# What an essentials-only target may import on wasm, besides the package's own targets.
ALLOWED = {"FoundationEssentials", "Swift", "_Concurrency", "_StringProcessing", "Synchronization", "WASILibc"}
# What the wasm toolchain has but these targets must not import: `#if canImport` of them is true on wasm.
PRESENT_BUT_FORBIDDEN = {"Foundation", "FoundationInternationalization"}


def swift_json(package, *args):
    return json.loads(subprocess.check_output(["swift", "package", "--package-path", str(package), *args], text=True))


def defines_essentials(target):
    for setting in target.get("settings") or []:
        define = setting.get("kind", {}).get("define", {})
        if setting.get("tool") == "swift" and define.get("_0") == DEFINE:
            return True
    return False


def imports(command, files):
    output = subprocess.check_output([*command, *map(str, files)], text=True)
    return set(json.loads(output)["imports"])


def locate(command, files, allowed):
    bad = imports(command, files) - allowed
    if not bad:
        return
    if len(files) == 1:
        yield from ((files[0], module) for module in sorted(bad))
        return
    middle = len(files) // 2
    for group in (files[:middle], files[middle:]):
        yield from locate(command, group, allowed)


def main():
    package = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "native/ContextCore")
    manifest = swift_json(package, "dump-package")
    names = sorted(t["name"] for t in manifest["targets"] if defines_essentials(t))
    if not names:
        print(f"FAIL wasm imports: no target in {package} defines {DEFINE}; nothing to check")
        return 1
    described = {t["name"]: t for t in swift_json(package, "describe", "--type", "json")["targets"]}
    own = {t["name"] for t in manifest["targets"]}
    violations = []
    for name in names:
        target = described[name]
        files = sorted(package / target["path"] / source for source in target["sources"])
        allowed = ALLOWED | own
        prescan = [
            "swiftc", "-frontend", "-scan-dependencies", "-import-prescan", "-suppress-warnings",
            "-nostdimport", "-parse-stdlib", "-module-name", name, "-swift-version", "5",
            "-target", "wasm32-unknown-wasi", "-D", "SWIFT_PACKAGE", "-D", DEFINE,
        ]
        for module in sorted(allowed | PRESENT_BUT_FORBIDDEN):
            prescan.extend(["-module-can-import", module])
        for configuration in ([], ["-D", "DEBUG"]):
            violations.extend((name, *hit) for hit in locate([*prescan, *configuration], files, allowed))
    for name, path, module in sorted(set(violations)):
        where = f"FAIL {os.path.relpath(path)} imports {module} in the wasm build ({name} builds with {DEFINE})."
        if module in PRESENT_BUT_FORBIDDEN:
            print(
                f"{where} Import it as every board file does: #if {DEFINE} / import FoundationEssentials / #else / "
                "import Foundation / #endif"
            )
        else:
            print(
                f"{where} It is not on this check's list of modules the wasm has: guard it out of the wasm build, or, "
                "if the wasm SDK has it, add it to ALLOWED in scripts/native/check-wasm-imports.py"
            )
    if violations:
        return 1
    print(f"ok   wasm imports: {', '.join(names)} import only FoundationEssentials where the wasm build sees them")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, KeyError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"FAIL could not scan the wasm targets' imports: {error}")
