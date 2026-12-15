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

import os
import re
import subprocess
import sys
from collections.abc import Iterator
from dataclasses import dataclass
from difflib import SequenceMatcher
from functools import cache
from pathlib import Path
from urllib.parse import urlsplit

APP = "native/App/"
PREVIEWS_DIR = "native/App/Previews/"
VIEW = re.compile(r"\b(?:struct|class|enum|extension)\s+([\w.]+)(?:<[^>{]*>)?\s*:\s*"
                  r"(?:[\w.]+\s*[,&]\s*)*(?:SwiftUI\.)?(?:View|UIViewRepresentable|UIViewControllerRepresentable)"
                  r"(?=\s*(?:[,&{]|where\b|$))")
EXTENSION = re.compile(r"\bextension\s+([\w.]+)")
BODY = re.compile(r"\b(?:var|func)\s+\w+.*?(?::|->)\s*some\s+View\b(?:\s+where\s+[^{}=]+)?\s*$", re.S)
PREVIEW = re.compile(r'^[^\S\n]*(#Preview)\b', re.M)
PREVIEW_NAME = re.compile(r'#Preview\s*\(\s*"((?:[^"\\]|\\.)*)"')
INITIALIZER_CALL = re.compile(r"\b(\w+)\s*(?:\.\s*init\s*)?\(")
SWIFT_TOKEN = re.compile(r'//[^\n]*|/\*|(?P<hashes>\#*)(?P<quote>"""|")')
BLOCK_COMMENT = re.compile(r"/\*|\*/")
DELIMITER = re.compile(r"[()\[\]{}]")
TRAILING_BLOCK = re.compile(r"\)\s*$|\}\s*(?:\w+\s*:|else)\s*$")
CLOSING = {")": "(", "]": "[", "}": "{"}
DEFERRED_CALL = re.compile(r"\b(NavigationLink|Menu)\b(?:\s*\.\s*init\b)?\s*(?=[({])|"
                           r"\.\s*(navigationDestination|sheet|fullScreenCover|popover|contextMenu|"
                           r"alert|confirmationDialog|inspector)\b\s*(?=[({])")
ARGUMENT_TOKEN = re.compile(r"[,([{]")
ARGUMENT_LABEL = re.compile(r"\s*(\w+)\s*:\s*")
INVOCATION = re.compile(r"\s*(?=[({])")
TRAILING_CLOSURE = re.compile(r"\s*(?:(\w+)\s*:\s*)?(?=\{)")
DEFERRED_LABELS = {"destination", "content", "menuItems", "menu", "preview", "actions", "message",
                   "onDismiss", "primaryAction"}
BUILDER_BINDING = re.compile(r"\b(?:let|var)\s+(\w+)(?:\s*:[^={};]+)?\s*=\s*"
                             r"(?:([A-Za-z_]\w*)(?=[^\S\n]*[;\n}])|(?=\{))")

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


def string_end(text: str, start: int, quote: str, hashes: str,
               interpolations: list[tuple[int, int]] | None = None) -> int:
    escape = re.escape("\\" + hashes)
    end = re.escape(quote + hashes)
    tokens = re.compile(rf"{escape}(?P<escaped>.)|{end}", re.S)
    while token := tokens.search(text, start):
        start = token.end()
        if token.group("escaped") is None:
            return start
        if token.group("escaped") == "(":
            opening = start - 1
            start = interpolation_end(text, start)
            if interpolations is not None:
                interpolations.append((opening, start))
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


def swift_code(text: str, *, executable_interpolations: bool = False) -> tuple[str, str]:
    code, syntax = [], []
    start = 0
    while token := SWIFT_TOKEN.search(text, start):
        plain = text[start:token.start()]
        code.append(plain)
        syntax.append(plain)
        start = token.end()
        quote = token.group("quote")
        if quote:
            interpolations: list[tuple[int, int]] = []
            start = string_end(text, start, quote, token.group("hashes"), interpolations)
            tail = token.start()
            for a, b in interpolations:
                literal = text[tail:a]
                expression, tokens = swift_code(text[a:b], executable_interpolations=executable_interpolations)
                code.extend((literal, expression))
                syntax.append(re.sub(r"[^\n]", " ", literal))
                syntax.append(tokens if executable_interpolations else re.sub(r"[^\n]", " ", tokens))
                tail = b
            code.append(text[tail:start])
        else:
            if token.group() == "/*":
                start = block_comment_end(text, start)
            tail = token.start()
            code.append(re.sub(r"[^\n]", "\0", text[tail:start]))
        syntax.append(re.sub(r"[^\n]", " ", text[tail:start]))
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


def arguments(syntax: str, parens: Scope, by_opening: dict[int, Scope]) -> Iterator[tuple[int, int]]:
    start = pos = parens.opening + 1
    end = parens.end - 1
    while token := ARGUMENT_TOKEN.search(syntax, pos, end):
        if token.group() == ",":
            yield start, token.start()
            start = pos = token.end()
        else:
            pos = by_opening[token.start()].end
    yield start, end


def deferred_ranges(syntax: str, body: Scope, by_opening: dict[int, Scope]) -> list[tuple[int, int]]:
    hidden = []
    for call in DEFERRED_CALL.finditer(syntax, body.opening + 1, body.end):
        pos = call.end()
        labels = set()
        if syntax[pos] == "(":
            parens = by_opening[pos]
            for start, end in arguments(syntax, parens, by_opening):
                label = ARGUMENT_LABEL.match(syntax, start, end)
                if label:
                    labels.add(label.group(1))
                    if label.group(1) in DEFERRED_LABELS:
                        hidden.append((label.end(), end))
                elif call.group(2) == "contextMenu":
                    hidden.append((start, end))
            pos = parens.end
        first_is_content = not (
            (call.group(1) == "NavigationLink" and labels & {"destination", "value"})
            or (call.group(1) == "Menu" and "content" in labels)
        )
        match = TRAILING_CLOSURE.match(syntax, pos, body.end)
        while match:
            closure = by_opening[match.end()]
            label = match.group(1)
            if label in DEFERRED_LABELS or (label is None and first_is_content):
                hidden.append((closure.opening, closure.end))
            match = TRAILING_CLOSURE.match(syntax, closure.end, body.end)
            if match and not match.group(1):
                break
    return hidden


def visible_constructors(syntax: str, body: Scope, by_opening: dict[int, Scope]) -> set[str]:
    hidden = deferred_ranges(syntax, body, by_opening)
    if not hidden:
        return set(INITIALIZER_CALL.findall(syntax, body.opening, body.end))
    bindings = list(BUILDER_BINDING.finditer(syntax, body.opening + 1, body.end))
    for binding in reversed(bindings):
        if binding.group(2):
            start, end = binding.span(2)
            owner = next(scope for scope in reversed(by_opening.values())
                         if scope.opening < binding.start() < scope.end)
        else:
            closure = by_opening[binding.end()]
            start, end = closure.opening, closure.end
            owner = by_opening[closure.parent]
        name = re.escape(binding.group(1))
        references = re.compile(rf"\b{name}\b(?!\s*:)").finditer(syntax, end, owner.end)
        uses = [any(start <= ref.start() < end for start, end in hidden) for ref in references]
        if uses and all(uses):
            hidden.append((start, end))
    shown = list(syntax[body.opening:body.end])
    for start, end in hidden:
        shown[start - body.opening:end - body.opening] = " " * (end - start)
    return set(INITIALIZER_CALL.findall("".join(shown)))


@dataclass
class Preview:
    name: str
    start: int
    end: int
    constructors: set[str]
    branches: list[ConditionalBranch]

    @property
    def debug_only(self) -> bool:
        return bool(self.branches) and self.branches[-1].debug_only


def previews_in(code: str, syntax: str) -> list[Preview]:
    if not PREVIEW.search(syntax):
        return []
    code = code.replace("\0", " ")
    by_opening = {scope.opening: scope for scope in scopes(syntax)}
    branches = conditional_branches(syntax)
    previews = []
    for macro in PREVIEW.finditer(syntax):
        start = macro.start(1)
        invocation = INVOCATION.match(syntax, macro.end())
        form = by_opening[invocation.end()] if invocation else None
        end = form.end if form else macro.end()
        body = form
        if form and form.delimiter == "(":
            trailing = TRAILING_CLOSURE.match(syntax, end)
            body = None
            if trailing:
                body = by_opening[trailing.end()]
            else:
                for a, b in arguments(syntax, form, by_opening):
                    label = ARGUMENT_LABEL.match(syntax, a, b)
                    if label and label.group(1) == "body" and syntax[label.end():label.end() + 1] == "{":
                        body = by_opening[label.end()]
                        break
        name = PREVIEW_NAME.match(code, start)
        constructors = visible_constructors(syntax, body, by_opening) if body else set()
        guards = [branch for branch in branches if branch.start <= start < branch.end]
        previews.append(Preview(name.group(1) if name else "", start, max(end, body.end) if body else end,
                                constructors, guards))
    return previews


def name_key(name: str) -> str:
    return re.sub(r"[^0-9a-z]+", " ", re.sub(r"['’]", "", name.lower())).strip()


def snapshot_name(path: str, device: str) -> str:
    """The preview name in Xcode's snapshot file name. Xcode 27.2 wrote "Name - 2026-12-13 at 7.03.40 PM.png";
    Xcode 27.3 writes a slug with the device and a stamp, "name-ipad-pro-11-inch-m5-2026-12-14-173839.png"."""
    stem = os.path.splitext(os.path.basename(path))[0]
    old = re.sub(r" - \d{4}-\d{2}-\d{2} at .*$", "", stem)
    if old != stem:
        return old
    stem = re.sub(r"-\d{4}-\d{2}-\d{2}-\d{6}$", "", stem)
    slug = "-" + "-".join(name_key(device).split())
    return stem[: -len(slug)] if slug != "-" and stem.endswith(slug) else stem


def snapshot_is(got: str, expected: str, names: list[str]) -> bool:
    """Whether Xcode's snapshot, named `got`, is the preview named `expected` among the file's `names`. A long name's
    snapshot may be cut short, so a prefix counts, but only when it is the prefix of that preview's name alone: a short
    name that starts several of the file's names ("Live" of "Live, listening") is another preview's picture."""
    g, e = name_key(got), name_key(expected)
    if not g:
        return False
    if g == e:
        return True
    return e.startswith(g) and [name_key(n).startswith(g) for n in names].count(True) == 1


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


def view_scopes(syntax: str, blocks: list[Scope]) -> dict[int, str]:
    views = {}
    for scope in blocks:
        if scope.delimiter == "{" and (view := VIEW.search(syntax[scope.start:scope.opening])):
            views[scope.opening] = view.group(1)
    view_names = set(views.values())
    for scope in blocks:
        if scope.delimiter == "{" and (ext := EXTENSION.search(syntax[scope.start:scope.opening])):
            if ext.group(1) in view_names:
                views[scope.opening] = ext.group(1)
    return views


def why_not(code: str, syntax: str, changed: list[tuple[int, str]], constructors: set[str]) -> str | None:
    if not changed:
        return None
    code = code.replace("\0", " ")
    blocks = scopes(syntax)
    views = view_scopes(syntax, blocks)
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

    def render(f: str, source: tuple[str, str] | None = None) -> tuple[list[Preview], set[str]]:
        p = root / f
        if not p.is_file():
            return [], set()
        previews = previews_in(*(source or swift_code(p.read_text(errors="replace"))))
        constructors = set()
        for i, preview in enumerate(previews):
            if not preview.debug_only:
                continue
            constructors.update(preview.constructors)
            if (f, i) not in rendered:
                rendered.add((f, i))
                out.append(f"render\t{f}\t{i}\t{preview.name}")
        return previews, constructors

    for path in paths:
        if not path.startswith(APP) or not path.endswith(".swift") or not (root / path).is_file():
            continue
        code, syntax = swift_code((root / path).read_text(errors="replace"))
        if is_preview_file(path):
            previews, _ = render(path, (code, syntax))
            if previews and not any(p.debug_only for p in previews):
                out.append(f"uncovered\t{path}\tno #Preview can run exclusively in Debug")
                continue
            if not previews and path.startswith(PREVIEWS_DIR):
                for other in sorted((root / PREVIEWS_DIR).glob("*.swift")):
                    render(str(other.relative_to(root)))
            out.append(f"covered\t{path}")
            continue
        if not VIEW.search(syntax):
            continue
        own, constructors = render(path, (code, syntax))
        side, sibling_constructors = render(sibling(path))
        if not any(p.debug_only for p in own + side):
            why = ("no #Preview can run exclusively in Debug" if own or side
                   else f"no #Preview in it or in {Path(sibling(path)).name}")
            out.append(f"uncovered\t{path}\t{why}")
            continue
        why = uncovered_reason(root, path, base, code, syntax, constructors | sibling_constructors)
        out.append(f"uncovered\t{path}\t{why}" if why else f"covered\t{path}")
    return out


EXEMPT = "scripts/native/preview-exempt.txt"
ERROR_NAME = re.compile(r"error|problem|broken|fail|offline|outage|no cockpit", re.I)
WEB_ADDRESS = re.compile(r"""https?://[^\s"'<>\x00]*""", re.I)
APP_MODEL = re.compile(r"\bAppModel\s*(?:\(|\.\s*init\b)")
COPYABLE_ERROR = re.compile(r"\bBugProblemView\s*(?:\(|\.\s*init\b)")
CONDITIONAL = re.compile(r"^[^\S\n]*#(if|elseif|else|endif)\b([^\n]*)", re.M)
CONDITION_TOKEN = re.compile(r"\|\||&&|[()]")


def conditional_value(condition: str, debug: bool) -> bool | None:
    condition = condition.strip()
    depth = 0
    conjunction = None
    for token in CONDITION_TOKEN.finditer(condition):
        op = token.group()
        if op == "(":
            depth += 1
        elif op == ")":
            depth -= 1
        elif depth == 0:
            if op == "||":
                left = conditional_value(condition[:token.start()], debug)
                right = conditional_value(condition[token.end():], debug)
                return True if True in (left, right) else None if None in (left, right) else False
            conjunction = conjunction or token
    if conjunction:
        left = conditional_value(condition[:conjunction.start()], debug)
        right = conditional_value(condition[conjunction.end():], debug)
        return False if False in (left, right) else None if None in (left, right) else True
    if condition.startswith("(") and condition.endswith(")"):
        return conditional_value(condition[1:-1], debug)
    if condition.startswith("!"):
        value = conditional_value(condition[1:], debug)
        return None if value is None else not value
    return {"DEBUG": debug, "false": False, "true": True}.get(condition)


@dataclass
class ConditionalBranch:
    start: int
    end: int
    debug: bool
    release: bool
    remaining_debug: bool
    remaining_release: bool

    @property
    def debug_only(self) -> bool:
        return self.debug and not self.release


def conditional_branches(syntax: str) -> list[ConditionalBranch]:
    active: list[ConditionalBranch] = []
    branches = []
    for directive in CONDITIONAL.finditer(syntax):
        kind, condition = directive.groups()
        debug = release = True
        if kind != "if" and active:
            previous = active.pop()
            previous.end = directive.start()
            debug, release = previous.remaining_debug, previous.remaining_release
        elif active:
            debug, release = active[-1].debug, active[-1].release
        if kind == "endif":
            continue
        in_debug = True if kind == "else" else conditional_value(condition, debug=True)
        in_release = True if kind == "else" else conditional_value(condition, debug=False)
        branch = ConditionalBranch(directive.end(), len(syntax), debug and in_debug is not False,
                                   release and in_release is not False, debug and in_debug is not True,
                                   release and in_release is not True)
        active.append(branch)
        branches.append(branch)
    return branches


def error_views(syntax: str) -> set[str]:
    if not COPYABLE_ERROR.search(syntax):
        return set()
    blocks = scopes(syntax)
    views = view_scopes(syntax, blocks)
    owners = [scope for scope in blocks if scope.opening in views]
    errors = set()
    for error in COPYABLE_ERROR.finditer(syntax):
        for scope in reversed(owners):
            if scope.opening < error.start() < scope.end:
                errors.add(views[scope.opening])
                break
    return errors


def exempt_list(root: Path) -> tuple[dict[str, str], list[str]]:
    listed: dict[str, str] = {}
    problems = []
    f = root / EXEMPT
    if not f.is_file():
        return listed, [f"{EXEMPT}: the reviewed exemption list is missing; restore it"]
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
    def git(*args: str, check: bool = True) -> str:
        return subprocess.run(["git", *args], cwd=root, capture_output=True, text=True, check=check).stdout

    base = git("merge-base", "HEAD", "origin/main", check=False).strip()
    if not base:
        return None
    diff = git("diff", "--name-only", "--no-renames", base)
    untracked = git("ls-files", "--others", "--exclude-standard")
    return sorted(set(diff.splitlines()) | set(untracked.splitlines()))


def check(root: Path, paths: list[str]) -> list[str]:
    listed, problems = exempt_list(root)

    @cache
    def look(f: str) -> tuple[str, list[Preview]]:
        file = root / f
        if not file.is_file():
            return "", []
        text = file.read_text(errors="replace")
        code, syntax = swift_code(text)
        previews = previews_in(code, syntax)
        preview_regions = set()
        for preview in previews:
            start, end = preview.start, preview.end
            n = syntax.count("\n", 0, start) + 1
            if not preview.debug_only:
                problems.append(f"{f}:{n}: a #Preview outside #if DEBUG or unreachable in Debug; "
                                "previews must be reachable only in Debug")
            preview_regions.update((branch.start, branch.end) for branch in preview.branches if branch.debug_only)
            preview_regions.add((start, end))
            block = code[start:end]
            for address in WEB_ADDRESS.findall(block):
                try:
                    host = urlsplit(address).hostname
                except ValueError:
                    host = None
                if not host or not host.endswith(".invalid"):
                    destination = host or "an address with no valid hostname"
                    problems.append(f"{f}:{n}: a preview reaches {destination}; use fixtures, or a .invalid "
                                    "address a stand-in answers (PreviewCockpit)")
        if preview_regions or is_preview_file(f):
            _, executable = swift_code(text, executable_interpolations=True)
            for model in APP_MODEL.finditer(executable):
                if is_preview_file(f) or any(a <= model.start() < b for a, b in preview_regions):
                    n = syntax.count("\n", 0, model.start()) + 1
                    problems.append(f"{f}:{n}: a preview makes the whole AppModel, which starts Health, location and "
                                    "the Cockpit; give the view its parts on PreviewFixtures")
        return syntax, [preview for preview in previews if preview.debug_only]

    for path in paths:
        if not path.startswith(APP) or not path.endswith(".swift"):
            continue
        syntax, own = look(path)
        if is_preview_file(path) or not VIEW.search(syntax):
            continue
        _, side = look(sibling(path))
        previews = own + side
        if path in listed:
            continue
        if not previews:
            problems.append(f"{path}: a changed SwiftUI view with no #Preview that can run exclusively in Debug; "
                            f"add one on PreviewFixtures (in it, or in {Path(sibling(path)).name})")
            continue
        shown_errors = {name for preview in previews if ERROR_NAME.search(preview.name)
                        for name in preview.constructors}
        for view in sorted(error_views(syntax) - shown_errors):
            problems.append(f"{path}: it can show an error (BugProblemView) in {view}; "
                            f"add a preview showing {view} with an error-state name")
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
        try:
            change = branch_change(top)
        except subprocess.CalledProcessError as error:
            print(f"previews check: {error.stderr.strip() or error}", file=sys.stderr)
            return 2
        if change is None:
            print("previews check: no merge base with origin/main, so no change to check")
        paths = change or []
    problems = check(top, paths)
    views = [p for p in paths if p.startswith(APP) and p.endswith(".swift")]
    for p in problems:
        print(f"FAIL {p}. To exempt a view from preview coverage, list it in {EXEMPT} with a reviewed reason.")
    if not problems:
        print(f"ok   previews: {len(views)} changed app Swift file(s), every changed view has its previews")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
