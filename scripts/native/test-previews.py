#!/usr/bin/env python3
"""Stories 1967, 1968 (bead context-grabber-iugn): scripts/native/previews.py's plan, on throwaway files and a throwaway
git repository: which previews a changed view renders, and which views need no simulator. Story 1969 (bead
context-grabber-ladz): its check, which holds a changed view to its previews."""
from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
PREVIEWS = HERE / "previews.py"
failed = 0


def check(label: str, got: list[str], want: list[str]) -> None:
    global failed
    if got == want:
        print(f"ok   {label}")
    else:
        failed = 1
        print(f"FAIL {label}")
        print("     wanted:\n       " + "\n       ".join(want))
        print("     got:\n       " + "\n       ".join(got))


def plan(root: Path, *args: str) -> list[str]:
    r = subprocess.run([sys.executable, "-I", str(PREVIEWS), "plan", "--root", str(root), *args],
                       capture_output=True, text=True, check=True)
    return [l for l in r.stdout.splitlines() if l]


def git(root: Path, *args: str) -> None:
    subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *args], cwd=root, check=True,
                   capture_output=True)


VIEW = """import SwiftUI

struct Tile: View {
  let title: String
  var body: some View {
    Text(title)
      .padding(8)
      .accessibilityIdentifier("tile")
  }
}

#if DEBUG
  #Preview("Light") { Tile(title: "a") }
  // #Preview("Commented out") { Tile(title: "b") }
  /*
  /* A nested comment */
  #Preview("Commented block") { Tile(title: "d") }
  */
  #Preview { Tile(title: "c").preferredColorScheme(.dark) }
#endif
"""

with tempfile.TemporaryDirectory() as d:
    root = Path(d)
    app = root / "native/App"
    (app / "Home").mkdir(parents=True)
    (app / "Previews").mkdir()
    (app / "Home/Tile.swift").write_text(VIEW)
    (app / "Home/Bare.swift").write_text("import SwiftUI\n\nstruct Bare: View {\n  var body: some View { Text(\"x\") }\n}\n")
    split = app / "Home/Split.swift"
    split_preview = app / "Home/Split+Preview.swift"
    split_view = ('import SwiftUI\n\nstruct Split: View {\n  var body: some View {\n'
                  '    Text("s").padding(8)\n  }\n  static func icon() -> String { "star" }\n}\n'
                  'func modelHelper() -> Int { 1 }\n')
    split_preview_text = '#if DEBUG\n  import SwiftUI\n  #Preview("Split") { Split() }\n#endif\n'
    split.write_text(split_view)
    split_preview.write_text(split_preview_text)
    (app / "Home/Model.swift").write_text("struct Model { var n = 0 }\n")
    (app / "Previews/AppPreviews.swift").write_text("#if DEBUG\n  import SwiftUI\n  #Preview(\"A\") { Text(\"a\") }\n  #Preview(\"B\") { Text(\"b\") }\n#endif\n")
    (app / "Previews/Fixtures.swift").write_text("#if DEBUG\n  enum Fixtures {}\n#endif\n")
    (root / "native/ContextCore").mkdir(parents=True)
    (root / "native/ContextCore/Thing.swift").write_text("struct Thing: View {}\n")

    check("no base: whole view files need the simulator", plan(root, "native/App/Home/Tile.swift"), [
        "render\tnative/App/Home/Tile.swift\t0\tLight",
        "render\tnative/App/Home/Tile.swift\t1\t",
        "uncovered\tnative/App/Home/Tile.swift\tthe whole file needs simulator coverage",
    ])
    check("a view with no preview is uncovered, named", plan(root, "native/App/Home/Bare.swift"), [
        "uncovered\tnative/App/Home/Bare.swift\tno #Preview in it or in Bare+Preview.swift",
    ])
    check("a +Preview sibling renders and the whole view file with a helper needs the simulator",
          plan(root, "native/App/Home/Split.swift"), [
        "render\tnative/App/Home/Split+Preview.swift\t0\tSplit",
        "uncovered\tnative/App/Home/Split.swift\tthe whole file needs simulator coverage",
    ])
    check("a +Preview file is covered and rendered", plan(root, "native/App/Home/Split+Preview.swift"), [
        "render\tnative/App/Home/Split+Preview.swift\t0\tSplit",
        "covered\tnative/App/Home/Split+Preview.swift",
    ])
    check("the fixtures render every preview in their folder", plan(root, "native/App/Previews/Fixtures.swift"), [
        "render\tnative/App/Previews/AppPreviews.swift\t0\tA",
        "render\tnative/App/Previews/AppPreviews.swift\t1\tB",
        "covered\tnative/App/Previews/Fixtures.swift",
    ])
    check("not a view, not the app, or gone: nothing", plan(
        root, "native/App/Home/Model.swift", "native/ContextCore/Thing.swift", "native/App/Home/Gone.swift",
        "docs/x.md"), [])
    check("a preview twice is rendered once", plan(root, "native/App/Home/Split.swift", "native/App/Home/Split+Preview.swift"), [
        "render\tnative/App/Home/Split+Preview.swift\t0\tSplit",
        "uncovered\tnative/App/Home/Split.swift\tthe whole file needs simulator coverage",
        "covered\tnative/App/Home/Split+Preview.swift",
    ])

    # Against a base, only the changed lines count.
    git(root, "init", "-q", "-b", "main")
    git(root, "add", "-A")
    git(root, "commit", "-q", "-m", "base")
    split.write_text(split_view.replace(".padding(8)", ".padding(12)"))
    check("a sibling preview covers a padding edit in the view it shows",
          plan(root, "--base", "main", "native/App/Home/Split.swift"), [
        "render\tnative/App/Home/Split+Preview.swift\t0\tSplit",
        "covered\tnative/App/Home/Split.swift",
    ])
    split_preview.write_text('#if DEBUG\n  import SwiftUI\n'
                             '  #Preview("Icon only") { Image(systemName: Split.icon()) }\n#endif\n')
    check("a sibling preview that calls a static helper still renders but does not cover the view",
          plan(root, "--base", "main", "native/App/Home/Split.swift"), [
        "render\tnative/App/Home/Split+Preview.swift\t0\tIcon only",
        "uncovered\tnative/App/Home/Split.swift\tno #Preview shows Split",
    ])
    split_preview.write_text(split_preview_text)
    check("an unreadable base keeps simulator coverage", plan(root, "--base", "missing", "native/App/Home/Split.swift")[-1:], [
        "uncovered\tnative/App/Home/Split.swift\tthe whole file needs simulator coverage",
    ])
    tile = app / "Home/Tile.swift"
    tile.write_text(VIEW.replace(".padding(8)", ".padding(12)"))
    check("a padding change against the base is covered", plan(root, "--base", "main", "native/App/Home/Tile.swift"), [
        "render\tnative/App/Home/Tile.swift\t0\tLight",
        "render\tnative/App/Home/Tile.swift\t1\t",
        "covered\tnative/App/Home/Tile.swift",
    ])
    tile.write_text(VIEW.replace(".padding(8)", ".padding(8)\n      // a note on the padding\n      .onTapGesture {}"))
    check("a gesture against the base is not", plan(root, "--base", "main", "native/App/Home/Tile.swift"), [
        "render\tnative/App/Home/Tile.swift\t0\tLight",
        "render\tnative/App/Home/Tile.swift\t1\t",
        "uncovered\tnative/App/Home/Tile.swift\ta changed line shows a gesture or control: .onTapGesture {}",
    ])
    tile.write_text(VIEW.replace(".padding(8)", ".padding(8)\n      .allowsHitTesting(false)"))
    check("adding hit testing behavior requires the simulator",
          plan(root, "--base", "main", "native/App/Home/Tile.swift")[-1:], [
        "uncovered\tnative/App/Home/Tile.swift\ta changed line shows a gesture or control: .allowsHitTesting(false)",
    ])
    tile.write_text(VIEW.replace("  var body", "  // the tile's look\n  var body"))
    check("a comment alone is covered", plan(root, "--base", "main", "native/App/Home/Tile.swift"), [
        "render\tnative/App/Home/Tile.swift\t0\tLight",
        "render\tnative/App/Home/Tile.swift\t1\t",
        "covered\tnative/App/Home/Tile.swift",
    ])
    tile.write_text(VIEW.replace('Identifier("tile")', 'Identifier("tile") /* .onAppear {} */'))
    check("an inline comment on an accessibility line has no effect on coverage",
          plan(root, "--base", "main", "native/App/Home/Tile.swift")[-1:], ["covered\tnative/App/Home/Tile.swift"])
    tile.write_text(VIEW.replace('    Text(title)', '    Button {\n      go()\n    } label: {\n      Text(title)\n    }'))
    git(root, "commit", "-qam", "a button")
    tile.write_text(VIEW.replace('    Text(title)', '    Button {\n      goFaster()\n    } label: {\n      Text(title)\n    }'))
    check("a line inside a button's action is a button change", plan(root, "--base", "main", "native/App/Home/Tile.swift")[-1:], [
        "uncovered\tnative/App/Home/Tile.swift\ta changed line shows a gesture or control: Button {",
    ])
    git(root, "checkout", "-q", "--", ".")
    git(root, "reset", "-q", "--hard", "main")
    tile.write_text(VIEW + "\nfunc tileTitle(_ n: Int) -> String {\n  \"n\\(n + 1)\"\n}\n")
    git(root, "commit", "-qam", "a helper")
    tile.write_text(VIEW + "\nfunc tileTitle(_ n: Int) -> String {\n  \"n\\(n + 2)\"\n}\n")
    check("a helper outside every view's body needs the simulator", plan(root, "--base", "HEAD", "native/App/Home/Tile.swift")[-1:], [
        'uncovered\tnative/App/Home/Tile.swift\ta change outside any view\'s body: "n\\(n + 2)"',
    ])

    shared = VIEW + '\nstruct Other: View {\n  var body: some View {\n    Text("other").padding(4)\n  }\n}\n'
    shared = shared.replace('Tile(title: "a")', 'Tile(title: "Other") /* Other() */')
    tile.write_text(shared)
    git(root, "commit", "-qam", "two views, only one previewed")
    tile.write_text(shared.replace(".padding(4)", ".padding(6)"))
    check("a preview of one view cannot cover layout in a second view",
          plan(root, "--base", "HEAD", "native/App/Home/Tile.swift")[-1:], [
        "uncovered\tnative/App/Home/Tile.swift\tno #Preview shows Other",
    ])
    static_only = shared.replace(
        'Tile(title: "Other") /* Other() */', 'Tile(title: Other.title())').replace(
        "struct Other: View {", 'struct Other: View {\n  static func title() -> String { "other" }')
    tile.write_text(static_only)
    git(root, "commit", "-qam", "an inline preview calls a static helper")
    tile.write_text(static_only.replace(".padding(4)", ".padding(6)"))
    check("an inline preview calling a static helper cannot cover layout in that helper's view",
          plan(root, "--base", "HEAD", "native/App/Home/Tile.swift")[-1:], [
        "uncovered\tnative/App/Home/Tile.swift\tno #Preview shows Other",
    ])

    controls = VIEW.replace("    Text(title)", """    Picker("Show", selection: $selection) {
      Text("pick me")
    }
    Text(title)
      .searchable(
        text: $query
      )
      .disabled(
        locked
      )
      .allowsHitTesting(true)
      .contentShape(
        Rectangle()
      )
      .navigationDestination(
        isPresented: $presented
      ) {
        Text("destination")
      }
      .onAppear {
        first()
        last()
      }""")
    tile.write_text(controls)
    git(root, "commit", "-qam", "interactive view")
    for old, new, kind, header in [
        ('Text("pick me")', 'Text("another choice")', "a gesture or control", 'Picker("Show", selection: $selection) {'),
        ("$query", "$otherQuery", "a gesture or control", ".searchable("),
        ("locked", "otherwiseLocked", "a gesture or control", ".disabled("),
        ("      .allowsHitTesting(true)\n", "", "a gesture or control", ".allowsHitTesting(true)"),
        ("Rectangle()", "Circle()", "a gesture or control", ".contentShape("),
        ('Text("destination")', 'Text("new destination")', "navigation", ".navigationDestination("),
        ("        last()\n", "", "something over time", ".onAppear {"),
    ]:
        tile.write_text(controls.replace(old, new))
        check(f"{header} keeps its mapped coverage when its contents change",
              plan(root, "--base", "HEAD", "native/App/Home/Tile.swift")[-1:], [
            f"uncovered\tnative/App/Home/Tile.swift\ta changed line shows {kind}: {header}",
        ])

    (app / "Home/New.swift").write_text("import SwiftUI\n\nstruct New: View {\n  var body: some View { Text(\"n\") }\n}\n"
                                        "func modelHelper() -> Int { 1 }\n"
                                        "#if DEBUG\n  #Preview { New() }\n#endif\n")
    check("a new file is all change", plan(root, "--base", "main", "native/App/Home/New.swift"), [
        "render\tnative/App/Home/New.swift\t0\t",
        "uncovered\tnative/App/Home/New.swift\tthe whole file needs simulator coverage",
    ])



def checked(root: Path, *paths: str) -> tuple[int, list[str]]:
    r = subprocess.run([sys.executable, "-I", str(PREVIEWS), "check", "--root", str(root), *paths],
                       capture_output=True, text=True)
    return r.returncode, [l for l in r.stdout.splitlines() if l.startswith("FAIL")]


def says(label: str, result: tuple[int, list[str]], code: int, *fragments: str) -> None:
    global failed
    rc, lines = result
    text = "\n".join(lines)
    if rc == code and all(f in text for f in fragments) and (code == 0) == (not lines):
        print(f"ok   {label}")
    else:
        failed = 1
        print(f"FAIL {label}: exit {rc}, wanted {code} with {fragments}")
        print("     " + "\n     ".join(lines))


def view(name: str, body: str = 'Text("x")', extra: str = "") -> str:
    return f"import SwiftUI\n\nstruct {name}: View {{\n  var body: some View {{ {body} }}\n}}\n{extra}"


with tempfile.TemporaryDirectory() as d:
    root = Path(d)
    app = root / "native/App/Home"
    app.mkdir(parents=True)
    (root / "scripts/native").mkdir(parents=True)
    w = lambda name, text: (app / name).write_text(text)
    w("Bare.swift", view("Bare"))
    w("Good.swift", view("Good", extra='#if DEBUG\n  #Preview("Good") { Good() }\n#endif\n'))
    w("Model.swift", "struct Model { var n = 0 }\n")
    w("Loose.swift", view("Loose", extra='#Preview("Loose") { Loose() }\n'))
    w("Live.swift", view("Live", extra='#if DEBUG\n  #Preview("Live") {\n    Link("x", destination: URL(string: "https://idvorkin.com")!)\n  }\n#endif\n'))
    w("Stand.swift", view("Stand", extra='#if DEBUG\n  #Preview("Stand") {\n    Link("x", destination: URL(string: "https://preview.cockpit.invalid/chat")!)\n  }\n#endif\n'))
    w("Whole.swift", view("Whole", extra='#if DEBUG\n  #Preview("Whole") { Whole().environmentObject(AppModel()) }\n#endif\n'))
    w("Oops.swift", view("Oops", 'BugProblemView(problem: p)', '#if DEBUG\n  #Preview("Fine") { Oops() }\n#endif\n'))
    w("Shown.swift", view("Shown", 'BugProblemView(problem: p)', '#if DEBUG\n  #Preview("Fine") { Shown() }\n  #Preview("Cockpit down (error on purpose)") { Shown() }\n#endif\n'))
    w("Side.swift", view("Side"))
    w("Side+Preview.swift", '#if DEBUG\n  import SwiftUI\n  #Preview("Side") { Side() }\n#endif\n')
    w("Listed.swift", view("Listed"))
    h = lambda name: f"native/App/Home/{name}"

    says("check: a view with no preview fails, saying what to do", checked(root, h("Bare.swift")), 1,
         "native/App/Home/Bare.swift: a changed SwiftUI view with no #Preview", "preview-exempt.txt")
    says("check: a view with a Debug-only preview passes", checked(root, h("Good.swift")), 0)
    says("check: its +Preview sibling counts", checked(root, h("Side.swift")), 0)
    says("check: not a view, gone, or outside the app: passes", checked(
        root, h("Model.swift"), h("Gone.swift"), "native/ContextCore/X.swift", "docs/a.md"), 0)
    says("check: a preview outside #if DEBUG fails", checked(root, h("Loose.swift")), 1,
         "Loose.swift:6: a #Preview outside #if DEBUG")
    says("check: a preview that reaches the web fails", checked(root, h("Live.swift")), 1,
         "Live.swift:7: a preview reaches idvorkin.com")
    says("check: a .invalid stand-in passes", checked(root, h("Stand.swift")), 0)
    says("check: the whole AppModel in a preview fails", checked(root, h("Whole.swift")), 1,
         "Whole.swift:7: a preview makes the whole AppModel")
    says("check: an error the view can show needs an error preview", checked(root, h("Oops.swift")), 1,
         "Oops.swift: it can show an error (BugProblemView)")
    says("check: an error preview by name passes", checked(root, h("Shown.swift")), 0)
    (root / "scripts/native/preview-exempt.txt").write_text(
        "# reviewed\nnative/App/Home/Listed.swift  # a container of other screens, each with its own previews\n")
    says("check: a listed view passes", checked(root, h("Listed.swift")), 0)
    (root / "scripts/native/preview-exempt.txt").write_text("native/App/Home/Listed.swift\n")
    says("check: a listing needs its reason", checked(root, h("Listed.swift")), 1, "Listed.swift has no reason")
    (root / "scripts/native/preview-exempt.txt").write_text("native/App/Home/Gone.swift  # was a view\n")
    says("check: a listed file that is gone fails", checked(root, h("Good.swift")), 1, "Gone.swift is gone")
    (root / "scripts/native/preview-exempt.txt").write_text("")

    # With no paths, the branch's change against origin/main: a new view with no preview fails.
    git(root, "init", "-q", "-b", "main")
    git(root, "add", "-A")
    git(root, "commit", "-q", "-m", "base")
    git(root, "update-ref", "refs/remotes/origin/main", "HEAD")
    says("check: main itself, nothing changed, passes", checked(root), 0)
    w("New.swift", view("New"))
    says("check: the branch's untracked view with no preview fails", checked(root), 1, "native/App/Home/New.swift")
    (app / "Bare.swift").write_text(view("Bare", 'Text("y")'))
    git(root, "add", "-A")
    git(root, "commit", "-q", "-m", "change")
    says("check: a committed change to a view with no preview fails", checked(root), 1,
         "native/App/Home/Bare.swift", "native/App/Home/New.swift")


# Bead context-grabber-h0vg: a control modifier is a control change, and a view the preview builds only behind a tap
# (a link's destination, a sheet) isn't in its picture.
with tempfile.TemporaryDirectory() as d:
    root = Path(d)
    home = root / "native/App/Home"
    home.mkdir(parents=True)
    row = """import SwiftUI

struct Row: View {
  var body: some View {
    Button("Go") {}
      .buttonStyle(.borderless)
      .padding(8)
  }
}

struct Holder: View {
  var body: some View { Text("holder") }
}

#if DEBUG
  #Preview("Row") { Row() }
  #Preview("Holder") {
    NavigationStack {
      NavigationLink("open") { Holder() }
    }
  }
#endif
"""
    (home / "Row.swift").write_text(row)
    git(root, "init", "-q", "-b", "main")
    git(root, "add", "-A")
    git(root, "commit", "-q", "-m", "base")
    (home / "Row.swift").write_text(row.replace(".buttonStyle(.borderless)", ".buttonStyle(.plain)"))
    got = plan(root, "--base", "main", "native/App/Home/Row.swift")
    check("a changed button style needs the simulator", [l for l in got if not l.startswith("render")], [
        "uncovered\tnative/App/Home/Row.swift\ta changed line shows a gesture or control: .buttonStyle(.plain)",
    ])
    (home / "Row.swift").write_text(row.replace('Text("holder")', 'Text("holder").padding(4)'))
    got = plan(root, "--base", "main", "native/App/Home/Row.swift")
    check("a view built only behind a link's tap isn't shown", [l for l in got if not l.startswith("render")], [
        "uncovered\tnative/App/Home/Row.swift\tno #Preview shows Holder",
    ])
    (home / "Row.swift").write_text(row.replace(".padding(8)", ".padding(12)"))
    got = plan(root, "--base", "main", "native/App/Home/Row.swift")
    check("the row's own padding is still covered", [l for l in got if not l.startswith("render")], [
        "covered\tnative/App/Home/Row.swift",
    ])

sys.exit(failed)
