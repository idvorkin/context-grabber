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
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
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
EXERCISE = "ExerciseAnalyzerLinkUITests.testHomeRowOpensExerciseAnalyzer"
PASTE = "WhiteboardPasteUITests.testCommandVPastesAndCommandZTakesItBack"
UNRUN = "WhiteboardPasteUITests.testEachLetterIsAStrokeAndClaudesPauseStarts"
XREFS = [f"xctest:{name}" for name in ("CardUITests", "WhiteboardPasteUITests", PASTE, UNRUN, MIC, "PaperKitContractTests",
                                      "ExerciseAnalyzerLinkUITests", EXERCISE)]
# Story 1985: the shared names beside the retired ones the Status lines still name.
JREFS = ["just:test-ladder", "just:native-test-contracts", "just:native-build-sim", "just:native-test-sim", "just:native-lint",
         "just:test-sim", "just:lint", "just:test-full"]
SREFS = ["script:test-chat-ui.sh", "script:test-whiteboard-ui.sh"]
PLAN = """rung 2 UI tests (chat, fake Cockpit and bridge): ChatNewThreadUITests
rung 2 UI tests (whiteboard, on the iPad, fake Cockpit): WhiteboardPasteUITests
rung 2 contract tests (real PaperKit, on the iPad, no retry): GrabberNativeContractTests PaperKitTouchContractUITests
rung 2 UI tests: CardUITests ExerciseAnalyzerLinkUITests
"""
SKIPS = ("the Mac's screen is locked, so the simulator test run ladder-chat skips the 1 test(s) that open the mic "
         "(a locked Mac starves the simulator's audio and the app can crash), to rerun unlocked: "
         f"GrabberNativeUITests/{MIC.replace('.', '/')}\n"
         "no Exercise Analyzer simulator build at ExerciseAnalyzer.app: run `just build-sim` in ~/gits/exercise-analyzer "
         "(or set EXERCISE_ANALYZER_APP), so ExerciseAnalyzerLinkUITests is left out of this run\n")
PHONE = """  rung 2 compile: 300 s
  rung 2 iPhone simulator: 20 s
  rung 2 chat classes: 40 s
"""
OTHER = "  rung 2 other classes: 2400 s\n"
SWITCH = 'line 372: Terminated: 15 xcrun simctl shutdown "$ipad"'
TIMEOUT = """time-limit: 'env BUILD_LANES=4 ...' ran past 240 min; stopped it, so the lane is free again.
time-limit: check the screen and the device before you retry.
seconds per rung:
  rung 2 Simulator: FAILED, 14405 s
stopped on rung 2 Simulator: it ran past its time limit (exit 124)
"""
DONE = """  rung 2 contract tests: 60 s
  rung 2 other classes: 2400 s
  rung 2 other classes: failed (exit 1)
  rung 2 whiteboard classes: 60 s
"""
JUDGE_STUB = """import json
import sys
from pathlib import Path

args = sys.argv
checks = json.loads(Path(args[args.index("--checks") + 1]).read_text())
out = Path(args[args.index("--out") + 1])
previous = args[args.index("--previous") + 1] if "--previous" in args else None
(out / "walk.json").write_text(json.dumps({"checks": checks, "previous": previous}))
(out / "report.md").write_text("Report for " + str(out))
sys.exit(2 if any(stage.get("killed") for stage in checks["stages"]) else 0)
"""


def case(name: str) -> str:
    cls, test = name.split(".")
    return f"Test Case '-[GrabberNativeUITests.{cls} {test}]' passed (1.000 seconds).\n"


def phone_destination(tmp: Path, env: dict) -> str:
    """Run the ladder through destination lookup with that lookup stopped before any simulator work."""
    scripts = tmp / "probe/scripts/native"
    scripts.mkdir(parents=True)
    ladder = scripts / "test-ladder.sh"
    shutil.copyfile(ROOT / "scripts/native/test-ladder.sh", ladder)
    for name, body in {
        "build-lane.sh": "echo 1\n",
        "caffeinate": "exit 0\n",
        "sim-udid.sh": 'echo "$1" >&2\nexit 3\n',
        "smoke-lock.sh": "mac_locked() { return 1; }\n",
        "test-whiteboard-ui.sh": "",
    }.items():
        script = scripts / name
        script.write_text("#!/bin/bash\n" + body)
        script.chmod(0o755)
    probe = subprocess.run(["bash", str(ladder), "--in-lane", "2", "--all", "--changed", "scripts/native/walk.py"],
                           env={**env, "LADDER_TIMED": "1", "LADDER_PREVIEWS": "0", "PATH": f"{scripts}:{env['PATH']}"},
                           capture_output=True, text=True, timeout=10)
    return probe.stderr.strip() if probe.returncode == 3 else f"exit {probe.returncode}: {probe.stderr.strip()}"


def walk_once(walk, out: Path, sim_rc: int, sim_log: str, *flags, sim_override=None, paste_ran=True):
    """Run the walk entry point with fixture ladder output and return its exit and the ladder's environment."""
    given = {}

    def sh(argv, log, timeout, cwd=None, env=None):
        if argv[0] != "scripts/native/test-ladder.sh":
            log.write_text("WALK: stage killed after 900s\n" if log.name == "lint.log" else "")
            return 124 if log.name == "lint.log" else 0
        given.update({**os.environ, **env})
        log.write_text(sim_log)
        foreign = Path(os.environ["NATIVE_LOG_DIR"])
        (foreign / "ladder-whiteboard.log").write_text(case(UNRUN))
        logs = Path(given["NATIVE_LOG_DIR"])
        (logs / "ladder-ui-tests.log").write_text(case("CardUITests.testTheTrainersScreenAsksThenDeals"))
        if paste_ran:
            (logs / "ladder-whiteboard.log").write_text(case(PASTE))
        walk.ELAPSED[str(log)] = 14400
        return sim_rc

    env = dict(os.environ)
    for key in ("SIM", "LADDER_SIM_MINUTES"):
        env.pop(key, None)
    env.update(NATIVE_LOG_DIR=str(out.parent / "foreign"), LADDER_SMOKE="0")
    Path(env["NATIVE_LOG_DIR"]).mkdir(exist_ok=True)
    if sim_override is not None:
        env["SIM"] = sim_override
    with patch.object(walk, "sh", sh), patch.object(sys, "argv", ["walk.py", str(out), *flags]), patch.dict(os.environ, env, clear=True):
        return walk.main(), given


with tempfile.TemporaryDirectory(dir=ROOT) as d:
    tmp = Path(d)
    walk = load()
    judge = walk.WALK_PY
    walk.WALKS = tmp / "walks"
    walk.WALK_PY = tmp / "judge.py"
    walk.WALK_PY.write_text(JUDGE_STUB)
    walk.refs = lambda kind: {"xctest": XREFS, "just": JREFS, "script": SREFS}.get(kind, [])
    walk.wait_for_other_full_runs = lambda: None
    out = tmp / "out"
    latest = walk.WALKS / "latest"

    verdict, given = walk_once(walk, out, 1, PLAN + PHONE + SKIPS + DONE, "--skip-host", sim_override="iPhone 17 Pro")
    ok(given.get("SIM") == "iPhone 17 Pro", "SIM given: the ladder receives the caller's destination")
    done = json.loads((out / "checks.json").read_text())
    ok(done["stages"] == [{"stage": "sim", "exit": 1}], "the finished red rung records only its exit")
    ok(done["checks"]["just:test-ladder"]["outcome"] == "fail", "the finished red rung reads red")
    unrun = done["checks"]["xctest:PaperKitContractTests"]
    ok(unrun["outcome"] == "skip" and "ran none" in unrun["detail"], "a completed step with no class cases reports a skip")
    baseline = {name: (out / name).read_bytes() for name in ("walk.json", "checks.json", "report.md", "logs/sim.log")}
    ok(verdict == 0 and latest.resolve() == out, "the accepted walk becomes the baseline")

    stopped = PLAN + PHONE + SKIPS + OTHER + SWITCH + "\n" + TIMEOUT
    verdict, given = walk_once(walk, out, 124, stopped, "--skip-host", paste_ran=False)
    phone = phone_destination(tmp, given)
    ok(phone == "iPhone 17", f"SIM unset: the ladder resolves the phone destination to iPhone 17 ({phone})")
    checks, = tmp.glob("out-*/checks.json")
    killed_out = checks.parent
    ok(verdict == 2 and latest.resolve() == out and all((latest / name).read_bytes() == data for name, data in baseline.items()),
       "a timeout reusing OUT preserves the accepted baseline files")
    previous = json.loads((killed_out / "walk.json").read_text())["previous"]
    ok(previous == str(out / "walk.json"), "the judge receives the accepted baseline")
    run = json.loads(checks.read_text())
    stages = run["stages"]
    ok(isinstance(stages, list) and all(isinstance(s, dict) for s in stages), f"stages is a list of records: {stages}")
    sim = next((s for s in stages if s.get("stage") == "sim"), {})
    ok(sim.get("killed") is True and sim.get("exit") == 124, f"the killed rung is a killed record: {sim}")
    ok(sim.get("cap_s") == 240 * 60 and sim.get("elapsed_s") == 14400 and sim.get("at"), "its cap, its time and when")
    ok(sim["running"][-1] == SWITCH, "running ends at the interrupted operation")
    covers = set(sim.get("covers", []))
    ok(covers == {"xctest:WhiteboardPasteUITests", f"xctest:{PASTE}", f"xctest:{UNRUN}", "xctest:PaperKitContractTests",
                  "just:test-ladder", "just:native-test-contracts", "script:test-whiteboard-ui.sh"},
       f"covers unfinished checks and ignores a foreign passing case: {sorted(covers)}")
    ok(not covers & set(run["checks"]), "a ref the rung never reached has no row of its own")
    for ref in ("xctest:CardUITests", "just:native-build-sim", "script:test-chat-ui.sh"):
        ok(run["checks"][ref]["outcome"] == "pass", f"{ref} keeps its observed outcome")
    for ref, reason in [(f"xctest:{MIC}", "locked Mac"), ("xctest:ExerciseAnalyzerLinkUITests", "unavailable"),
                        (f"xctest:{EXERCISE}", "unavailable"), ("just:native-test-sim", "LADDER_SMOKE"),
                        ("just:test-sim", "LADDER_SMOKE")]:
        row = run["checks"][ref]
        ok(row["outcome"] == "skip" and reason in row["detail"], f"{ref} keeps its explicit skip")

    partial = tmp / "partial"
    stopped = PLAN + PHONE + SKIPS + OTHER + "  rung 2 iPad simulator: 20 s\n" + case(PASTE) + TIMEOUT
    verdict, _ = walk_once(walk, partial, 124, stopped, "--skip-host")
    partial_checks = partial / "checks.json"
    run = json.loads(partial_checks.read_text())
    covers = set(run["stages"][0]["covers"])
    ok(verdict == 2 and run["checks"][f"xctest:{PASTE}"]["outcome"] == "pass", "the partial class keeps its passing case")
    ok({"xctest:WhiteboardPasteUITests", f"xctest:{UNRUN}"} <= covers and not covers & run["checks"].keys(),
       "the partial class and its unfinished case are covered without explicit rows")
    if judge.exists():
        r = subprocess.run([sys.executable, str(judge), "judge", "--stories", str(ROOT / "docs/stories"), "--checks",
                            str(partial_checks), "--out", str(tmp / "judged")], capture_output=True, text=True)
        ok(r.returncode == 2 and "Traceback" not in r.stderr,
           f"the skill's judge reads it, exit 2 on the killed stage (exit {r.returncode}): {r.stderr[-300:]}")
        verdicts = {s["id"]: s for s in json.loads((tmp / "judged/walk.json").read_text())["stories"]}
        cited = [s for s in verdicts.values() if any(c["ref"] == "just:test-ladder" for c in s["checks"])]
        ok(cited and all(c["outcome"] == "killed" for s in cited for c in s["checks"] if c["ref"] == "just:test-ladder"),
           "a story citing the killed rung reads its check killed, not red")
        paste = [c["outcome"] for s in verdicts.values() for c in s["checks"] if c["ref"] == "xctest:WhiteboardPasteUITests"]
        ok(paste and all(outcome == "killed" for outcome in paste), "the judge marks the partially run class killed")
    else:
        print(f"skip the skill's judge: none at {judge}")

    verdict, _ = walk_once(walk, killed_out, 0, "", "--skip-sim")
    skipped = json.loads(checks.read_text())
    ok("locked Mac" not in skipped["checks"][f"xctest:{MIC}"]["detail"], "a skipped simulator ignores an earlier walk's mic log")
    lint = next(stage for stage in skipped["stages"] if stage["stage"] == "lint")
    ok(verdict == 0 and lint == {"stage": "lint", "exit": 124} and all(skipped["checks"][r]["outcome"] == "fail" for r in ("just:native-lint", "just:lint", "just:test-full")),
       "a lint timeout is an ordinary failing exit, so the report can become the baseline")

print(f"{'FAIL' if failures else 'PASS'}: test-walk.py, {failures} failure(s)")
sys.exit(1 if failures else 0)
