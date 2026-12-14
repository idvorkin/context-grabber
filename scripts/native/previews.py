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

# What a still picture can't show, by kind. A changed line (comments left out) that matches one sends the file to the
# simulator, as before.
MARKERS: list[tuple[str, re.Pattern[str]]] = [
    ("navigation", re.compile(r"Navigation(Link|Stack|SplitView)|navigationDestination|\.sheet\(|fullScreenCover|"
                              r"\.popover\(|\.alert\(|confirmationDialog|openURL|onOpenURL|\bdismiss\b|TabView")),
    ("a gesture or control", re.compile(r"Gesture\b|onTapGesture|onLongPress|\.gesture\(|contextMenu|swipeActions|"
                                        r"onDrop|draggable|onKeyPress|keyboardShortcut|\.focused|\bonSubmit\b|"
                                        r"\b(?:Button|Toggle|Picker|TextField|SecureField|Slider|Stepper|DatePicker|"
                                        r"Menu|Link)\s*[({]|\.(?:searchable|disabled|allowsHitTesting|contentShape)\b|"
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
        for scope in scopes(syntax):
            if scope.delimiter == "{" and PREVIEW.match(syntax, scope.start, scope.opening):
                constructors.update(INITIALIZER_CALL.findall(syntax, scope.opening, scope.end))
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
