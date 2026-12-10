#!/usr/bin/env python3
"""Story 1930 (bead context-grabber-nidy): the board wasm's targets never import full Foundation where the wasm sees it.

ChatWireKit, BoardCore and BoardWasm build for WASI with FOUNDATION_ESSENTIALS_ONLY defined and import
FoundationEssentials alone. One plain `import Foundation` in any of their files compiles on the Mac and Linux, and on
wasm makes Foundation's and FoundationEssentials' members ambiguous across the whole module: main 4d92b0cec went red
on Larry's VM that way on 2026-12-09 (BoardPlaybackTicker.swift, fixed in #1728), and the Mac can't build wasm.

The targets and their release defines come from the BoardWasm dependency graph in `swift package dump-package`.
Their files come from `swift package describe`, as SwiftPM expands them. Swift's import prescan evaluates `#if`
for wasm32-wasi with the target's defines, dependency modules, and known WASI SDK modules. This includes Foundation,
so `#if canImport(Foundation)` exposes the import to the check even on a host without the wasm SDK.
Usage: check-wasm-imports.py [package-dir]   (default native/ContextCore)
"""
import json
import os
from pathlib import Path
import subprocess
import sys

DEFINE = "FOUNDATION_ESSENTIALS_ONLY"
WASI_MODULES = {
    "Foundation", "FoundationEssentials", "FoundationInternationalization", "RegexBuilder", "Swift",
    "Synchronization", "WASILibc", "_Concurrency", "_StringProcessing",
}


def swift_json(package, *args):
    return json.loads(subprocess.check_output(["swift", "package", "--package-path", str(package), *args], text=True))


def applies_in_wasi_release(condition):
    condition = condition or {}
    platforms = condition.get("platformNames")
    return (not platforms or "wasi" in platforms) and condition.get("config") in (None, "release")


def release_defines(target):
    defines = {"SWIFT_PACKAGE"}
    for setting in target["settings"]:
        kind = setting["kind"]
        if setting["tool"] == "swift" and "define" in kind and applies_in_wasi_release(setting.get("condition")):
            defines.add(kind["define"]["_0"])
    return defines


def release_dependencies(targets, name):
    modules = set()
    for dependency in targets[name]["dependencies"]:
        target, condition = dependency.get("target") or dependency["byName"]
        if applies_in_wasi_release(condition):
            modules.add(target)
            modules.update(release_dependencies(targets, target))
    return modules


def foundation_importers(command, files):
    output = subprocess.check_output([*command, *map(str, files)], text=True)
    if "Foundation" not in json.loads(output)["imports"]:
        return
    if len(files) == 1:
        yield files[0]
        return
    middle = len(files) // 2
    for group in (files[:middle], files[middle:]):
        yield from foundation_importers(command, group)


def main():
    package = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "native/ContextCore")
    manifest = swift_json(package, "dump-package")
    targets = {target["name"]: target for target in manifest["targets"]}
    wasm_targets = {"BoardWasm"} | release_dependencies(targets, "BoardWasm")
    defines = {name: release_defines(targets[name]) for name in sorted(wasm_targets)}
    essentials = {name: flags for name, flags in defines.items() if DEFINE in flags}
    if not essentials:
        print(f"FAIL wasm imports: no BoardWasm release target in {package} defines {DEFINE}; nothing to check")
        return 1
    described = {t["name"]: t for t in swift_json(package, "describe", "--type", "json")["targets"]}
    versions = manifest.get("swiftLanguageVersions") or [manifest["toolsVersion"]["_version"].split(".")[0]]
    version = max(versions, key=lambda value: tuple(map(int, value.split("."))))
    failed = False
    for name, flags in essentials.items():
        target = described[name]
        files = sorted(package / target["path"] / source for source in target["sources"])
        dependencies = {described[dep]["c99name"] for dep in release_dependencies(targets, name)}
        prescan = [
            "swiftc", "-frontend", "-scan-dependencies", "-import-prescan", "-suppress-warnings",
            "-nostdimport", "-parse-stdlib", "-module-name", target["c99name"], "-swift-version", version,
            "-target", "wasm32-unknown-wasi",
        ]
        for flag in sorted(flags):
            prescan.extend(["-D", flag])
        for module in sorted(WASI_MODULES | dependencies):
            prescan.extend(["-module-can-import", module])
        for path in foundation_importers(prescan, files):
            failed = True
            print(
                f"FAIL {os.path.relpath(path)} imports Foundation in the wasm build ({name} builds with {DEFINE}). "
                f"Use #if {DEFINE} / import FoundationEssentials / #else / "
                "import Foundation / #endif"
            )
    if failed:
        return 1
    print(f"ok   wasm imports: no full Foundation in {', '.join(essentials)} for WASI release")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, KeyError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"FAIL could not scan the wasm targets' imports: {error}")
