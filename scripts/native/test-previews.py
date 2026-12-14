#!/usr/bin/env python3
"""Stories 1967, 1968 (bead context-grabber-iugn): scripts/native/previews.py's plan, on throwaway files and a throwaway
git repository: which previews a changed view renders, and which views need no simulator."""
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

sys.exit(failed)
