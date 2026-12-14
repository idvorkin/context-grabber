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
    (app / "Home/Split.swift").write_text("import SwiftUI\n\nstruct Split: View {\n  var body: some View { Text(\"s\") }\n}\n")
    (app / "Home/Split+Preview.swift").write_text("#if DEBUG\n  import SwiftUI\n  #Preview(\"Split\") { Split() }\n#endif\n")
    (app / "Home/Model.swift").write_text("struct Model { var n = 0 }\n")
    (app / "Previews/AppPreviews.swift").write_text("#if DEBUG\n  import SwiftUI\n  #Preview(\"A\") { Text(\"a\") }\n  #Preview(\"B\") { Text(\"b\") }\n#endif\n")
    (app / "Previews/Fixtures.swift").write_text("#if DEBUG\n  enum Fixtures {}\n#endif\n")
    (root / "native/ContextCore").mkdir(parents=True)
    (root / "native/ContextCore/Thing.swift").write_text("struct Thing: View {}\n")

    # With no base, the whole file is the change: the tile's identifier is what a UI test reads.
    check("no base: the whole file, so an identifier sends it to the simulator", plan(root, "native/App/Home/Tile.swift"), [
        "render\tnative/App/Home/Tile.swift\t0\tLight",
        "render\tnative/App/Home/Tile.swift\t1\t",
        "uncovered\tnative/App/Home/Tile.swift\ta changed line shows what a UI test reads: "
        '.accessibilityIdentifier("tile")',
    ])
    check("a view with no preview is uncovered, named", plan(root, "native/App/Home/Bare.swift"), [
        "uncovered\tnative/App/Home/Bare.swift\tno #Preview in it or in Bare+Preview.swift",
    ])
    check("a view's previews in its +Preview sibling count", plan(root, "native/App/Home/Split.swift"), [
        "render\tnative/App/Home/Split+Preview.swift\t0\tSplit",
        "covered\tnative/App/Home/Split.swift",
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
        "covered\tnative/App/Home/Split.swift",
        "covered\tnative/App/Home/Split+Preview.swift",
    ])

    # Against a base, only the changed lines count.
    git(root, "init", "-q", "-b", "main")
    git(root, "add", "-A")
    git(root, "commit", "-q", "-m", "base")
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
    tile.write_text(VIEW.replace("  var body", "  // the tile's look\n  var body"))
    check("a comment alone is covered", plan(root, "--base", "main", "native/App/Home/Tile.swift"), [
        "render\tnative/App/Home/Tile.swift\t0\tLight",
        "render\tnative/App/Home/Tile.swift\t1\t",
        "covered\tnative/App/Home/Tile.swift",
    ])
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
    git(root, "reset", "-q", "--hard", "main")
    (app / "Home/New.swift").write_text("import SwiftUI\n\nstruct New: View {\n  var body: some View { Button(\"n\") {} }\n}\n"
                                        "#if DEBUG\n  #Preview { New() }\n#endif\n")
    check("a new file is all change", plan(root, "--base", "main", "native/App/Home/New.swift"), [
        "render\tnative/App/Home/New.swift\t0\t",
        'uncovered\tnative/App/Home/New.swift\ta changed line shows a gesture or control: var body: some View { Button("n") {} }',
    ])

sys.exit(failed)
