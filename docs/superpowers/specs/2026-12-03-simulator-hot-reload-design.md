# Hot reload in the simulator

**Why:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025, relayed by Larry; bead context-grabber-8eyz). An agent that
changes a screen waits about 15 seconds for each look at it. With hot reload the running app redraws about two seconds
after the file is saved.

## Goals

- One command starts the app in the simulator ready for hot reload; another ends it and leaves nothing running.
- A wait command says what became of the edits: on screen, doesn't compile (file, line, error), needs a rebuild, or not
  yet. It never says "reloaded" before the app has drawn again.
- Nothing of it reaches a phone, an iPad, /builds or TestFlight, and a check proves that for each such build.

## Not goals

- Replacing a clean build and the tests before a merge. A hot-reloaded screen is for looking.
- Devices, the Mac app, the watch, and the shared packages (BugKit, Think a Card).
- Keeping a screen's place: a reload starts the screen over, so a sheet closes and what was typed in it is gone. The
  app's own data stays.

## What reloads

Tried on the app's own code, judged by the screen:

| Edit | Result |
|---|---|
| a color, a size, a value | reloads |
| a new modifier, a new view, a private view | reloads |
| a new `@State`, a new property on a view, passed in by its caller in the same file | reloads |
| a function or a constant in ContextCore | reloads |
| a property added to a class, or to a ContextCore struct | refused, "needs a rebuild" |
| a new file | refused, "needs a rebuild" |
| enum cases, generics, signatures used from other files | not tried |

## Acceptance

Stories 1905–1909 in [building and testing](../../stories/11-building-and-testing.md).

## Measured (2026-12-03, iPhone 17 simulator, M5 Pro, a tile's color on the home screen)

From the save until a screenshot shows the new color, a screenshot taking 0.5 s:

| | Runs | Median | Range |
|---|---|---|---|
| Hot reload | 8 | 1.95 s | 1.76–1.98 s |
| Incremental build, install, launch | 6 | 15.2 s | 14.5–16.7 s |
