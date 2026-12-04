#!/usr/bin/env python3
"""Story 1909: the hot-reload check on a real package and on contaminated copies of it, one bundle at a time.

  scripts/native/test-hot-package.py <package.ipa>      (`just hot-package-check <ipa>`)

The package passes as built, unpacked or not. Each copy, with the hot library under another name or a small library linked
for hot reload in each bundle (the app, its extensions, the watch app and its widgets), with a binary linked to the hot
library, cut short, empty, unreadable, missing, with no app code, or with a damaged app binary, fails and names what it
found. The package itself is never changed. Not in `just test`: no package is kept in the repository.
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
HOT = ROOT / "scripts/native/hot.py"


def hot_library():
    shim = ROOT / "native/Build/hot/shim"
    found = sorted(shim.rglob("libHotShim.dylib")) if shim.exists() else []
    if not found:
        sdk = subprocess.run(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], capture_output=True, text=True)
        built = subprocess.run(["swift", "build", "--package-path", ROOT / "scripts/native/hot", "--scratch-path", shim,
                                "--force-resolved-versions", "--triple", "arm64-apple-ios18.0-simulator", "--sdk",
                                sdk.stdout.strip()], capture_output=True, text=True)
        found = sorted(shim.rglob("libHotShim.dylib")) if built.returncode == 0 else []
        if not found:
            sys.exit(f"test-hot-package: no hot library under {shim}, and it didn't build:\n{built.stderr[-2000:]}")
    return found[0]


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    ipa = pathlib.Path(sys.argv[1]).resolve()
    if not ipa.is_file():
        sys.exit(f"test-hot-package: no package at {ipa}")
    library = hot_library()
    before = ipa.stat().st_mtime_ns, ipa.stat().st_size
    tmp = pathlib.Path(tempfile.mkdtemp())
    misses = 0

    def check(name, path, rejected, names=""):
        nonlocal misses
        done = subprocess.run([HOT, "check", path], capture_output=True, text=True, timeout=600)
        said = done.stderr.replace(str(tmp), "")
        right = (done.returncode != 0) == rejected and names in said and "Traceback" not in said
        if rejected and done.returncode not in (0, 1):
            right = False
        misses += not right
        print("ok  " if right else "FAIL", name, f"(exit {done.returncode})", said.strip().splitlines()[-1:] if said else "")

    def packed(folder):
        out = folder.with_suffix(".ipa")
        subprocess.run(["ditto", "-c", "-k", "--norsrc", "--noextattr", "--keepParent", folder / "Payload", out], check=True)
        return out

    def copy():
        folder = tmp / "copy"
        shutil.rmtree(folder, ignore_errors=True)
        shutil.copytree(good, folder, symlinks=True)
        return folder, folder / "Payload/GrabberNative.app"

    try:
        good = tmp / "good"
        subprocess.run(["unzip", "-q", ipa, "-d", good], check=True)
        app = good / "Payload/GrabberNative.app"
        bundles = [pathlib.Path()] + [p.relative_to(app) for p in sorted(app.rglob("*")) if p.suffix in (".app", ".appex")]
        print("bundles:", ["the app" if b == pathlib.Path() else str(b) for b in bundles])
        source = "".join(f"int f{i}(int);\n" for i in range(5))
        source += "".join(f"int f{i}(int x) {{ return x > 9 ? x : f{(i + 1) % 5}(x + 1); }}\n" for i in range(5))
        (tmp / "five.c").write_text(source)
        small = tmp / "small.dylib"
        subprocess.run(["xcrun", "clang", "-O0", "-dynamiclib", "-Xlinker", "-interposable", tmp / "five.c", "-o", small],
                       check=True)

        check("the package as built passes", ipa, False)
        check("the package unpacked passes", good / "Payload", False)
        for bundle in bundles:
            where = "the app" if bundle == pathlib.Path() else str(bundle)
            for what, dylib in (("the hot library under another name", library), ("a small library linked for hot reload", small)):
                folder, copied = copy()
                frameworks = copied / bundle / "Frameworks"
                frameworks.mkdir(exist_ok=True)
                shutil.copy(dylib, frameworks / "plain.dylib")
                check(f"{what} in {where} fails", packed(folder), True, "plain.dylib")
        folder, copied = copy()
        subprocess.run(["xcrun", "-sdk", "iphonesimulator", "clang", "-arch", "arm64", "-mios-simulator-version-min=18.0",
                        "-dynamiclib", tmp / "five.c", library, "-o", copied / "linked.dylib"], check=True)
        check("a binary linked to the hot library fails", packed(folder), True, "linked.dylib")
        raw = ipa.read_bytes()
        (tmp / "cut.ipa").write_bytes(raw[: len(raw) // 2])
        check("a package cut short fails", tmp / "cut.ipa", True)
        (tmp / "empty.ipa").write_bytes(b"")
        check("an empty file fails", tmp / "empty.ipa", True)
        (tmp / "bare/Payload/GrabberNative.app").mkdir(parents=True)
        check("a package with no app code fails", packed(tmp / "bare"), True)
        shutil.copy(ipa, tmp / "locked.ipa")
        os.chmod(tmp / "locked.ipa", 0)
        check("an unreadable package fails", tmp / "locked.ipa", True)
        check("a missing package fails", tmp / "none.ipa", True)
        folder, copied = copy()
        binary = copied / "GrabberNative"
        binary.write_bytes(binary.read_bytes()[:2000])
        check("a damaged app binary fails", packed(folder), True, "GrabberNative")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if (ipa.stat().st_mtime_ns, ipa.stat().st_size) != before:
        print("FAIL the package itself was changed")
        misses += 1
    print(f"{misses} failed" if misses else "all passed")
    sys.exit(1 if misses else 0)


if __name__ == "__main__":
    main()
