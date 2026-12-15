#!/usr/bin/env python3
"""Story 1951 (bead context-grabber-cbwk): `just test` runs only the host checks a change needs.

    test-select.py [--full]                 choose from this branch's change against main, say why, and run it
    test-select.py --plan [--full] [--files F ...]   print the choice and run nothing (the map's own check uses this)

The change is every file that differs from `git merge-base HEAD origin/main`: commits, staged and unstaged edits and
untracked files, old and new names of a rename. Each file is matched against MAP below, first rule wins. A file no rule
covers, anything under scripts/, the justfile, the gate's config, the project spec or the lint configs, an empty change
(main itself), a merge base that can't be found, or `--full` (or TEST_SELECT=full) means the full run: `just
native-test`, as before. Otherwise it runs the lint recipes if a rule asks for them, then the chosen lines of the
justfile's native-test-host list through scripts/native/host-checks.sh. It never skips without saying so: it prints
each file's rule, then each check it will run and each it leaves out.
"""
from __future__ import annotations

import os
import re
import signal
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

LINT = "lint"  # just native-lint-format native-lint: not a host-check line
STORY = ["test-story-ids.sh", "test-story-commits.sh", "test-story-tests.sh"]
CODE = [LINT, "swift test", "test-ios-cross-build.sh", *STORY]
APP = [*CODE, "test-tile-art.sh", "test-ladder-map.sh", "test-mic-tests.sh", "test-sim-needs.sh",
       "test-render-preview.sh", "test-previews.py", "previews.py", "test-preview-gallery.sh", "test-testing-lists.sh"]

# (rule, how a path matches, the checks it needs). A "full" rule means the full run. First match wins.
FULL = "full"
MAP: list[tuple[str, str, object]] = [
    ("scripts", "scripts/", FULL),
    ("the justfile", "=justfile", FULL),
    ("the gate's config", "=.no-mistakes.yaml", FULL),
    ("the project spec", "=native/project.yml", FULL),
    ("the app's Info.plist", "=native/Info.plist", FULL),
    ("swift-format's config", "=native/.swift-format", FULL),
    ("SwiftLint's config", "=native/.swiftlint.yml", FULL),
    ("stories", "docs/stories/", STORY),
    ("the testing guide", "=docs/TESTING.md", [*STORY, "test-testing-lists.sh"]),
    ("documents", "docs/", STORY),
    ("Markdown", "*.md", STORY),
    ("ContextCore", "native/ContextCore/", [*CODE, "test-linux-imports.sh", "wasm-essentials-check.sh",
                                             "test-wasm-imports.sh", "test-board-tests-listed.sh",
                                             "board-store-goldens.py", "test-board-sessions.py",
                                             "test-fake-cockpit-session.py", "test-host-test-summary.sh"]),
    ("UI tests", "native/UITests/", APP),
    ("app code", "native/App/", APP),
    ("app code", "native/Shared/", APP),
    ("app code", "native/Widgets/", APP),
    ("app code", "native/Share/", APP),
    ("app code", "native/Mac/", APP),
    ("app code", "native/Watch", APP),
    ("app code", "native/BoardLab/", APP),
    ("the breathing clips", "assets/audio/breathe/", ["test-breath-clips.py"]),
]


def rule_for(path: str):
    for name, how, checks in MAP:
        if how.startswith("="):
            hit = path == how[1:]
        elif how.startswith("*"):
            hit = path.endswith(how[1:])
        else:
            hit = path.startswith(how)
        if hit:
            return name, checks
    return None, FULL


def git(*args: str) -> str | None:
    r = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def changed_files() -> tuple[list[str] | None, str]:
    base = git("merge-base", "HEAD", "origin/main")
    if base is None:
        return None, "no merge base with origin/main"
    base = base.strip()
    diff = git("diff", "--name-only", "--no-renames", base)
    untracked = git("ls-files", "--others", "--exclude-standard")
    if diff is None or untracked is None:
        return None, "git could not list the change"
    files = sorted({f for f in (diff + untracked).splitlines() if f})
    return files, f"against {base[:9]} (merge base with origin/main)"


def check_lines() -> list[str]:
    """The justfile's native-test-host list: the lines between <<'CHECKS' and CHECKS, comments left out."""
    lines, inside = [], False
    for line in (ROOT / "justfile").read_text().splitlines():
        s = line.strip()
        if not inside:
            inside = s.startswith("scripts/native/host-checks.sh <<'CHECKS'")
        elif s == "CHECKS":
            break
        elif s and not s.startswith("#"):
            lines.append(s)
    return lines


def line_name(line: str) -> str:
    if "swift test" in line:
        return "swift test"
    m = re.match(r"scripts/native/(\S+)", line)
    return m.group(1) if m else line


def plan(full_asked: bool, files: list[str] | None, where: str) -> tuple[bool, set[str], list[str]]:
    """(full, the checks chosen, what to say)."""
    say = []
    if full_asked:
        return True, set(), ["test-select: the full run: asked for (--full or TEST_SELECT=full)"]
    if files is None:
        return True, set(), [f"test-select: the full run: {where}"]
    if not files:
        return True, set(), [f"test-select: the full run: no change {where} (main itself)"]
    say.append(f"test-select: {len(files)} changed file(s) {where}")
    chosen: set[str] = set()
    full_because = []
    for f in files:
        name, checks = rule_for(f)
        if checks == FULL:
            why = name or "no rule covers it"
            full_because.append(f"{f} ({why})")
            say.append(f"  {f}: {why}: the full run")
        else:
            chosen.update(checks)
            say.append(f"  {f}: {name}")
    if full_because:
        say.append("test-select: the full run, because of " + ", ".join(full_because))
        return True, set(), say
    return False, chosen, say


def quiet(cmd: list[str]) -> str:
    """A helper's one line of output, or "" when it fails or says nothing."""
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
    except (OSError, subprocess.SubprocessError):
        return ""
    return r.stdout.strip() if r.returncode == 0 else ""


def traced(argv: list[str]) -> None:
    """Story 1966 (bead context-grabber-n0rd): one "just test" span over the lint and the host checks, so swift-format's
    and SwiftLint's spans don't land on the bead's top span. A parent already named (or a span already tried for this
    run: HOST_CHECKS_SPAN) keeps everything under it. In the gate's checkout, the report's "just test" span is that
    parent. Elsewhere, with a bead found, the run re-execs under a "just test" span of its own; host-checks.sh then
    sees its parent and opens no second one."""
    if os.environ.get("SPAN_PARENT") or os.environ.get("HOST_CHECKS_SPAN"):
        return
    span = str(Path(__file__).resolve().parent / "span.py")
    if not os.access(span, os.X_OK):
        return
    parent = quiet([span, "parent", "command"])
    if parent:
        os.environ["SPAN_PARENT"] = parent
        return
    bead = os.environ.get("BEAD") or quiet([span, "bead"])
    if bead:
        os.environ.update(HOST_CHECKS_SPAN="1", BEAD=bead)
        sys.stdout.flush()
        os.execv(span, [span, bead, "just test", "step=test", "kind=check", "--",
                        sys.executable, str(Path(__file__).resolve()), *argv])


def main(argv: list[str]) -> int:
    args = list(argv)
    only_plan = "--plan" in args
    if not only_plan:
        traced(args)
    full_asked = "--full" in args or os.environ.get("TEST_SELECT") == "full"
    unknown = [a for a in args if a.startswith("--") and a not in ("--plan", "--full", "--files")]
    if unknown:
        print(f"test-select: unknown option {unknown[0]} (--full, --plan, --files)", file=sys.stderr)
        return 2
    if "--files" in args:
        files: list[str] | None = args[args.index("--files") + 1:]
        where = "as given"
    else:
        files, where = changed_files()
    full, chosen, say = plan(full_asked, files, where)
    lines = check_lines()
    names = {line_name(l): l for l in lines}
    missing = sorted(c for c in chosen if c != LINT and c not in names)
    if missing:
        say.append("test-select: the full run: the map names checks the justfile doesn't list: " + ", ".join(missing))
        full = True
    if not full:
        run_lines = [l for l in lines if line_name(l) in chosen]
        left = [line_name(l) for l in lines if line_name(l) not in chosen]
        say.append("test-select: lint (swift-format and SwiftLint): " + ("run" if LINT in chosen else "left out"))
        say.append(f"test-select: {len(run_lines)} of {len(lines)} host checks: "
                   + (", ".join(line_name(l) for l in run_lines) or "none"))
        say.append(f"test-select: left out ({len(left)}): " + (", ".join(left) or "none")
                   + "; `just test --full` runs everything")
    print("\n".join(say), file=sys.stderr, flush=True)
    if only_plan:
        print("full" if full else "\n".join(sorted(chosen)))
        return 0
    if full:
        return run(["just", "native-test"])
    if LINT in chosen:
        rc = run(["just", "native-lint-format", "native-lint"])
        if rc != 0:
            return rc
    run_lines = [l for l in lines if line_name(l) in chosen]
    if not run_lines:
        print("test-select: no host check to run", file=sys.stderr)
        return 0
    return run(["scripts/native/host-checks.sh"], stdin="\n".join(run_lines) + "\n")


def run(cmd: list[str], stdin: str | None = None) -> int:
    """Run a step, passing a stop on to it, and return its exit as the shell would."""
    p = subprocess.Popen(cmd, cwd=ROOT, stdin=subprocess.PIPE if stdin is not None else None, text=True)

    def forward(sig, _frame):
        try:
            p.send_signal(sig)
        except ProcessLookupError:
            pass

    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, forward)
    if stdin is not None:
        assert p.stdin is not None
        p.stdin.write(stdin)
        p.stdin.close()
    rc = p.wait()
    return 128 - rc if rc < 0 else rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
