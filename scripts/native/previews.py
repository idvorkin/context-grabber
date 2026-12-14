#!/usr/bin/env python3
"""Story 1967 (bead context-grabber-iugn): which SwiftUI previews show a change, for the ladder's previews rung.
Story 1969 (bead context-grabber-ladz): `check`, in `just test`, holds a changed view to having them.

    previews.py plan [--base REF] [--root DIR] PATH ...
    previews.py check [--root DIR] [PATH ...]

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

`check` takes the paths given, or else the branch's change (every file that differs from `git merge-base HEAD
origin/main`: commits, edits and untracked files), and fails, naming each file and what to do, when a changed view
file under native/App:
  - has no #Preview in its own file or its +Preview sibling, and isn't on the reviewed list, scripts/native/
    preview-exempt.txt (`<path>  # why`, the why required; a listed file that is gone fails too)
  - shows an error (a BugProblemView) but has no preview whose name says it shows one (error, problem, broken, fail,
    offline, outage, no Cockpit)
and when any preview the change touches (a changed file's own, its sibling's, a changed preview file's):
  - isn't inside `#if DEBUG` (previews and their fixtures are Debug-only)
  - reaches past the machine: a web address whose host doesn't end in .invalid, or the app's whole model (AppModel(),
    which starts Health, location and the Cockpit); previews run on fixtures.
A file with no #Preview where none is needed (not a view) passes; so does a list entry for a file that has one.

The changed lines compare the source at --base with the working file, ignoring comments. Without a readable base
(a new file, or the ladder's --changed), the whole file needs simulator coverage.
"""
from __future__ import annotations

import re
import subprocess
import sys
from dataclasses import dataclass
from difflib import SequenceMatcher
from pathlib import Path

APP = "native/App/"
PREVIEWS_DIR = "native/App/Previews/"
VIEW = re.compile(r"\b(?:struct|extension)\s+([\w.]+)(?:<[^>{]*>)?\s*:\s*[^{}]*?\bView\b")
EXTENSION = re.compile(r"\bextension\s+([\w.]+)")
BODY = re.compile(r"\b(?:var|func)\s+\w+.*?(?::|->)\s*some\s+View\b(?:\s+where\s+[^{}=]+)?\s*$", re.S)
PREVIEW = re.compile(r'^[^\S\n]*(#Preview)\b', re.M)
PREVIEW_NAME = re.compile(r'#Preview\s*\(\s*"((?:[^"\\]|\\.)*)"')
INITIALIZER_CALL = re.compile(r"\b(\w+)\s*\(")
SWIFT_TOKEN = re.compile(r'//[^\n]*|/\*|(?P<hashes>\#*)(?P<quote>"""|")')
BLOCK_COMMENT = re.compile(r"/\*|\*/")
DELIMITER = re.compile(r"[()\[\]{}]")
TRAILING_BLOCK = re.compile(r"\)\s*$|\}\s*(?:\w+\s*:|else)\s*$")
CLOSING = {")": "(", "]": "[", "}": "{"}
DEFERRED = re.compile(r"NavigationLink|navigationDestination|\.sheet\b|fullScreenCover|\.popover\b|\bMenu\b|contextMenu|"
                      r"\bdestination\s*:|confirmationDialog|\.alert\b|\binspector\b")

# What a still picture can't show, by kind. A changed line (comments left out) that matches one sends the file to the
# simulator, as before.
MARKERS: list[tuple[str, re.Pattern[str]]] = [
    ("navigation", re.compile(r"Navigation(Link|Stack|SplitView)|navigationDestination|\.sheet\(|fullScreenCover|"
                              r"\.popover\(|\.alert\(|confirmationDialog|openURL|onOpenURL|\bdismiss\b|TabView")),
    ("a gesture or control", re.compile(r"Gesture\b|onTapGesture|onLongPress|\.gesture\(|contextMenu|swipeActions|"
                                        r"onDrop|draggable|onKeyPress|keyboardShortcut|\.focused|\bonSubmit\b|"
                                        r"\b(?:Button|Toggle|Picker|TextField|SecureField|Slider|Stepper|DatePicker|"
                                        r"Menu|Link)\s*[({]|\.(?:searchable|disabled|allowsHitTesting|contentShape|buttonStyle|onDrag|dropDestination)\b|"
                                        r"\baction:|\.refreshable|onMove|onDelete")),
    ("a system service", re.compile(r"HealthKit|\bHK[A-Z]|CLLocation|AVAudio|AVFoundation|UIApplication|ActivityKit|"
                                    r"WidgetCenter|UNUserNotification|CloudKit|\bCK[A-Z]|PaperKit|PencilKit|"
                                    r"UIPasteboard|\bSpeech\b|\bAppModel\b|LaunchHooks|ProcessInfo")),
    ("something over time", re.compile(r"\.task\b|onAppear|onDisappear|onChange|onReceive|scenePhase|\bTimer\b|"
                                       r"withAnimation|\.animation\(|\.transition\(|matchedGeometryEffect")),
    ("what a UI test reads", re.compile(r"accessibility(Identifier|Label|Value|Action|Hidden|Element)")),
]


def string_end(text: str, start: int, quote: str, hashes: str) -> int:
    escape = re.escape("\\" + hashes)
    end = re.escape(quote + hashes)
    tokens = re.compile(rf"{escape}(?P<escaped>.)|{end}", re.S)
    while token := tokens.search(text, start):
        start = token.end()
        if token.group("escaped") is None:
            return start
        if token.group("escaped") == "(":
            start = interpolation_end(text, start)
    return len(text)


def interpolation_end(text: str, start: int) -> int:
    depth = 1
    tokens = re.compile(SWIFT_TOKEN.pattern + r"|[()]")
    while depth and (token := tokens.search(text, start)):
        start = token.end()
        if token.group("quote"):
            start = string_end(text, start, token.group("quote"), token.group("hashes"))
        elif token.group() == "/*":
            start = block_comment_end(text, start)
        else:
            depth += (token.group() == "(") - (token.group() == ")")
    return start if depth == 0 else len(text)


def block_comment_end(text: str, start: int) -> int:
    depth = 1
    while depth and (token := BLOCK_COMMENT.search(text, start)):
        start = token.end()
        depth += 1 if token.group() == "/*" else -1
    return start if depth == 0 else len(text)


def swift_code(text: str) -> tuple[str, str]:
    code, syntax = [], []
    start = 0
    while token := SWIFT_TOKEN.search(text, start):
        plain = text[start:token.start()]
        start = token.end()
        quote = token.group("quote")
        if quote:
            start = string_end(text, start, quote, token.group("hashes"))
        elif token.group() == "/*":
            start = block_comment_end(text, start)
        piece = text[token.start():start]
        blank = re.sub(r"[^\n]", " ", piece)
        comment = re.sub(r"[^\n]", "\0", piece) if not quote else piece
        code.extend((plain, comment))
        syntax.extend((plain, blank))
    return "".join([*code, text[start:]]), "".join([*syntax, text[start:]])


@dataclass
class Scope:
    start: int
    opening: int
    end: int
    parent: int | None
    delimiter: str


def scopes(syntax: str) -> list[Scope]:
    blocks, active = [], []
    closed: dict[int, Scope] = {}
    for token in DELIMITER.finditer(syntax):
        pos, char = token.start(), token.group()
        if char in "([{":
            parent = active[-1].opening if active else None
            floor = parent + 1 if parent is not None else 0
            start = max(floor, syntax.rfind("\n", floor, pos) + 1)
            if char == "{" and not syntax[start:pos].strip() and start > floor:
                pos_before = len(syntax[floor:start].rstrip()) + floor
                start = max(floor, syntax.rfind("\n", floor, pos_before) + 1)
            tail = TRAILING_BLOCK.search(syntax[start:pos]) if char == "{" else None
            if tail and (owner := closed.get(start + tail.start())):
                start = owner.start
            scope = Scope(start, pos, len(syntax), parent, char)
            blocks.append(scope)
            active.append(scope)
        elif active and active[-1].delimiter == CLOSING[char]:
            scope = active.pop()
            scope.end = pos + 1
            closed[pos] = scope
    return blocks


def previews_in(code: str, syntax: str) -> tuple[list[str], set[str]]:
    names, constructors = [], set()
    code = code.replace("\0", " ")
    for macro in PREVIEW.finditer(syntax):
        name = PREVIEW_NAME.match(code, macro.start(1))
        names.append(name.group(1) if name else "")
    if names:
        all_scopes = scopes(syntax)
        # Bead context-grabber-h0vg: what a preview builds only behind a tap (a link's destination, a sheet, a popover,
        # a menu) isn't in its picture, so it is no evidence that the picture shows that view.
        hidden = [(scope.opening, scope.end) for scope in all_scopes
                  if scope.delimiter in "({" and DEFERRED.search(syntax[scope.start:scope.opening + 1])]
        chars = list(syntax)
        for a, b in hidden:
            chars[a:b] = " " * (b - a)
        shown = "".join(chars)
        for scope in all_scopes:
            if scope.delimiter == "{" and PREVIEW.match(syntax, scope.start, scope.opening):
                constructors.update(INITIALIZER_CALL.findall(shown, scope.opening, scope.end))
    return names, constructors


def is_preview_file(path: str) -> bool:
    return path.startswith(PREVIEWS_DIR) or path.endswith("+Preview.swift")


def sibling(path: str) -> str:
    return path[: -len(".swift")] + "+Preview.swift"


def source_lines(code: str) -> list[tuple[int, str, str]]:
    lines, start = [], 0
    for line in code.split("\n"):
        comparable = re.sub(r" *\0+ *", " ", line).strip()
        if comparable:
            lines.append((start, line.replace("\0", " ").rstrip(), comparable))
        start += len(line) + 1
    return lines


def why_not(code: str, syntax: str, changed: list[tuple[int, str]], constructors: set[str]) -> str | None:
    if not changed:
        return None
    code = code.replace("\0", " ")
    blocks = scopes(syntax)
    views = {}
    for scope in blocks:
        if scope.delimiter == "{" and (view := VIEW.search(syntax[scope.start:scope.opening])):
            views[scope.opening] = view.group(1)
    view_names = set(views.values())
    for scope in blocks:
        if scope.delimiter == "{" and (ext := EXTENSION.search(syntax[scope.start:scope.opening])):
            if ext.group(1) in view_names:
                views[scope.opening] = ext.group(1)
    bodies = {scope.opening: views[scope.parent] for scope in blocks
              if scope.delimiter == "{" and scope.parent in views and BODY.search(syntax[scope.start:scope.opening])}
    for start, line in changed:
        pos = start + len(line) - len(line.lstrip())
        enclosing = [scope for scope in blocks if scope.start <= pos < scope.end]
        parts = [(line, syntax[start:start + len(line)])]
        parts.extend((code[scope.start:scope.opening + 1], syntax[scope.start:scope.opening + 1]) for scope in enclosing)
        for text, tokens in parts:
            for kind, pattern in MARKERS:
                if match := pattern.search(tokens):
                    first = text.rfind("\n", 0, match.start()) + 1
                    return f"a changed line shows {kind}: {text[first:].splitlines()[0].strip()[:80]}"
        owner = next((bodies[scope.opening] for scope in reversed(enclosing) if scope.opening in bodies), None)
        if owner is None:
            return f"a change outside any view's body: {line.strip()[:80]}"
        if owner not in constructors:
            return f"no #Preview shows {owner}"
    return None


def uncovered_reason(root: Path, path: str, base: str | None, code: str, syntax: str,
                     constructors: set[str]) -> str | None:
    if base is None:
        return "the whole file needs simulator coverage"
    original = subprocess.run(["git", "show", f"{base}:{path}"], cwd=root, capture_output=True,
                              text=True, errors="replace")
    if original.returncode != 0:
        return "the whole file needs simulator coverage"
    before_code, before_syntax = swift_code(original.stdout)
    before, after = source_lines(before_code), source_lines(code)
    diff = SequenceMatcher(None, [text for _, _, text in before], [text for _, _, text in after], autojunk=False)
    old, new = [], []
    for kind, left, right, start, end in diff.get_opcodes():
        if kind != "equal":
            old.extend((pos, line) for pos, line, _ in before[left:right])
            new.extend((pos, line) for pos, line, _ in after[start:end])
    return why_not(code, syntax, new, constructors) or why_not(before_code, before_syntax, old, constructors)


def plan(root: Path, paths: list[str], base: str | None) -> list[str]:
    out: list[str] = []
    rendered: set[tuple[str, int]] = set()

    def render(f: str, source: tuple[str, str] | None = None) -> tuple[int, set[str]]:
        p = root / f
        if not p.is_file():
            return 0, set()
        names, constructors = previews_in(*(source or swift_code(p.read_text(errors="replace"))))
        for i, name in enumerate(names):
            if (f, i) not in rendered:
                rendered.add((f, i))
                out.append(f"render\t{f}\t{i}\t{name}")
        return len(names), constructors

    for path in paths:
        if not path.startswith(APP) or not path.endswith(".swift") or not (root / path).is_file():
            continue
        code, syntax = swift_code((root / path).read_text(errors="replace"))
        if is_preview_file(path):
            count, _ = render(path, (code, syntax))
            if count == 0 and path.startswith(PREVIEWS_DIR):
                for other in sorted((root / PREVIEWS_DIR).glob("*.swift")):
                    render(str(other.relative_to(root)))
            out.append(f"covered\t{path}")
            continue
        if not VIEW.search(syntax):
            continue
        count, constructors = render(path, (code, syntax))
        sibling_count, sibling_constructors = render(sibling(path))
        if count + sibling_count == 0:
            out.append(f"uncovered\t{path}\tno #Preview in it or in {Path(sibling(path)).name}")
            continue
        why = uncovered_reason(root, path, base, code, syntax, constructors | sibling_constructors)
        out.append(f"uncovered\t{path}\t{why}" if why else f"covered\t{path}")
    return out


EXEMPT = "scripts/native/preview-exempt.txt"
ERROR_NAME = re.compile(r"error|problem|broken|fail|offline|outage|no cockpit", re.I)
LIVE_URL = re.compile(r"https?://([A-Za-z0-9.-]+)")


def blocks(text: str) -> list[tuple[int, str]]:
    """Each #Preview's line number (from 1) and its code, from the macro to its closing brace, comments left out."""
    code, syntax = swift_code(text)
    code = code.replace("\0", " ")
    return [(syntax.count("\n", 0, scope.start) + 1, code[scope.start:scope.end]) for scope in scopes(syntax)
            if scope.delimiter == "{" and PREVIEW.match(syntax, scope.start, scope.opening)]


def debug_only(text: str) -> list[int]:
    """The line numbers of #Previews outside `#if DEBUG` (a commented-out one doesn't count)."""
    stack: list[bool] = []
    bad = []
    for n, line in enumerate(swift_code(text)[1].splitlines(), 1):
        s = line.strip()
        if s.startswith("#if"):
            stack.append(bool(re.search(r"(?<!!)\bDEBUG\b", s)))
        elif s.startswith("#endif") and stack:
            stack.pop()
        elif s.startswith("#else") and stack:
            stack[-1] = False
        elif PREVIEW.match(line) and not any(stack):
            bad.append(n)
    return bad


def exempt_list(root: Path) -> tuple[dict[str, str], list[str]]:
    listed: dict[str, str] = {}
    problems = []
    f = root / EXEMPT
    if not f.is_file():
        return listed, problems
    for n, line in enumerate(f.read_text().splitlines(), 1):
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        path, _, why = s.partition("#")
        path = path.strip()
        if not why.strip():
            problems.append(f"{EXEMPT}:{n}: {path} has no reason after its #")
        elif not (root / path).is_file():
            problems.append(f"{EXEMPT}:{n}: {path} is gone; take it off the list")
        listed[path] = why.strip()
    return listed, problems


def branch_change(root: Path) -> list[str] | None:
    def git(*args: str) -> str | None:
        r = subprocess.run(["git", *args], cwd=root, capture_output=True, text=True)
        return r.stdout if r.returncode == 0 else None
    base = git("merge-base", "HEAD", "origin/main")
    if base is None:
        return None
    diff = git("diff", "--name-only", "--no-renames", base.strip())
    untracked = git("ls-files", "--others", "--exclude-standard")
    if diff is None or untracked is None:
        return None
    return sorted({f for f in (diff + untracked).splitlines() if f})


def check(root: Path, paths: list[str]) -> list[str]:
    listed, problems = exempt_list(root)
    seen: set[str] = set()

    def look(f: str) -> None:
        """Debug-only and offline, for each preview in f."""
        if f in seen or not (root / f).is_file():
            return
        seen.add(f)
        text = (root / f).read_text(errors="replace")
        for n in debug_only(text):
            problems.append(f"{f}:{n}: a #Preview outside #if DEBUG; previews and their fixtures are Debug-only")
        for n, block in blocks(text):
            for host in LIVE_URL.findall(block):
                if not host.endswith(".invalid"):
                    problems.append(f"{f}:{n}: a preview reaches {host}; use fixtures, or a .invalid address a "
                                    "stand-in answers (PreviewCockpit)")
            if re.search(r"\bAppModel\(", block):
                problems.append(f"{f}:{n}: a preview makes the whole AppModel, which starts Health, location and the "
                                "Cockpit; give the view its parts on PreviewFixtures")

    for path in paths:
        if not path.startswith(APP) or not path.endswith(".swift") or not (root / path).is_file():
            continue
        text = (root / path).read_text(errors="replace")
        if is_preview_file(path):
            look(path)
            continue
        code, syntax = swift_code(text)
        if not VIEW.search(syntax):
            continue
        names = previews_in(code, syntax)[0]
        side = root / sibling(path)
        if side.is_file():
            names += previews_in(*swift_code(side.read_text(errors="replace")))[0]
        look(path)
        look(sibling(path))
        if path in listed:
            continue
        if not names:
            problems.append(f"{path}: a changed SwiftUI view with no #Preview; add one on PreviewFixtures (in it, or in "
                            f"{Path(sibling(path)).name}), or list it in {EXEMPT} with the reason")
        elif "BugProblemView(" in syntax and not any(ERROR_NAME.search(n) for n in names):
            problems.append(f"{path}: it can show an error (BugProblemView) but no preview's name says it shows one; "
                            "add an error-state preview (its name saying error or problem)")
    return problems


def main(argv: list[str]) -> int:
    if not argv or argv[0] not in ("plan", "check"):
        print(__doc__.strip().splitlines()[3].strip(), file=sys.stderr)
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
    if argv[0] == "plan":
        print("\n".join(plan(top, paths, base)))
        return 0
    if not paths:
        change = branch_change(top)
        if change is None:
            print("previews check: no merge base with origin/main, so no change to check", file=sys.stderr)
            return 2
        paths = change
    problems = check(top, paths)
    views = [p for p in paths if p.startswith(APP) and p.endswith(".swift")]
    for p in problems:
        print(f"FAIL {p}")
    if not problems:
        print(f"ok   previews: {len(views)} changed app Swift file(s), every changed view has its previews")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
