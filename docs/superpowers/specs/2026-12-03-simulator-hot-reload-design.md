# Hot reload in the simulator

**Why:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025, relayed by Larry; bead context-grabber-8eyz). An agent that
changes a screen waits about 15 seconds for each look at it. With hot reload the running app redraws about two seconds
after the file is saved.

## Goals

- One command starts the app in the simulator ready for hot reload. Another ends it, at any point from its first second:
  the app has ended, the normal app is back, and the simulator's data is as it was. When that can't be done it says what
  is left and fails. A second start in one checkout is refused.
- A wait command says what became of the edits: on screen, doesn't compile (file, line, error), needs a rebuild, or not
  yet. It never says "reloaded" before the redrawn screen is displayed, and each file's answer is for its own last save.
- Nothing of it reaches a phone, an iPad, /builds or TestFlight. Each such build is checked before the first install,
  export, copy or upload, and one that can't be checked goes no further.
- No account credential from a build reaches a log or the screen.

## Not goals

- Replacing a clean build and the tests before a merge. A hot-reloaded screen is for looking.
- Devices, the Mac app, the watch, and code the app takes from other repositories.
- Keeping a screen's place: a reload starts the screen over, so a sheet closes and what was typed in it is gone. The
  app's own data stays.

## What reloads

Tried on the app's own code, judged by the screen:

| Edit | Result |
|---|---|
| a color, a size, a value | reloads |
| a new modifier, a new view, a private view | reloads |
| new state in a view, or a new value passed to it by its caller in the same file | reloads |
| a function or a constant in the app's shared, non-screen code | reloads |
| stored data added to a shared type | refused, "needs a rebuild" |
| a new or removed file | refused, "needs a rebuild" |
| an enum case added, a new generic function | reloads |
| a shared function's signature changed with its caller in another file | tried once: reported as not compiling (the compiler gave up type-checking the caller's expression), not reloaded |

Once an edit is refused for changed stored data, every later edit is refused until a rebuild.

## Acceptance

Stories 1905–1909, 1925 and 1926 in [building and testing](../../stories/11-building-and-testing.md).

## Measured (the first version, 2026-12-03, iPhone 17 simulator, M5 Pro, a tile's color on the home screen)

From the save until a screenshot shows the new color, a screenshot taking 0.5 s:

| | Runs | Median | Range |
|---|---|---|---|
| Hot reload | 8 | 1.95 s | 1.76–1.98 s |
| Incremental build, install, launch | 6 | 15.2 s | 14.5–16.7 s |

Again with the wait for the display (2026-12-04, iPhone 17 simulator), from the save until the wait returned with the
new screen already showing: 8 runs, median 1.93 s, 1.72–2.49 s.

A second session in a checkout reloads files as well as the first: the compile commands of a full build are kept, and
a full build is made again when the build settings, Xcode, the project, the list of source files or the way the shared
code is split into modules change.
