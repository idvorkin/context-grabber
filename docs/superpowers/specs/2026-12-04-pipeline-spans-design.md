# Pipeline spans: watch a feature go from request to the phone

From Igor via Larry (2026-12-04, 07:04). The design is Larry's. Bead context-grabber-30h7. Stories 1927–1929 and 1914 (split from 1928, bead context-grabber-u74d); 1947–1950 (bead context-grabber-vlnk,
Igor 2026-12-13: "yes, both").

## Goals
- Igor opens one trace per bead in the trace viewer and sees that feature's steps as timed spans: the worker's start
  and finish, each review round, the builds, the host tests, the simulator tests, the Linux and wasm rungs, the merge
  checks and merge, and the installs.
- Steps run inside another step show nested under it.
- The Mac's lanes and Larry's Linux machine put their steps in the same trace with nothing passed between them.

## Non-goals
- Metrics, logs, dashboards, or tracing the app itself (that is the app's own tracing).
- Timing anything when no bead is named.

## The trace a bead gets
- One trace per bead. Its id comes from the bead id alone, so any machine that knows the bead finds the same trace:
  the SHA-256 of the bead id's exact characters (no trailing newline), in hex, the first 32 characters.
- The bead's own top span has an id also made from the bead alone: the SHA-256 of the bead id followed by `:root`,
  in hex, the first 16 characters. It spans from the worker's start to its finish.
- A step names its parent through an environment setting holding the parent span's id. A step run with none is a
  child of the bead's top span. A wrapped step names itself as the parent of everything it runs, so steps nest.
- Every span is under the service name `pipeline`.

## What a span carries
- The step's name, its start and end, and whether it failed (a non-zero exit is an error).
- Attributes: the bead, the step, the lane, the machine, the exit code, the attempt number (1 unless set), and where
  known the simulator, the device, the kind of install and the commit.
- Never prompts, diffs, file contents or command lines.

## What a wrapped step does
- With no bead named, or no collector set, the step runs exactly as it would unwrapped, and nothing is sent.
- With both, the step runs with its output untouched, then one span is sent. The step's exit code is the wrapper's.
- Sending waits at most about 2 seconds. A collector that is down, slow or refusing never fails the step, delays it
  past that, or prints anything.
- Stopping the step (Ctrl-C, a lane's kill) stops the command, and the wrapper exits as the command did, even when
  the stop comes as the step is starting, before the command is running.

## The collector's address
- It is never in the repo, which is public. It comes from a private, never-committed file on each machine (the main
  checkout's copy serves every pool slot), or from an environment setting that overrides it.
- It is separate from the app's own tracing: setting one never changes where the app sends its traces.

## Which steps send spans
- Without anyone changing how they work: every Xcode build and UI test run, each job in a build lane or host slot,
  the host tests, the simulator smoke, the merge check, the network install, the over-the-air build, and each install
  the deploy ledger records.
- From Larry's VM, by his own emitter: the Linux rung and the wasm build and test, when the request for that check
  carries the bead. This repo does not wrap them, so they are never sent twice.
- By the worker: its start and finish, each review round, and the merge, through the same wrapper.

## Where a PR's minutes went (stories 1947–1950)

Nothing reached the trace store from 2026-12-10 10:41 on: the bead was only ever named by hand, and the lanes
stopped naming it. The pipeline's own steps never sent anything, because the gate runs without a bead and its
checkouts could not find the collector. Igor wants every merged PR's minutes in the trace viewer without anyone
remembering to name a bead.

- **The bead is found, not typed.** A step run with no bead named looks for one: the bead the branch name ends with
  (when the bead tracker knows it), else the first bead the pipeline run's intent names. On main, on a detached
  checkout with no pipeline run, or on a branch with neither, nothing is sent, as before.
- **The pipeline reports itself.** When the merge check runs, it starts a report that waits (in the background, at
  most an hour) for that branch's pipeline run to end, then sends the run as spans in the bead's trace, under the
  bead's top span: the run, each step (intent, rebase, review, test, document, lint, push, PR, CI), each round of a
  step, each agent turn in a round (review, review fix, the test turn, document, PR), the part of a step before its
  first agent turn (the test command), and each spell the run sat parked between a round's end and the next round's
  start or the step's end (waiting on a decision; a step the gate reran from its start, as after a rebase, was not
  parked, and its earlier rounds stay inside its span). A run still going after the hour is not sent, partial or
  otherwise; the next merge check reports it once it ends. The CI step ends when the PR merges, so its span shows the time from
  checks passing to the merge. A branch with no bead is reported under a trace named for the branch.
- **Once per run.** Running the merge check again starts no second report while one waits, and a run already
  reported is not sent again. The bead's top span is sent once, from its first pipeline run's start to the end of the
  run reported.
- **Names and numbers only.** Spans carry the step, round, agent, model, token counts, tool calls, exit and the run
  id; never the intent, findings, prompts or diffs.
- **The gate's own checkouts find the collector**, through the repo's main checkout, so the host tests and builds the
  pipeline's test step runs send their spans too when a bead is found.
- **The merge and the install.** The run's merge is a moment in its trace. An install on a device, with no bead
  named, is a moment in the trace of every PR merged since that device's previous install, so a bead's trace runs from
  its first step to the device and lead time reads in the same viewer.
- **Down to about 15 seconds, named for what it was (stories 1952–1955, bead context-grabber-ctcr; Igor 2026-12-13,
  after the first traces were too coarse).** No gap over about 15 seconds inside a step goes unexplained, and the
  waterfall reads without clicking:
  - the run is named for its PR ("#1779 <title>"); the bead's top span for the bead and its PR;
  - a step for what it was ("review: 3 rounds", "test", "ci: waiting for the merge (no CI)"); the part before its first
    agent turn for its command ("test: just test (52 checks, 1 failed)"); CI's watch before its gate;
  - a round for its findings and fixes ("review round 2 (fix 3 findings, then 5 open)");
  - a parked spell for its gate, the findings it showed (ids and severities), the answer and who gave it ("parked:
    review gate, 4 findings (1 error, 3 warning) → fix 2, by agent");
  - an agent turn for its agent, purpose and outcome, with a fallback plain ("codex test → failed (exit), fell back to
    claude"; "claude test → 0 findings (fallback from codex)"), tagged with its model, tokens and findings;
  - inside a turn, each tool call from the agent's own transcript by the programs it ran, never their arguments
    ("exec: git diff, rg"; "Bash: just test"), and the model's time between them ("model"; "model, no activity" past
    five minutes);
  - a host slot's job for its check ("host slot: swift test"), after a "waiting for a host slot" span when it waited.
  Step, round, gate and agent stay tags for searching, with Larry's: bead, pr, branch, attempt, active_ms, parked_ms,
  model and tokens.
- **Backfill, every repo.** Every ended run the daemon still holds, in every repo it serves, is sent once: under its
  bead's trace when one is found in that repo, else a trace named "<repo>:<branch>". Running it again sends nothing
  twice.
- **Seeing it.** The trace viewer (Jaeger, Larry's VM, its tailnet door on port 8686) at `/trace/<trace id>`, and its
  search page for service `pipeline`.

## Acceptance
- Two steps for one bead, one on the Mac and one on another machine, land in one trace.
- A step run inside another is its child.
- A step's exit code and output are unchanged by the wrapper, with the collector up, down or slow; a slow collector
  adds at most about 2 seconds.
- Nothing is sent when no bead is named or found.
- After a merge, its bead's trace holds the run's steps, rounds, agent turns and parked spells, each once, timed as
  the gate ran them; a branch with no bead gets a trace named for the branch.
- A step in a branch's slot or in the gate's checkout lands in the branch's bead's trace with no bead named.
- An install with no bead named lands in the trace of each PR it brought to the device.
- A reported run has no gap over about 15 seconds unexplained inside a step, round or agent turn, and each span's
  name says what it was; a backfill sends every repo's runs once.
