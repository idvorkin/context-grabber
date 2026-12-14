#!/usr/bin/env python3
"""Story 1967 (bead context-grabber-iugn): which SwiftUI previews show a change, for the ladder's previews rung.

    previews.py plan [--base REF] [--root DIR] PATH ...

For each changed path under native/App that is a SwiftUI view file, or a preview file, it prints tab-separated lines:
    render    <preview file>  <index>  <name>     a #Preview to render (index counts the file's #Previews from 0, as
                                                  Xcode's previewDefinitionIndexInFile does)
    covered   <path>                              the previews show this change, so it needs no simulator
    uncovered <path>  <why>                       the simulator still runs it: no #Preview, or a changed line a preview
                                                  can't show (navigation, a gesture or control, a system service,
                                                  something over time, or what a UI test reads)
Any other path prints nothing; the ladder maps it as before.

Where a view's previews live (one rule, the ladder's and the check's): in its own file, or in its sibling
`<Name>+Preview.swift`. A preview file (`+Preview.swift`, or anything in native/App/Previews/) is Debug-only code the
app never runs on its own: its previews render and it is covered. A file in native/App/Previews/ with no #Preview of its
own (the fixtures) renders every preview in that folder.

The changed lines are `git diff -U0 <base> -- <path>` when --base is given and the file is tracked there; otherwise the
whole file (a new file, or the ladder's --changed), which is the cautious reading.
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

APP = "native/App/"
PREVIEWS_DIR = "native/App/Previews/"
VIEW = re.compile(r"^\s*(?:@MainActor\s+)?(?:(?:private|fileprivate|public|internal)\s+)?"
                  r"(?:struct\s+\w+(?:<[^>{]*>)?|extension\s+[\w.]+)\s*:\s*[^{]*\bView\b")
PREVIEW = re.compile(r"^\s*#Preview\b(?:\(\s*\"((?:[^\"\\]|\\.)*)\")?")

# What a still picture can't show, by kind. A changed line (comments left out) that matches one sends the file to the
# simulator, as before.
MARKERS: list[tuple[str, re.Pattern[str]]] = [
    ("navigation", re.compile(r"Navigation(Link|Stack|SplitView)|navigationDestination|\.sheet\(|fullScreenCover|"
                              r"\.popover\(|\.alert\(|confirmationDialog|openURL|onOpenURL|\bdismiss\b|TabView")),
    ("a gesture or control", re.compile(r"Gesture\b|onTapGesture|onLongPress|\.gesture\(|contextMenu|swipeActions|"
                                        r"onDrop|draggable|onKeyPress|keyboardShortcut|\.focused|onSubmit|"
                                        r"\bButton\s*[({]|\bToggle\s*[({]|\baction:|\.refreshable|onMove|onDelete")),
    ("a system service", re.compile(r"HealthKit|\bHK[A-Z]|CLLocation|AVAudio|AVFoundation|UIApplication|ActivityKit|"
                                    r"WidgetCenter|UNUserNotification|CloudKit|\bCK[A-Z]|PaperKit|PencilKit|"
                                    r"UIPasteboard|\bSpeech\b|\bAppModel\b|LaunchHooks|ProcessInfo")),
    ("something over time", re.compile(r"\.task\b|onAppear|onDisappear|onChange|onReceive|scenePhase|\bTimer\b|"
                                       r"withAnimation|\.animation\(|\.transition\(|matchedGeometryEffect")),
    ("what a UI test reads", re.compile(r"accessibility(Identifier|Label|Value|Action|Hidden|Element)")),
]


def code(line: str) -> str:
    """The line without a // comment (a // inside a string is rare enough in these files to read as a comment)."""
    s = line.strip()
    if s.startswith("//") or s.startswith("///") or s.startswith("*") or s.startswith("/*"):
        return ""
    return re.sub(r"\s//.*$", "", line)


def previews_in(text: str) -> list[str]:
    """The names of a file's #Previews, in order ("" for an unnamed one)."""
    names = []
    for line in text.splitlines():
        if not code(line).strip():
            continue
        m = PREVIEW.match(line)
        if m:
            names.append(m.group(1) or "")
    return names


def is_view(text: str) -> bool:
    return any(VIEW.match(code(line)) for line in text.splitlines())


def is_preview_file(path: str) -> bool:
    return path.startswith(PREVIEWS_DIR) or path.endswith("+Preview.swift")


def sibling(path: str) -> str:
    return path[: -len(".swift")] + "+Preview.swift"


def indent(line: str) -> int:
    return len(line) - len(line.lstrip())


def enclosing(lines: list[str], n: int) -> list[str]:
    """The lines that open the blocks around line n (from 0): each earlier code line less indented than the last."""
    out, level = [], indent(lines[n]) if n < len(lines) else 0
    for i in range(min(n, len(lines)) - 1, -1, -1):
        line = lines[i]
        if not code(line).strip():
            continue
        if indent(line) < level:
            out.append(line)
            level = indent(line)
            if level == 0:
                break
    return out


def changed(root: Path, path: str, base: str | None) -> tuple[list[str], str | None]:
    """The changed lines with the lines that open their blocks (a statement inside a Button's action is a Button
    change), and a reason when a change sits outside every view's body (a helper, a model in the view's file)."""
    whole = (root / path).read_text(errors="replace").splitlines()
    if base is None:
        return whole, None
    tracked = subprocess.run(["git", "cat-file", "-e", f"{base}:{path}"], cwd=root, capture_output=True)
    if tracked.returncode != 0:
        return whole, None
    diff = subprocess.run(["git", "diff", "-U0", base, "--", path], cwd=root, capture_output=True, text=True)
    if diff.returncode != 0:
        return whole, None
    lines: list[str] = []
    outside = None
    for l in diff.stdout.splitlines():
        m = re.match(r"@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@", l)
        if m:
            start, count = int(m.group(1)), int(m.group(2) or "1")
            spots = range(start - 1, start - 1 + count) if count else [start]  # a pure removal: the line after it
            for n in spots:
                if n >= len(whole):
                    continue
                around = enclosing(whole, n)
                lines.extend(around)
                own = whole[n] if count else ""
                if code(own).strip() or not count:
                    if not any("some View" in a for a in [own, *around]) and outside is None:
                        outside = f"a change outside any view's body: {(own or (around[0] if around else '')).strip()[:80]}"
        elif l[:1] in "+-" and not l.startswith("+++") and not l.startswith("---"):
            lines.append(l[1:])
    return lines, outside


def why_not(lines: list[str]) -> str | None:
    for line in lines:
        c = code(line)
        if not c.strip():
            continue
        for kind, pattern in MARKERS:
            if pattern.search(c):
                return f"a changed line shows {kind}: {c.strip()[:80]}"
    return None


def plan(root: Path, paths: list[str], base: str | None) -> list[str]:
    out: list[str] = []
    rendered: set[tuple[str, int]] = set()

    def render(f: str) -> int:
        p = root / f
        if not p.is_file():
            return 0
        names = previews_in(p.read_text(errors="replace"))
        for i, name in enumerate(names):
            if (f, i) not in rendered:
                rendered.add((f, i))
                out.append(f"render\t{f}\t{i}\t{name}")
        return len(names)

    for path in paths:
        if not path.startswith(APP) or not path.endswith(".swift") or not (root / path).is_file():
            continue
        text = (root / path).read_text(errors="replace")
        if is_preview_file(path):
            if render(path) == 0 and path.startswith(PREVIEWS_DIR):
                for other in sorted((root / PREVIEWS_DIR).glob("*.swift")):
                    render(str(other.relative_to(root)))
            out.append(f"covered\t{path}")
            continue
        if not is_view(text):
            continue
        count = render(path) + render(sibling(path))
        if count == 0:
            out.append(f"uncovered\t{path}\tno #Preview in it or in {Path(sibling(path)).name}")
            continue
        lines, outside = changed(root, path, base)
        why = why_not(lines) or outside
        out.append(f"uncovered\t{path}\t{why}" if why else f"covered\t{path}")
    return out


def main(argv: list[str]) -> int:
    if not argv or argv[0] != "plan":
        print(__doc__.strip().splitlines()[2].strip(), file=sys.stderr)
        return 2
    args = argv[1:]
    base = root = None
    paths: list[str] = []
    while args:
        a = args.pop(0)
        if a == "--base":
            base = args.pop(0) if args else None
        elif a == "--root":
            root = args.pop(0) if args else None
        else:
            paths.append(a)
    top = Path(root) if root else Path(__file__).resolve().parents[2]
    print("\n".join(plan(top, paths, base)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
