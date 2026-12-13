#!/usr/bin/env python3
"""Story 1951 (bead context-grabber-cbwk): the host checks `just test` picks for a change, from the real map and the
real justfile's list (--plan), and in a throwaway repository what counts as the change and what it runs, with
stand-ins for just and host-checks.sh."""
from __future__ import annotations

import os
import shutil
import stat
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SELECT = ROOT / "scripts/native/test-select.py"
STORY = {"test-story-ids.sh", "test-story-commits.sh", "test-story-tests.sh"}
failed = 0


def ok(name: str, good: bool, detail: str = "") -> None:
    global failed
    print(("ok   " if good else "FAIL ") + name)
    if not good:
        failed = 1
        print("     " + detail.replace("\n", "\n     "))


def plan(*files: str, extra: tuple[str, ...] = (), env: dict | None = None, script: Path = SELECT, cwd: Path = ROOT):
    args = [sys.executable, str(script), "--plan", *extra]
    if files:
        args += ["--files", *files]
    r = subprocess.run(args, cwd=cwd, capture_output=True, text=True, env={**os.environ, **(env or {})})
    return r.returncode, r.stdout.splitlines(), r.stderr


# The map against the real justfile.
rc, out, err = plan("docs/stories/11-building-and-testing.md")
ok("a story edit runs the story checks alone, no lint", rc == 0 and set(out) == STORY, err)
ok("it says which rule each file met and what it left out",
   "docs/stories/11-building-and-testing.md: stories" in err and "left out (" in err and "lint (swift-format and SwiftLint): left out" in err, err)

rc, out, err = plan("docs/TESTING.md")
ok("the testing guide adds the guide's list check", set(out) == STORY | {"test-testing-lists.sh"}, err)

rc, out, err = plan("native/ContextCore/Sources/ContextCore/Mirror/MirrorGrab.swift")
want = {"lint", "swift test", "test-ios-cross-build.sh"} | STORY
ok("ContextCore code runs lint, swift test, the iOS cross-build and the story checks", want <= set(out) and "full" not in out, err)

rc, out, err = plan("native/App/AppModel.swift")
ok("app code runs lint, swift test, the iOS cross-build and the story checks", want <= set(out) and "full" not in out, err)

for path, why in [("scripts/native/test-ladder.sh", "scripts"), ("justfile", "the justfile"),
                  (".no-mistakes.yaml", "the gate's config"), ("treehouse.toml", "no rule covers it"),
                  ("native/project.yml", "the project spec")]:
    rc, out, err = plan(path)
    ok(f"{path} means the full run ({why})", out == ["full"] and f"{path} ({why})" in err, err)

rc, out, err = plan("docs/stories/01-a.md", "scripts/native/x.sh")
ok("one file needing the full run makes the whole run full", out == ["full"], err)

rc, out, err = plan("docs/jtbd.md", extra=("--full",))
ok("--full asks for the full run", out == ["full"] and "asked for" in err, err)
rc, out, err = plan("docs/jtbd.md", env={"TEST_SELECT": "full"})
ok("TEST_SELECT=full asks for the full run", out == ["full"], err)

every = ["docs/stories/a.md", "docs/TESTING.md", "docs/x.md", "README.md", "native/ContextCore/a.swift",
         "native/UITests/a.swift", "native/App/a.swift", "native/Shared/a.swift", "native/Widgets/a.swift",
         "native/Share/a.swift", "native/Mac/a.swift", "native/Watch/a.swift", "native/BoardLab/a.swift",
         "assets/audio/breathe/in.wav"]
rc, out, err = plan(*every)
ok("every check the map names is a line of the justfile's native-test-host list", out != ["full"] and "doesn't list" not in err, err)

rc, out, err = plan("docs/x.md", extra=("--bogus",))
ok("an unknown option fails", rc == 2, err)

# A throwaway repository: what counts as the change, and what a run runs.
tmp = Path(tempfile.mkdtemp(prefix="cg-test-select."))
try:
    repo = tmp / "repo"
    (repo / "scripts/native").mkdir(parents=True)
    shutil.copy(SELECT, repo / "scripts/native/test-select.py")
    shutil.copy(ROOT / "justfile", repo / "justfile")
    (repo / "docs/stories").mkdir(parents=True)
    (repo / "docs/stories/a.md").write_text("a\n")
    (repo / "docs/b.md").write_text("b\n")
    marks = tmp / "marks"
    hc = repo / "scripts/native/host-checks.sh"
    hc.write_text(f"#!/bin/sh\necho host-checks >>{marks}\ncat >>{marks}\nexit ${{FAKE_HOST_RC:-0}}\n")
    hc.chmod(hc.stat().st_mode | stat.S_IEXEC)
    g = lambda *a: subprocess.run(["git", *a], cwd=repo, capture_output=True, text=True, check=True)  # noqa: E731
    g("init", "-q", "-b", "main")
    g("-c", "user.email=t@t", "-c", "user.name=t", "add", "-A")
    g("-c", "user.email=t@t", "-c", "user.name=t", "commit", "-q", "-m", "base")
    script = repo / "scripts/native/test-select.py"

    rc, out, err = plan(script=script, cwd=repo)
    ok("no origin/main means the full run, said why", out == ["full"] and "no merge base" in err, err)
    g("update-ref", "refs/remotes/origin/main", "HEAD")
    rc, out, err = plan(script=script, cwd=repo)
    ok("no change against main (main itself) means the full run", out == ["full"] and "no change" in err, err)

    g("checkout", "-q", "-b", "work")
    (repo / "docs/stories/a.md").write_text("a2\n")
    g("-c", "user.email=t@t", "-c", "user.name=t", "commit", "-qam", "story")
    (repo / "docs/b.md").write_text("b2\n")
    (repo / "docs/c.md").write_text("new\n")
    rc, out, err = plan(script=script, cwd=repo)
    ok("a commit, an unstaged edit and an untracked file are all the change",
       all(f"{p}:" in err for p in ("docs/stories/a.md", "docs/b.md", "docs/c.md")) and set(out) == STORY, err)
    g("mv", "docs/stories/a.md", "docs/stories/renamed.md")
    rc, out, err = plan(script=script, cwd=repo)
    ok("a rename counts both its old and its new name",
       "docs/stories/a.md:" in err and "docs/stories/renamed.md:" in err, err)
    (repo / "native/App").mkdir(parents=True)
    (repo / "native/App/x.swift").write_text("x\n")

    # A run, with stand-ins for just and host-checks.sh that record what they were given.
    bin_ = tmp / "bin"
    bin_.mkdir()
    (bin_ / "just").write_text(f"#!/bin/sh\necho \"just $*\" >>{marks}\nexit ${{FAKE_JUST_RC:-0}}\n")
    for f in (bin_ / "just",):
        f.chmod(f.stat().st_mode | stat.S_IEXEC)
    env = {**os.environ, "PATH": f"{bin_}:{os.environ['PATH']}"}

    def run(extra_env: dict | None = None, *args: str):
        marks.unlink(missing_ok=True)
        r = subprocess.run([sys.executable, str(script), *args], cwd=repo, capture_output=True, text=True,
                           env={**env, **(extra_env or {})})
        return r.returncode, (marks.read_text() if marks.exists() else ""), r.stderr

    rc, got, err = run()
    ok("app code in the change: lint first, then only the chosen checks through host-checks.sh",
       rc == 0 and got.startswith("just native-lint-format native-lint\nhost-checks\n")
       and "test-ios-cross-build.sh" in got and "swift test" in got and "test-xcodebuild-log.sh" not in got, got + err)
    rc, got, err = run({"FAKE_HOST_RC": "1"})
    ok("a failed host check fails the run", rc == 1, got + err)
    rc, got, err = run({"FAKE_JUST_RC": "1"})
    ok("a lint failure fails the run before the host checks", rc == 1 and "host-checks" not in got, got + err)
    rc, got, err = run(None, "--full")
    ok("--full runs just native-test and nothing else", rc == 0 and got == "just native-test\n", got + err)
    (repo / "native/App/x.swift").unlink()
    rc, got, err = run()
    ok("a docs-only change runs no lint", rc == 0 and "native-lint" not in got and "test-story-ids.sh" in got, got + err)
finally:
    shutil.rmtree(tmp, ignore_errors=True)

sys.exit(failed)
