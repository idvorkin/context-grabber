#!/usr/bin/env python3
"""Hot reload in the simulator (bead context-grabber-8eyz): save a Swift file and the running app redraws.

  hot.py start            builds and launches the app, then stays up until `hot.py stop`, Ctrl-C or the app ending.
                          Run it through `just hot`, which holds a build lane for as long as it is up.
  hot.py wait             waits up to 30 s for every file edited since the launch to be on screen in the running app.
                          0 reloaded and displayed; 1 it doesn't compile (file:line: error lines on stderr);
                          2 no session, nothing edited, or out of time; 3 this edit needs a rebuild (why on stderr).
  hot.py stop             ends the session, at any point from its first second, and puts the normal app back on the
                          simulator. 0 only when the app has ended and the normal one is back; 1 says what is left.
  hot.py check <path…>    fails when an app, archive or .ipa carries the hot library or is linked for hot reload, or
                          when that can't be told.

The app is an ordinary Debug simulator build in its own folder (native/Build/hot) with a few settings on the command line,
and the library is loaded by simctl. native/project.yml has none of those settings, only a device build's `check`.
A hot-reloaded screen is for looking. It never replaces a clean build before a merge.
"""
import argparse
import fcntl
import hashlib
import json
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
HOT = ROOT / "native/Build/hot"
STATE, LOG, OWNER = HOT / "session.json", HOT / "app.log", HOT / "session.lock"
SHIM, COMMANDS = HOT / "shim", HOT / "commands"
BUNDLE = "com.idvorkin.grabbernative"
SOURCES = ["native/App", "native/Shared", "native/ContextCore/Sources/ContextCore",
           "native/ContextCore/Sources/WatchRelayKit"]
WAIT = 30
MACHO = {b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"}
LIBRARY = re.compile(r"libHotShim|@interface Injection(Lite|Next|Client)\b|\s_hot_start$", re.M)
OK, BROKEN, NOTHING, REBUILD = 0, 1, 2, 3
stopping = False


class Stopped(Exception):
    pass


def ask_to_stop(*_):
    global stopping
    stopping = True


def end_group(child):
    for sig, limit in ((signal.SIGTERM, 10), (signal.SIGKILL, 10)):
        end = time.time() + limit
        try:
            os.killpg(child.pid, sig)
            while time.time() < end:
                child.poll()
                os.killpg(child.pid, 0)
                time.sleep(0.1)
        except (ProcessLookupError, PermissionError):
            child.wait()
            return


def run(*cmd, capture=False, stoppable=True, env=None):
    """Runs a command in a process group of its own, so a stop ends all of it. Returns its exit status and output."""
    if stoppable and stopping:
        raise Stopped
    with subprocess.Popen([str(c) for c in cmd], cwd=ROOT, env=env, text=True, errors="replace", start_new_session=True,
                          stdout=subprocess.PIPE if capture else None,
                          stderr=subprocess.STDOUT if capture else None) as child:
        while True:
            try:
                out, _ = child.communicate(timeout=0.2)
                return child.returncode, out
            except subprocess.TimeoutExpired:
                if stoppable and stopping:
                    end_group(child)
                    raise Stopped from None


def simctl(*args, env=None):
    return run("xcrun", "simctl", *args, capture=True, stoppable=False, env=env)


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


def private(path):
    path.touch(mode=0o600)
    path.chmod(0o600)
    return path


def lock(kind):
    """The session's owner holds this for its whole life; asking for it shared tells whether there is one."""
    HOT.mkdir(parents=True, exist_ok=True)
    handle = private(OWNER).open("w")
    try:
        fcntl.flock(handle, kind | fcntl.LOCK_NB)
    except BlockingIOError:
        handle.close()
        return None
    return handle


def owned():
    handle = lock(fcntl.LOCK_SH)
    if handle:
        handle.close()
    return handle is None


def saved():
    try:
        return json.loads(STATE.read_text())
    except (FileNotFoundError, ValueError):
        return None


def save(state):
    part = private(STATE.with_suffix(".part"))
    part.write_text(json.dumps(state))
    part.replace(STATE)


def sources():
    for folder in SOURCES:
        yield from (ROOT / folder).rglob("*.swift")


def parse(text):
    """The app's output as its attempts, oldest first: the file, which save of it, and how it ended."""
    attempts = {}
    latest = None
    for line in text.splitlines():
        if line.startswith("HOT "):
            try:
                event = json.loads(line[4:])
            except ValueError:
                continue
            kind = event["hot"]
            if kind == "compiling":
                latest = attempts[event["id"]] = {"file": os.path.realpath(event["file"]), "mtime": event["mtime"],
                                                  "end": None, "errors": [], "why": ""}
            elif kind == "broken":
                attempts[event["id"]]["end"] = "broken"
            elif kind == "refused":
                attempts[event["id"]].update(end="rebuild", why=event["why"])
            elif kind == "drawn" and attempts[event["id"]]["end"] is None:
                attempts[event["id"]].update(end="ok", drawn=event["t"])
        elif latest and latest["end"] is None:
            if re.search(r"\.swift:\d+:\d+: error: ", line) and line.strip() not in latest["errors"]:
                latest["errors"].append(line.strip())
            elif "No symbols replaced" in line:
                latest.update(end="rebuild", why="nothing in the running app was replaced")
    return list(attempts.values())


def verdict(edited, attempts):
    """What became of the last save of each edited file: (end, attempt), or (None, None) while it is still waiting."""
    out = {}
    for path, mtime in edited.items():
        mine = [a for a in attempts if a["file"] == str(path) and a["mtime"] == mtime]
        out[path] = (mine[-1]["end"], mine[-1]) if mine else (None, None)
    return out


def wait(_):
    state = saved()
    if not owned() or not state:
        die("no session; start one with `just hot`")
    if not state["ready"]:
        die("the session is still starting or already stopping")
    deadline = time.time() + WAIT
    known = set(state["known"])
    while True:
        found = {str(p.relative_to(ROOT)): p.resolve() for p in sources()}
        changed = [f"{name} (new)" for name in sorted(found.keys() - known)]
        changed += [f"{name} (removed)" for name in sorted(known - found.keys())]
        if changed:
            die(f"needs a rebuild: {', '.join(changed)}: not what the running build was made from", REBUILD)
        try:
            times = {p: p.stat().st_mtime_ns for p in found.values()}
        except FileNotFoundError:
            continue
        edited = {p: t for p, t in times.items() if t > state["built"]}
        if not edited:
            die("nothing has been edited since the launch")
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
                print(f"hot: {pathlib.Path(attempt['file']).name} needs a rebuild: {attempt['why']}", file=sys.stderr)
            sys.exit(REBUILD)
        if all(end == "ok" for end, _ in ends.values()):
            last = max(a["drawn"] for _, a in ends.values())
            print(json.dumps({"reloaded": sorted(p.name for p in ends), "drawn": last}))
            sys.exit(OK)
        if not owned():
            die("the app or its session ended while waiting; see " + str(LOG))
        if time.time() > deadline:
            names = ", ".join(sorted(p.name for p, (end, _) in ends.items() if end != "ok"))
            die(f"not reloaded after {WAIT} s: {names}")
        time.sleep(0.05)


def stop(_):
    state = saved()
    if owned():
        if not state:
            die("the session is only just starting; try again", BROKEN)
        os.kill(state["pid"], signal.SIGTERM)
        end = time.time() + 180
        while owned():
            if time.time() > end:
                die(f"the session (pid {state['pid']}) didn't stop", BROKEN)
            time.sleep(0.1)
        state = saved()
        if not state:
            print("hot: stopped")
            return
    if not state:
        print("hot: no session")
        return
    die(state.get("left") or "the last session was killed: its app may still be running and installed on simulator "
        f"{state.get('udid')}; install a normal build over it (never erase the simulator)", BROKEN)


def logged(name, done, *cmd):
    """Through the build wrapper, which takes Xcode's account tokens out before anything reaches the log or the screen."""
    private(HOT / f"{name}.log")
    env = dict(os.environ, NATIVE_LOG_DIR=str(HOT))
    if run("scripts/native/xcodebuild-log.sh", name, done, *cmd, env=env)[0]:
        die(f"the {name} failed; {HOT / name}.log", BROKEN)


def build_shim():
    code, sdk = run("xcrun", "--sdk", "iphonesimulator", "--show-sdk-path", capture=True)
    if code:
        die("no simulator SDK", BROKEN)
    logged("shim-build", "Build complete!", "swift", "build", "--package-path", "scripts/native/hot", "--scratch-path",
           SHIM, "--force-resolved-versions", "--triple", "arm64-apple-ios18.0-simulator", "--sdk", sdk.strip())
    found = sorted(SHIM.rglob("libHotShim.dylib"))
    if not found:
        die(f"no libHotShim.dylib under {SHIM}", BROKEN)
    return found[0]


def installed(udid, kind):
    code, out = simctl("get_app_container", udid, BUNDLE, kind)
    return pathlib.Path(out.strip()) if code == 0 and out.strip() else None


def normal(udid):
    return HOT / "normal" / udid / "GrabberNative.app"


def put_aside(udid):
    """The normal app on the simulator, kept to be put back. A hot one, left by a killed session, never replaces it."""
    app = installed(udid, "app")
    if not app or problems(app):
        return
    keep = normal(udid)
    part = keep.with_suffix(".part")
    shutil.rmtree(part, ignore_errors=True)
    keep.parent.mkdir(parents=True, exist_ok=True)
    if run("cp", "-cRp", app, part, stoppable=False)[0]:
        die("the normal app couldn't be kept to put back", BROKEN)
    shutil.rmtree(keep, ignore_errors=True)
    part.replace(keep)


def shut_down(state):
    """Ends the app and puts the normal one back over it, so its data stays. Returns what couldn't be done."""
    udid = state.get("udid")
    if not state.get("installed"):
        return []
    left = []
    simctl("terminate", udid, BUNDLE)
    end = time.time() + 15
    while state.get("app") and alive(state["app"]) and time.time() < end:
        time.sleep(0.1)
    if state.get("app") and alive(state["app"]):
        left.append(f"the app (pid {state['app']}) didn't end")
    data = installed(udid, "data")
    for scrap in (data / "tmp").glob("eval*") if data else []:
        shutil.rmtree(scrap) if scrap.is_dir() else scrap.unlink(missing_ok=True)
    keep = normal(udid)
    if not keep.exists():
        left.append(f"no normal app was on simulator {udid} to put back: the hot build is still installed; install a "
                    "normal build over it (never erase the simulator)")
        return left
    if simctl("install", udid, keep)[0]:
        left.append(f"the normal app couldn't be put back on simulator {udid}; it is kept at {keep}")
        return left
    app = installed(udid, "app")
    if not app or problems(app):
        left.append(f"the app on simulator {udid} is still the hot build; the normal one is kept at {keep}")
        return left
    shutil.rmtree(keep)
    return left


def up(state):
    """From the first build to the app's end: whatever stops it, start() shuts down what it had reached."""
    code, name = run("scripts/native/build-lane.sh", "sim", os.environ.get("SIM", "iPhone 17"), capture=True)
    if code:
        die("no simulator for this lane: " + name, BROKEN)
    name = name.strip().splitlines()[-1]
    code, udid = run("scripts/native/sim-udid.sh", name, capture=True)
    if code:
        die("no simulator: " + udid, BROKEN)
    udid = state["udid"] = udid.strip()
    shim = build_shim()
    state["built"] = time.time_ns()
    state["known"] = sorted(str(p.relative_to(ROOT)) for p in sources())
    # Bead context-grabber-c7wt: hot reload's simulator keeps the whole keep-list (sim-needs.txt's @hot line): a person
    # using the app by hand can reach any service, and sim-boot's default is now fully slim.
    code, profiles = run("scripts/native/sim-needs.py", "profiles", "@hot", capture=True, stoppable=False)
    if code:
        die("couldn't read hot reload's needs from scripts/native/sim-needs.txt: " + profiles.strip(), BROKEN)
    boot_env = {**os.environ, "SIM_PROFILES": profiles.strip()}
    if run("just", "native-project")[0] or run("scripts/native/sim-boot.sh", name, env=boot_env)[0]:
        die("no project or no simulator", BROKEN)
    print("hot: building…", flush=True)
    settings = ["CODE_SIGN_IDENTITY=-", "CODE_SIGN_STYLE=Manual", "GIT_SHA=hot",
                "OTHER_LDFLAGS=$(inherited) -Xlinker -interposable", "EMIT_FRONTEND_COMMAND_LINES=YES",
                "OTHER_SWIFT_FLAGS=$(inherited) -enable-private-imports -enable-experimental-feature OpaqueTypeErasure",
                "COMPILATION_CACHE_ENABLE_CACHING=NO"]
    # The reloader finds a file's compile command in a build log, and an incremental build logs only what it compiled;
    # Xcode also prunes its logs. So a full build's log is kept beside the latest for these settings, this Xcode, this
    # project, ContextCore's modules and these source files: each compile command names every file of its module.
    code, xcode = run("xcodebuild", "-version", capture=True)
    if code:
        die("no Xcode: " + xcode, BROKEN)
    # ContextCore's manifest decides which of its modules compiles each file, so a file moved between them changes it.
    manifests = [hashlib.sha256((ROOT / path).read_bytes()).hexdigest()
                 for path in ("native/project.yml", "native/ContextCore/Package.swift")]
    stamp = hashlib.sha256("\n".join([*settings, xcode, *manifests, *state["known"]]).encode()).hexdigest()[:12]
    full = COMMANDS / f"full-{stamp}.xcactivitylog"
    logged("build", "BUILD SUCCEEDED", "xcodebuild", "-project", "native/GrabberNative.xcodeproj", "-scheme",
           "GrabberNative", "-configuration", "Debug", "-derivedDataPath", HOT, "-destination",
           f"platform=iOS Simulator,id={udid}", *settings, *([] if full.exists() else ["clean"]), "build")
    logs = sorted((HOT / "Logs/Build").glob("*.xcactivitylog"), key=lambda p: p.stat().st_mtime)
    if not logs:
        die("the build left no compile commands", BROKEN)
    COMMANDS.mkdir(mode=0o700, exist_ok=True)
    COMMANDS.chmod(0o700)
    if not full.exists():
        for old in COMMANDS.glob("full-*.xcactivitylog"):
            old.unlink()
        shutil.copyfile(logs[-1], private(full))
    latest = private(COMMANDS / "latest.xcactivitylog")
    shutil.copyfile(logs[-1], latest)
    app = HOT / "Build/Products/Debug-iphonesimulator/GrabberNative.app"
    simctl("terminate", udid, BUNDLE)
    put_aside(udid)
    if stopping:
        raise Stopped
    state["installed"] = True
    save(state)
    code, out = simctl("install", udid, app)
    if code:
        die("the install failed: " + out, BROKEN)
    for path in (LOG, pathlib.Path(f"{LOG}.err")):
        private(path).write_text("")
    prime = HOT / "prime"
    prime.mkdir(exist_ok=True)
    env = dict(os.environ, SIMCTL_CHILD_GRABBER_SILENT="1", SIMCTL_CHILD_DYLD_INSERT_LIBRARIES=str(shim),
               SIMCTL_CHILD_INJECTION_DIRECTORIES=",".join([*(str(ROOT / d) for d in SOURCES), str(prime)]))
    code, out = simctl("launch", f"--stdout={LOG}", f"--stderr={LOG}.err", udid, BUNDLE,
                       "-HotReloadingBuildLogsDir", latest, env=env)
    pid = re.search(re.escape(BUNDLE) + r": (\d+)", out)
    if code or not pid:
        die("the launch failed: " + out, BROKEN)
    state["app"] = int(pid.group(1))
    save(state)
    limit = time.time() + 30
    while '"ready"' not in LOG.read_text(errors="replace"):
        if time.time() > limit or not alive(state["app"]):
            die(f"the app didn't come up with the hot library; {LOG}", BROKEN)
        pause(0.1)
    # The watcher spends the first file event it sees on finding its place, so give it one that isn't an edit.
    pause(2)
    (prime / "prime.txt").write_text(str(time.time()))
    pause(1.5)
    state["ready"] = True
    save(state)
    print(f"hot: ready on {name}. Edit a view, then `just hot-wait`; `just hot-stop` when done.", flush=True)
    while alive(state["app"]):
        pause(0.2)
    die(f"the app ended; {LOG}", BROKEN)


def pause(seconds):
    end = time.time() + seconds
    while time.time() < end:
        if stopping:
            raise Stopped
        time.sleep(0.05)


def start(_):
    if not os.environ.get("BUILD_LANE"):
        die("run it through `just hot`: a simulator is driven only from a build lane")
    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, ask_to_stop)
    end = time.time() + 2
    while not (owner := lock(fcntl.LOCK_EX)):
        if time.time() > end:
            die("a session is already up in this checkout; `just hot-stop` first")
        time.sleep(0.1)
    with owner:
        state = {"pid": os.getpid(), "ready": False}
        save(state)
        code = OK
        try:
            up(state)
        except Stopped:
            print("hot: stopping", flush=True)
        except SystemExit as ended:
            code = ended.code
        finally:
            state["ready"] = False
            save(state)
            left = shut_down(state)
            if left:
                save(dict(state, left="; ".join(left)))
            else:
                STATE.unlink(missing_ok=True)
        if left:
            die("; ".join(left), BROKEN)
        sys.exit(code)


def binary_problems(path):
    done = subprocess.run(["xcrun", "dyld_info", "-linked_dylibs", "-imports", "-exports", "-objc", str(path)],
                          capture_output=True, text=True, errors="replace")
    if done.returncode:
        return [f"{path}: can't be read: {done.stderr.strip()}"]
    out = []
    if LIBRARY.search(done.stdout):
        out.append(f"{path}: carries the hot library")
    # A linker binds a binary's own functions directly. Only one told to make them replaceable sends them through the
    # loader; a weak definition goes another way, and a re-exported symbol (XCTest's) isn't the binary's own.
    own = set(re.findall(r"^\s+0x[0-9A-F]+\s+(\S+)$", done.stdout, re.M))
    replaceable = own & set(re.findall(r"^\s+0x[0-9A-F]+\s+(\S+)\s+\(from <this-image>\)$", done.stdout, re.M))
    if replaceable:
        out.append(f"{path}: linked for hot reload ({sorted(replaceable)[0]} is bound through the loader)")
    return out


def problems(path):
    """Why this app, archive, .ipa or binary isn't known to be free of hot reload; empty when it is."""
    path = pathlib.Path(path)
    try:
        if path.suffix == ".ipa":
            with tempfile.TemporaryDirectory() as folder, zipfile.ZipFile(path) as package:
                package.extractall(folder)
                return apps_problems(path, pathlib.Path(folder) / "Payload")
        if path.suffix == ".xcarchive":
            return apps_problems(path, path / "Products/Applications")
        files = [path] if path.is_file() else [p for p in walk(path) if not p.is_symlink()]
        found = []
        for file in files:
            with file.open("rb") as handle:
                if handle.read(4) in MACHO:
                    found.append(file)
        if not found:
            return [f"{path}: no binary to check"]
        return [line for file in found for line in binary_problems(file)]
    except (OSError, zipfile.BadZipFile) as error:
        return [f"{path}: can't be read: {error}"]


def walk(path):
    def stop_at(error):
        raise error
    for folder, _, names in os.walk(path, onerror=stop_at):
        yield from (pathlib.Path(folder) / name for name in names)


def apps_problems(path, folder):
    apps = sorted(folder.glob("*.app"))
    if not apps:
        return [f"{path}: no app in it to check"]
    return [line for app in apps for line in problems(app)]


def check(args):
    bad = [line for path in args.paths for line in problems(path)]
    for line in bad:
        print("FAIL hot check: " + line, file=sys.stderr)
    sys.exit(BROKEN if bad else OK)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(required=True)
    for name, go in (("start", start), ("wait", wait), ("stop", stop)):
        sub.add_parser(name).set_defaults(go=go)
    checker = sub.add_parser("check")
    checker.add_argument("paths", nargs="+")
    checker.set_defaults(go=check)
    args = parser.parse_args()
    args.go(args)


if __name__ == "__main__":
    main()
