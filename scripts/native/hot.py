#!/usr/bin/env python3
"""Hot reload in the simulator (bead context-grabber-8eyz): save a Swift file and the running app redraws.

  hot.py start            builds and launches the app, then stays up until `hot.py stop`, Ctrl-C or the app ending.
                          Run it through `just hot`, which holds a build lane for as long as it is up.
  hot.py wait [--timeout S] [--file F]
                          waits for every file edited since the launch (or only F) to be in the running app.
                          0 reloaded and drawn; 1 it doesn't compile (file:line: error lines on stderr);
                          2 no session, nothing edited, or out of time; 3 this edit needs a rebuild (why on stderr).
  hot.py stop             ends the session and the app, and waits until both are gone.
  hot.py check <path…>    fails when a binary in an app or archive carries the hot library or is linked for hot reload.

The app is an ordinary Debug simulator build in its own folder (native/Build/hot) with a few settings on the command line,
and the library is loaded by simctl. Nothing in native/project.yml knows about them, so no other build can carry them.
A hot-reloaded screen is for looking. It never replaces a clean build before a merge.
"""
import argparse
import json
import os
import pathlib
import plistlib
import re
import signal
import subprocess
import sys
import time

ROOT = pathlib.Path(os.environ.get("HOT_ROOT") or pathlib.Path(__file__).resolve().parents[2])
HOT = ROOT / "native/Build/hot"
STATE, LOG = HOT / "session.json", HOT / "app.log"
SHIM = HOT / "shim"
BUNDLE = "com.idvorkin.grabbernative"
WATCHED = ["native/App", "native/Shared", "native/ContextCore/Sources"]
MARKERS = [b"libHotShim", b"InjectionLite", b"GRABBER_HOT"]
SELF_IMPORTS = 50
OK, BROKEN, NOTHING, REBUILD = 0, 1, 2, 3


def run(*cmd, **kw):
    return subprocess.run([str(c) for c in cmd], cwd=ROOT, **kw)


def die(message, code=NOTHING):
    print(f"hot: {message}", file=sys.stderr)
    sys.exit(code)


def alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def session():
    try:
        state = json.loads(STATE.read_text())
    except (FileNotFoundError, ValueError):
        return None
    return state if alive(state["pid"]) else None


def sources():
    for folder in WATCHED:
        yield from (ROOT / folder).rglob("*.swift")


def parse(text):
    """The app's output as a list of attempts, oldest first: file, when it started, and how it ended."""
    attempts = []
    errors = False
    for line in text.splitlines():
        if line.startswith("HOT "):
            errors = False
            try:
                event = json.loads(line[4:])
            except ValueError:
                continue
            kind = event.get("hot")
            if kind == "compiling":
                attempts.append({"file": event["file"], "t": event["t"], "end": None, "errors": [], "why": ""})
            elif attempts and kind == "failed":
                attempts[-1]["end"] = "broken"
            elif attempts and kind == "drawn" and attempts[-1]["end"] is None:
                attempts[-1]["end"], attempts[-1]["drawn"] = "ok", event["t"]
        elif "❌ Compilation failed" in line:
            errors = True
        elif errors and attempts and re.search(r"\.swift:\d+:\d+: error: ", line):
            if line.strip() not in attempts[-1]["errors"]:
                attempts[-1]["errors"].append(line.strip())
        elif attempts and re.search(r"Size of (a )?type|Linking failed", line):
            attempts[-1]["end"], attempts[-1]["why"] = "rebuild", line.split("🔥")[-1].strip(" ⚠️❌")
        elif "Could not locate command for" in line:
            name = re.search(r"([^/]+\.swift)", line)
            attempts.append({"file": name.group(1) if name else "?", "t": time.time(), "end": "rebuild", "errors": [],
                             "why": "the running build doesn't know this file"})
        elif attempts and "No symbols replaced" in line:
            attempts[-1]["end"], attempts[-1]["why"] = "rebuild", "nothing in the running app was replaced"
    return attempts


def verdict(edited, attempts):
    """What became of each edited file: {name: (end, attempt)}; end None means still waiting."""
    out = {}
    for path, mtime in edited.items():
        mine = [a for a in attempts if a["file"] == path.name and a["t"] >= mtime - 0.05]
        out[path] = (mine[-1]["end"], mine[-1]) if mine else (None, None)
    return out


def wait(args):
    state = session()
    if not state:
        die("no session; start one with `just hot`")
    deadline = time.time() + args.timeout
    only = None
    if args.file:
        only = (ROOT / args.file).resolve()
        if not only.is_file():
            die(f"no such file: {args.file}")
    while True:
        files = [only] if only else [p.resolve() for p in sources()]
        edited = {p: p.stat().st_mtime for p in files if p.exists() and p.stat().st_mtime > state["built"]}
        if not edited:
            die("nothing has been edited since the launch")
        new = sorted(p.name for p in edited if str(p.relative_to(ROOT.resolve())) not in state["known"])
        if new:
            die(f"{', '.join(new)} needs a rebuild: the running build doesn't have this file", REBUILD)
        ends = verdict(edited, parse(LOG.read_text(errors="replace")))
        broken = [a for end, a in ends.values() if end == "broken"]
        if broken:
            # A cached compile line is tried twice, so give a second try a moment to finish.
            time.sleep(1)
            ends = verdict(edited, parse(LOG.read_text(errors="replace")))
            broken = [a for end, a in ends.values() if end == "broken"]
            if broken:
                for attempt in broken:
                    for line in attempt["errors"] or [f"{attempt['file']}: doesn't compile; see {LOG}"]:
                        print(line, file=sys.stderr)
                sys.exit(BROKEN)
        rebuild = [a for end, a in ends.values() if end == "rebuild"]
        if rebuild:
            for attempt in rebuild:
                print(f"hot: {attempt['file']} needs a rebuild: {attempt['why']}", file=sys.stderr)
            sys.exit(REBUILD)
        if all(end == "ok" for end, _ in ends.values()):
            last = max(a["drawn"] for _, a in ends.values())
            print(json.dumps({"reloaded": sorted(p.name for p in ends), "drawn": last}))
            sys.exit(OK)
        if not session():
            die("the app or its session ended while waiting; see " + str(LOG))
        if time.time() > deadline:
            names = ", ".join(sorted(p.name for p, (end, _) in ends.items() if end != "ok"))
            die(f"not reloaded after {args.timeout:g} s: {names}")
        time.sleep(0.05)


def stop(_):
    state = session()
    if not state:
        print("hot: no session")
        return
    os.kill(state["pid"], signal.SIGTERM)
    end = time.time() + 30
    while alive(state["pid"]) and time.time() < end:
        time.sleep(0.1)
    if alive(state["pid"]):
        die(f"the session (pid {state['pid']}) didn't stop")
    print("hot: stopped")


def forget_commands():
    """InjectionLite keeps compile commands in /tmp between runs: a stale one builds the edit with another build's
    settings, and the app aborts when it draws it. Only this checkout's are dropped; other checkouts' stay."""
    cache = pathlib.Path("/tmp/InjectionLite_GrabberNative_iOS_Simulator_builds.plist")
    try:
        kept = plistlib.loads(cache.read_bytes())
    except (FileNotFoundError, plistlib.InvalidFileException):
        return
    kept = {k: v for k, v in kept.items() if not k.startswith(f"{ROOT}/")}
    cache.write_bytes(plistlib.dumps(kept))


def build_shim():
    sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], text=True).strip()
    done = run("swift", "build", "--package-path", "scripts/native/hot", "--scratch-path", SHIM, "--force-resolved-versions",
               "--triple", "arm64-apple-ios17.0-simulator", "--sdk", sdk, capture_output=True, text=True)
    if done.returncode:
        die("the hot library didn't build:\n" + (done.stdout + done.stderr)[-3000:], BROKEN)
    found = sorted(SHIM.rglob("libHotShim.dylib"))
    if not found:
        die(f"no libHotShim.dylib under {SHIM}", BROKEN)
    return found[0]


def start(_):
    if not os.environ.get("BUILD_LANE"):
        die("run it through `just hot`: a simulator is driven only from a build lane")
    if session():
        die("a session is already up in this checkout; `just hot-stop` first")
    HOT.mkdir(parents=True, exist_ok=True)
    (HOT / "prime").mkdir(exist_ok=True)
    name = subprocess.check_output([ROOT / "scripts/native/build-lane.sh", "sim", os.environ.get("SIM", "iPhone 17")],
                                   text=True, cwd=ROOT).strip()
    udid = subprocess.check_output([ROOT / "scripts/native/sim-udid.sh", name], text=True, cwd=ROOT).strip()
    shim = build_shim()
    forget_commands()
    built = time.time()
    known = sorted(str(p.relative_to(ROOT)) for p in sources())
    if run("just", "native-project").returncode or run("scripts/native/sim-boot.sh", name).returncode:
        die("no project or no simulator", BROKEN)
    print("hot: building…", flush=True)
    log = HOT / "build.log"
    with log.open("w") as out:
        done = run("xcodebuild", "-project", "native/GrabberNative.xcodeproj", "-scheme", "GrabberNative", "-configuration",
                   "Debug", "-derivedDataPath", HOT, "-destination", f"platform=iOS Simulator,id={udid}",
                   "CODE_SIGN_IDENTITY=-", "CODE_SIGN_STYLE=Manual", "GIT_SHA=hot",
                   "OTHER_LDFLAGS=$(inherited) -Xlinker -interposable", "EMIT_FRONTEND_COMMAND_LINES=YES",
                   "OTHER_SWIFT_FLAGS=$(inherited) -enable-private-imports -enable-experimental-feature OpaqueTypeErasure",
                   "COMPILATION_CACHE_ENABLE_CACHING=NO", "build", stdout=out, stderr=subprocess.STDOUT)
    if done.returncode:
        for line in [x for x in log.read_text(errors="replace").splitlines() if "error:" in x][:10]:
            print(line, file=sys.stderr)
        die(f"the build failed; {log}", BROKEN)
    logs = sorted((HOT / "Logs/Build").glob("*.xcactivitylog"), key=lambda p: p.stat().st_mtime)
    app = HOT / "Build/Products/Debug-iphonesimulator/GrabberNative.app"
    run("xcrun", "simctl", "terminate", udid, BUNDLE, capture_output=True)
    if run("xcrun", "simctl", "install", udid, app).returncode:
        die("the install failed", BROKEN)
    LOG.unlink(missing_ok=True)
    env = dict(os.environ, SIMCTL_CHILD_GRABBER_HOT="1", SIMCTL_CHILD_GRABBER_SILENT="1",
               SIMCTL_CHILD_DYLD_INSERT_LIBRARIES=str(shim),
               SIMCTL_CHILD_INJECTION_DIRECTORIES=",".join(str(ROOT / d) for d in WATCHED + ["native/Build/hot/prime"]))
    launched = run("xcrun", "simctl", "launch", f"--stdout={LOG}", f"--stderr={LOG}.err", udid, BUNDLE,
                   "-HotReloadingBuildLogsDir", logs[-1], env=env, capture_output=True, text=True)
    pid = re.search(r": (\d+)", launched.stdout)
    if launched.returncode or not pid:
        die("the launch failed: " + launched.stderr, BROKEN)
    app_pid = int(pid.group(1))

    def end(*_):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, end)
    try:
        limit = time.time() + 30
        while not (LOG.exists() and '"ready"' in LOG.read_text(errors="replace")):
            if time.time() > limit or not alive(app_pid):
                die(f"the app didn't come up with the hot library; {LOG}", BROKEN)
            time.sleep(0.1)
        # The watcher spends the first file event it sees on finding its place, so give it one that isn't an edit.
        time.sleep(2)
        (HOT / "prime/prime.txt").write_text(str(time.time()))
        time.sleep(1.5)
        STATE.write_text(json.dumps({"pid": os.getpid(), "app": app_pid, "udid": udid, "built": built, "known": known,
                                     "ready": time.time()}))
        print(f"hot: ready on {name}. Edit a view, then `just hot-wait`; `just hot-stop` when done.", flush=True)
        while alive(app_pid):
            time.sleep(0.5)
        die(f"the app ended; {LOG}", BROKEN)
    except KeyboardInterrupt:
        print("hot: stopping", flush=True)
    finally:
        STATE.unlink(missing_ok=True)
        run("xcrun", "simctl", "terminate", udid, BUNDLE, capture_output=True)


def self_imports(path):
    """How many of its own symbols a binary links to through the loader: thousands in a hot build, a few otherwise."""
    done = subprocess.run(["xcrun", "dyld_info", "-imports", str(path)], capture_output=True, text=True)
    if done.returncode:
        die(f"check: can't read {path}: {done.stderr.strip()}", BROKEN)
    return done.stdout.count("(from <this-image>)")


def check(args):
    bad, binaries = [], 0
    for arg in args.paths:
        root = pathlib.Path(arg)
        if not root.exists():
            die(f"check: no {root}")
        files = [root] if root.is_file() else [p for p in root.rglob("*") if p.is_file() and not p.is_symlink()]
        for path in files:
            with path.open("rb") as file:
                if file.read(4) not in (b"\xcf\xfa\xed\xfe", b"\xca\xfe\xba\xbe"):
                    continue
            binaries += 1
            data = path.read_bytes()
            bad += [f"{path}: carries {m.decode()}" for m in MARKERS if m in data]
            count = self_imports(path)
            if count > SELF_IMPORTS:
                bad.append(f"{path}: linked for hot reload ({count} links to itself)")
    if not binaries:
        bad.append("no binary to check in " + " ".join(args.paths))
    for line in bad:
        print("FAIL hot check: " + line, file=sys.stderr)
    sys.exit(BROKEN if bad else OK)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(required=True)
    sub.add_parser("start").set_defaults(go=start)
    waiter = sub.add_parser("wait")
    waiter.add_argument("--timeout", type=float, default=30)
    waiter.add_argument("--file")
    waiter.set_defaults(go=wait)
    sub.add_parser("stop").set_defaults(go=stop)
    checker = sub.add_parser("check")
    checker.add_argument("paths", nargs="+")
    checker.set_defaults(go=check)
    args = parser.parse_args()
    args.go(args)


if __name__ == "__main__":
    main()
