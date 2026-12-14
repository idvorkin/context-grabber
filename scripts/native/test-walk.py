#!/usr/bin/env python3
"""Story 1628 (bead context-grabber-cd3c.4): the store walk's checks.json, with every rung stood in for.

- The simulator rung runs on the phone's simulator unless SIM says otherwise (its iPad classes take WHITEBOARD_SIM).
- `stages` is the walk-the-store skill's list of records; a simulator rung stopped at its time limit is one `killed`
  record whose `covers` names what it never reached, and those refs get no row of their own.
- A class the rung never ran reads with its own reason: the mic skip only when the wrapper said it skipped it.
- The skill's judge (when it is on this Mac) reads that checks.json without crashing and exits 2 on the killed stage.
"""

import importlib.util
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
JUDGE = Path(os.environ.get("WALK_PY", Path.home() / "gits/chop-conventions/skills/walk-the-store/walk.py"))
failures = 0


def ok(cond: bool, what: str) -> None:
    global failures
    print(("ok  " if cond else "BAD ") + what)
    failures += 0 if cond else 1


def load():
    spec = importlib.util.spec_from_file_location("walk", ROOT / "scripts/native/walk.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


MIC = "ChatNewThreadUITests.testTheVoiceButtonOpensANewChatWithItsMicTapped"
XREFS = ["xctest:CardUITests", "xctest:WhiteboardPasteUITests", f"xctest:{MIC}"]
JREFS = ["just:test-ladder", "just:native-test-contracts", "just:native-build-sim"]


def walk_once(tmp: Path, sim_rc: int, sim_log: str, env: dict) -> tuple[dict, dict]:
    """One walk with --skip-host, the ladder stood in for: (checks.json, the env the ladder was given)."""
    walk = load()
    logs = tmp / "build-logs"
    logs.mkdir()
    walk.LOGS = logs
    walk.WALKS = tmp / "walks"
    walk.WALK_PY = tmp / "judge.py"
    walk.WALK_PY.write_text("import sys; sys.exit(0)\n")
    walk.refs = lambda kind: {"xctest": XREFS, "just": JREFS}.get(kind, [])
    walk.wait_for_other_full_runs = lambda: None
    given: dict = {}

    def sh(argv, log, timeout, cwd=None, env=None):
        given.update(env or {})
        log.write_text(sim_log)
        (logs / "ladder-ui-tests.log").write_text(
            "Test Case '-[GrabberNativeUITests.CardUITests testOne]' passed (1.000 seconds).\n")
        walk.ELAPSED[str(log)] = 14400
        return sim_rc

    walk.sh = sh
    out = tmp / "out"
    old_argv, old_env = sys.argv, dict(os.environ)
    os.environ.pop("SIM", None)
    os.environ.update(env)
    sys.argv = ["walk.py", str(out), "--skip-host"]
    try:
        walk.main()
    finally:
        sys.argv = old_argv
        os.environ.clear()
        os.environ.update(old_env)
    return json.loads((out / "checks.json").read_text()), given


# A rung killed at its time limit after the phone's steps, before the iPad's.
killed_log = "  rung 2 compile: 300 s\n  rung 2 iPhone simulator: 20 s\n  rung 2 other classes: 2400 s\n" \
             "line 372: Terminated: 15 xcrun simctl shutdown \"$ipad\"\n" \
             "time-limit: 'env BUILD_LANES=4 ...' ran past 240 min; stopped it, so the lane is free again.\n"
with tempfile.TemporaryDirectory() as d:
    run, given = walk_once(Path(d), 124, killed_log, {})
    ok(given.get("SIM") == "iPhone 17", f"SIM unset: the ladder's phone steps run on the iPhone ({given.get('SIM')})")
    stages = run["stages"]
    ok(isinstance(stages, list) and all(isinstance(s, dict) for s in stages), f"stages is a list of records: {stages}")
    sim = next((s for s in stages if s.get("stage") == "sim"), {})
    ok(sim.get("killed") is True and sim.get("exit") == 124, f"the killed rung is a killed record: {sim}")
    ok(sim.get("cap_s") == 240 * 60 and sim.get("elapsed_s") == 14400 and sim.get("at"), "its cap, its time and when")
    ok(any("simctl shutdown" in line for line in sim.get("running", [])), f"what it was running: {sim.get('running')}")
    covers = set(sim.get("covers", []))
    ok({"xctest:WhiteboardPasteUITests", f"xctest:{MIC}", "just:test-ladder", "just:native-test-contracts"} <= covers,
       f"covers what it never reached: {sorted(covers)}")
    ok(not covers & set(run["checks"]), "a ref the rung never reached has no row of its own")
    ok("xctest:CardUITests" not in covers and run["checks"].get("xctest:CardUITests", {}).get("outcome") == "pass",
       "a class it ran keeps its outcome")
    ok("just:native-build-sim" not in covers and run["checks"]["just:native-build-sim"]["outcome"] == "pass",
       "a step it finished keeps its outcome")
    ok(not any("locked Mac" in r.get("detail", "") for r in run["checks"].values()), "no mic reason anywhere")
    checks = Path(d) / "out/checks.json"
    if JUDGE.exists():
        r = subprocess.run([sys.executable, str(JUDGE), "judge", "--stories", str(ROOT / "docs/stories"), "--checks",
                            str(checks), "--out", str(Path(d) / "judged")], capture_output=True, text=True)
        ok(r.returncode == 2 and "Traceback" not in r.stderr,
           f"the skill's judge reads it, exit 2 on the killed stage (exit {r.returncode}): {r.stderr[-300:]}")
        verdicts = {s["id"]: s for s in json.loads((Path(d) / "judged/walk.json").read_text())["stories"]}
        cited = [s for s in verdicts.values() if any(c["ref"] == "just:test-ladder" for c in s["checks"])]
        ok(cited and all(c["outcome"] == "killed" for s in cited for c in s["checks"] if c["ref"] == "just:test-ladder"),
           "a story citing the killed rung reads its check killed, not red")
    else:
        print(f"skip the skill's judge: none at {JUDGE}")

# A rung that finished, red on one class, with the wrapper's mic skip on a locked Mac.
done_log = "  rung 2 compile: 300 s\n  rung 2 contract tests: 60 s\n  rung 2 other classes: 2400 s\n" \
           "  rung 2 other classes: failed (exit 1)\n" \
           "the Mac's screen is locked, so the simulator test run ui-tests skips the 1 test(s) that open the mic (a " \
           "locked Mac starves the simulator's audio and the app can crash), to rerun unlocked: " \
           f"GrabberNativeUITests/{MIC.replace('.', '/')}\n"
with tempfile.TemporaryDirectory() as d:
    run, given = walk_once(Path(d), 1, done_log, {"SIM": "iPhone 17 Pro"})
    ok(given.get("SIM") == "iPhone 17 Pro", "SIM given: the walk passes it on")
    sim = next((s for s in run["stages"] if s.get("stage") == "sim"), {})
    ok(sim == {"stage": "sim", "exit": 1}, f"a finished rung is not killed: {sim}")
    mic = run["checks"].get(f"xctest:{MIC}", {})
    ok(mic.get("outcome") == "skip" and "opens the mic" in mic.get("detail", ""), f"the mic test's own reason: {mic}")
    paste = run["checks"].get("xctest:WhiteboardPasteUITests", {})
    ok(paste.get("outcome") == "skip" and "mic" not in paste.get("detail", "") and "ran none" in paste.get("detail", ""),
       f"a class it never ran, not a mic test: its own reason: {paste}")
    ok(run["checks"]["just:test-ladder"]["outcome"] == "fail", "the finished red rung reads red")

print(f"{'FAIL' if failures else 'PASS'}: test-walk.py, {failures} failure(s)")
sys.exit(1 if failures else 0)
