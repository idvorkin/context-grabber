# Selective `just test`: only the host checks a change needs

Igor, 2026-12-13, the fourth of his pipeline speedups (bead context-grabber-cbwk; the other three are in
[Pipeline speedups](2026-12-13-pipeline-speedups-design.md)). Story 1951.

## Why
- The gate's test step runs `just test`: 52 host checks in about 205 to 260 s however small the change. A story line
  waits on the UI test wrapper's own check, the ladder's map and hot reload's check, which test build scripts, not the
  app or its documents.

## Goals
- `just test` runs the checks the branch's change can affect, and every check when it can't tell.
- It never skips silently: it says which files it saw, which rule each met, which checks it runs and which it leaves out.
- One switch runs everything, for a person or the pipeline.

## Non-goals
- Choosing UI test classes or simulator rungs (the ladder does that).
- Changing what any check tests, or the ladder's, the nightly ladder's or pre-merge's own checks.

## What counts as the change
- Every file that differs from where the branch left main: its commits, edits not yet committed, and new files not yet
  added; both names of a renamed file.

## The map
| What changed | What runs |
|---|---|
| Stories, other documents, any Markdown | the story checks (IDs, commit links, the tests a Status names); the testing guide also gets its list check |
| ContextCore | lint, ContextCore's tests, the iOS cross-build, the story checks, and the checks that read ContextCore's sources (the Linux and wasm import checks, the board test listing, the goldens, the recorded sessions, the test summary) |
| The app, the UI tests, the widgets, the share extension, the watch, the Mac app, the board lab | lint, ContextCore's tests, the iOS cross-build, the story checks, and the checks that read the app's sources (the tile art, the ladder's map, the mic and simulator-needs lists, preview rendering, the testing guide's lists) |
| The breathing clips | the clip check |
| Scripts, the task runner, the gate's config, the project spec, the Info.plist, the lint configs, anything else | everything |

- One file that needs everything means everything.
- No change at all (main itself), or a merge base that can't be found, means everything.
- `just test --full` means everything. The ladder's host rung and the nightly ladder already run everything.
- A check the map names that the host-check list no longer has means everything, said so.

## Acceptance criteria
- A story-only change runs the three story checks and no lint, and prints each file's rule and the checks left out.
- A ContextCore change runs lint, its tests, the iOS cross-build and the story checks.
- A change under scripts, the justfile or the gate's config, or a path no rule covers, runs everything and names the
  file that made it.
- `just test --full` runs everything.
- The map has its own host check, which fails if the map names a check the host-check list doesn't have.
