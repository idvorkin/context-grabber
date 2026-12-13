# Pipeline speedups: less review on words, no second test pass, a hard round cap

Igor, 2026-12-13, choosing from the pipeline timing study (bead context-grabber-l722; the evidence is in the lead's
notes, `~/tmp/agent/notes/pipeline-speed/findings.md`). Stories 1944–1946.

## Why
- In six recent runs, review rounds on documents' wording, and the test step's second turn after `just test` (an AI
  turn told to "gather live evidence" it may not gather), took most of a run's time. `just test` itself is about
  205 s.
- A pin bump with its story line took three review rounds (1,002 s) and a 330 s test turn that came back
  "inconclusive", which then needed an approved exception, though the build turn had already run the host checks,
  the Mac build and the UI test class.
- Of 134 review findings in 60 runs, 38 were raised in round 2 or later about the fix itself, and 77 were warnings.

## Goals
- A change that is only documents and/or a package version bump gets one review round, and only an error holds it.
- The test step's AI turn doesn't repeat what `just test` and the build turn already showed: it answers "go" and
  lists what only the simulator or the phone can show.
- No review goes past its third pass: what the third pass raises becomes a bead, and the review is approved.

## Non-goals
- Choosing which host checks `just test` runs (a separate change, the selective `just test`).
- Changing what review looks for in code, or how the build turn verifies a change live.
- Skipping review or `just test` for any change.

## Words
- A **review round** is one review pass. Round 1 is the first review of the branch; each fix the driver asks for is
  followed by another pass, round 2, then round 3.
- A **docs-or-pin change** is one whose every changed file is a Markdown document, or the app's project spec where
  only a package's version line changed. Whether that version exists is something review checks, not part of what
  makes a change docs-or-pin.
- **Live evidence** is what the build turn saw on the simulator or the phone (the rung, what ran, what it showed and
  the commit it ran on), written into the run's intent, which is the only place the test step can read it. What the
  Mac app showed is context, not live evidence. Evidence covers the current behaviour only while no later commit,
  a review fix included, has changed the app's or its core library's code.

## A. Lighter review for a docs-or-pin change
- Review reads a docs-or-pin change for errors: something wrong (a false statement about what the app does, a broken
  link, a story ID taken by hand, a version that doesn't exist), not wording it would phrase differently.
- Round 1's errors are fixed in one fix turn. Round 1's warnings and info, and anything round 2 raises, are filed as
  beads and the review is approved. A docs-or-pin change never gets a third pass.
- A change that also touches code, scripts or configuration is reviewed as before.

## B. The test step's turn returns "go" when there's nothing more it can show
- When `just test` passed in the run and either the change has no code the host tests can exercise (documents, a
  version bump, configuration the host tests don't read, app code only the simulator or the phone can run), or the
  intent records live evidence that covers the current behaviour, the test step does no further runs: it reads the
  diff and returns "go". Its summary says which checks the build turn already ran; only what is still to see is
  listed, each as "to verify live", untested, with a reason naming the simulator or the phone that can show it and
  nothing copied from the intent (no links, no paths). There is always at least one such item; for a docs-only
  change it is reading the rendered document.
- It never returns "inconclusive" or "no-surface" only because it may not use the simulator: both of those stop the
  run for a person. A docs-only change returns "go" here, not "no-surface".
- Any other change gets the focused host check for what it changed (the core library's tests for its code, a
  script's own check for a script), and then the usual verdict.
- A failed `just test`, or a host check the turn runs that fails, is "no-go" as before.

## D. A hard cap of two fix rounds
- Round 1's errors and warnings are fixed together; round 2's errors only, and its info findings are decided in one
  pass. Whatever round 3 raises, of any severity, is filed as a bead naming the run, and the review is approved
  without another fix.
- The cap covers ordinary findings. A fix that the gate refuses because it touched a protected file still stops for
  Igor's decision.
- The driver keeps this cap whatever the tool allows. Where the installed tool can count fix rounds itself, it is set
  to stop at two, so a third fix round can't start by accident.

## Acceptance criteria
- A docs-or-pin change's run shows at most one review fix turn, and only for errors; its warnings are beads.
- A docs-only run's test step ends "go" with its "to verify live" list, never parked for an exception.
- No run shows a third review fix turn; a round 3 finding is a bead.
