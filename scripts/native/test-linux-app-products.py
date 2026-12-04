#!/usr/bin/env python3
"""The Linux rung's app compile builds its own package for the app, the widgets and the share extension
(scripts/native/linux-app-package.sh). Each target there must depend on every package product native/project.yml gives
it, or an import in the app fails only on Linux (2026-12-04: BugKitTracing, then WatchRelayKit). Both sides are read
by their own tools: the project through `xcodegen dump`, the package through `swift package dump-package`. Mac only
(xcodegen)."""

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
NATIVE = ROOT / "native"
TARGETS = ("GrabberNative", "GrabberWidgets", "GrabberShare")


def project_products():
    """Each target's package products: a dependency names a product, or is the package's own product."""
    spec = json.loads(
        subprocess.check_output(["xcodegen", "dump", "--type", "json"], cwd=NATIVE, stderr=subprocess.DEVNULL))
    return {
        name: {dep.get("product") or dep["package"] for dep in spec["targets"][name].get("dependencies", [])
               if "package" in dep}
        for name in TARGETS
    }


def package_products():
    """Each target's dependencies in the package the Linux rung writes, as SwiftPM reads it."""
    with tempfile.TemporaryDirectory() as folder:
        manifest = subprocess.check_output([str(ROOT / "scripts/native/linux-app-package.sh"), str(NATIVE)])
        (Path(folder) / "Package.swift").write_bytes(manifest)
        package = json.loads(subprocess.check_output(["swift", "package", "dump-package"], cwd=folder))
    found = {}
    for target in package["targets"]:
        names = set()
        for dep in target["dependencies"]:
            for kind in ("product", "byName", "target"):
                if kind in dep:
                    names.add(dep[kind][0])
        found[target["name"]] = names
    return found


def main():
    if not shutil.which("xcodegen"):
        print("SKIP the Linux app compile's products: no xcodegen (a Mac check)")
        return 0
    want, have = project_products(), package_products()
    failed = False
    for name in TARGETS:
        missing = sorted(want[name] - have.get(name, set()))
        if missing:
            failed = True
            print(f"FAIL {name}: native/project.yml links {', '.join(missing)}, the Linux app compile doesn't")
    if not failed:
        print("ok   the Linux app compile links every package product native/project.yml gives the app, widgets and share")
    return int(failed)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(f"FAIL could not compare the Linux app compile's products: {error}")
