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
- Every span is in the service of its kind (stories 1958–1963 changed this from one `pipeline` service): see
  "Read at a glance" below.

## What a span carries
- The step's name, its start and end, and whether it failed (a non-zero exit is an error).
- Attributes: the bead, the step, the lane, the machine, the exit code, the attempt number (1 unless set), and where
  known the simulator, the device, the kind of install and the commit.
- Never prompts, diffs, file contents or command lines.
- Each attribute is sent as its own type: a number as a number, a yes/no as a yes/no, the rest as text, so the
  collector never refuses a report for one malformed value (bead context-grabber-72ql: a lid-closed sleep's yes/no went
  as a malformed number and the collector refused every run that had one).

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
  otherwise; the next report's sweep sends it once it ends. The CI step ends when the PR merges, so its span shows the time from
  checks passing to the merge. A branch with no bead is reported under a trace named for the branch.
- **The report outlives the branch's checkout (story 1978, bead context-grabber-r7pk).** Until 2026-12-14 no report
  sent after a merge had ever arrived: the lane returned its pool slot right after merging, and returning a slot stops
  every program still working in it, the waiting report included. The report now waits outside the branch's checkout
  and apart from the lane's programs, so neither returning the slot nor the lane ending stops it, and it rebuilds
  the week page itself once the run is sent.
- **Every report sweeps (story 1986).** After its own branch, each report also sends every run that ended in the last
  two days, in every repo, and has not been sent (however long ago it started), oldest first, so a report that was stopped or failed is made up by the
  next. A branch with a newer run still going is left to that branch's own report.
- **Each report says what it did.** Every report writes, to a log on the Mac, when it started and from where, each
  state it saw the run in, what it sent (how many spans, which trace) or why it sent nothing, a failed send's error,
  and a stop by a signal, so a missing trace has an answer.
- **Once per run.** Running the merge check again starts no second report while one waits, and a run already
  reported is not sent again, even when two reports or sweeps reach it at the same moment. The bead's top span is sent once, even when two reports of its runs run together, with its branch's newest run and
  only once that run has completed, or has ended and its PR is merged or closed: from its first pipeline run's start
  to the end of that newest run, whatever order the runs are sent in. A completed run carries it even when its PR
  merges after the run ends. A failed or cancelled run whose PR is still open is sent without the top span, so the
  rerun that merges still ends the bead's trace (bead context-grabber-iccs).
- **Names and numbers only.** Spans carry the step, round, agent, model, token counts, tool calls, exit and the run
  id; never the intent, findings, prompts or diffs.
- **The gate's own checkouts find the collector**, through the repo's main checkout, so the host tests and builds the
  pipeline's test step runs send their spans too when a bead is found.
- **The merge and the install.** The run's merge is a moment in its trace. An install is its own trace (story 1962,
  below), with a span per PR merged since that device's previous install, linked to each PR's trace, so lead time to
  the device reads in the same viewer while a PR's trace ends at its merge.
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

## Read at a glance (stories 1958–1963, bead context-grabber-19i4)

Igor, 2026-12-13, after a design review of the real viewer (`~/tmp/agent/notes/analytics-ux/design.md`): about 31 of
PR #1779's 214 minutes were work, and the other 183 were waiting, drawn in the same blue as work. The viewer colours
by service and nothing else, so the kinds of time are services.

- **Services by kind.** `pipeline`: the PR, its run, steps and rounds. `codex`, `claude`: an agent call and its
  model calls and commands. `check`: a step's command (`just test`, lint, push) and each check, lane and build job.
  `wait`: a gate, the wait for the merge, and a queue for a lane, slot or simulator. `idle`: nobody working, the Mac
  asleep or an agent silent. `device`: installs. A search on service `pipeline` still finds every PR.
- **The verdict is the run's name**, PR number first: "#1779 say the card stack drill aloud · 3h34 = 31m work + 1h54
  merge wait + 56m idle + 10m gates". The title drops its conventional prefix ("feat(native):") and "(story N)". The
  top span is "#1779 <title>". Names carry their meaning in their first 25 characters: "round 2: fix 5, 9 open",
  "gate: fix 5 of 7 (agent)", "gate: declined 8, go on", "merge wait 1h54 (18m at gate)", "codex failed 13m →
  claude", "claude test: 0 findings", "just test: 87 checks".
- **One leaf, one thing, with its numbers.** Inside an agent call: one `chat <model> #<n>` span per model call with
  its tokens (input, output, cache read, reasoning), and one `execute_tool <tool>: <program>` span per command with
  its exit code, red only when the command failed. Each check `just test` runs is its own span under it, named for
  the check, with its exit code, sent as it runs.
- **Waits and idle say why.** A gate says the decision it waited for, the findings it showed and who answered. The
  wait for the merge says there is no CI. A stretch of a minute or more with no agent output is idle, never model
  time: "Mac asleep 42m (lid closed)" when the Mac's power log shows it asleep (a maintenance blink with the lid shut
  is still asleep; a sleep ends at a full wake), else "codex silent 9m".
- **Queue time is its own span** before a lane, slot or simulator job: "queue: host slot", "queue: build lane".
- **Installs are their own trace**, in service `device`, one per attempt (stories 1980-1982 below). A PR's trace ends
  at its merge.
- **Red means failed.** A step or run that failed is an error; an agent call that failed and was covered by its
  fallback is not ("fallback=yes" says it). An agent call's `active_ms` is the gate's own figure, and `idle_ms` the
  rest of its wall time.
- **Tags for searching and for other tools.** Every span has a `kind` (pr, run, step, round, agent, work, check,
  gate, merge-wait, queue, idle, merge, install) and the pipeline `step` it belongs to, beside the OpenTelemetry names:
  `cicd.pipeline.*`, `cicd.worker.name`, `vcs.ref.head.name`, `gen_ai.operation.name`, `gen_ai.request.model`,
  `gen_ai.usage.*`, `gen_ai.tool.name`, `wait.for`, `wait.reason`, `wait.answered_by`, `idle.cause`.
- **Under 5 seconds is not a row (story 1966, bead context-grabber-j29i; Igor 2026-12-13, reviewing #1788's trace).**
  A step, build, lane or slot job, command, model call or tool call that passed in under 5 seconds is not its own span:
  its parent counts it (`short_children`). Short neighbours that together last 5 seconds or more become one "N quick
  steps: …" span. Folding keeps the rows needed to explain any stretch over 15 seconds, including when calls
  overlap and at the end of a parent span. Failed calls and calls without a confirmed outcome stay visible.
  A queue gets a row once the wait reaches 5 seconds.
  A shell command whose result came back with no exit code recorded (the agent's transcript cut it short) passed when
  its agent call succeeded; one with no result at all stays a row.
- **Checks nest where they ran.** In the gate, each check of `just test`, swift-format and SwiftLint included, sits
  under the report's "just test" span; in a lane's own `just test` (`--full` too), under one "just test" span of its
  own that opens before the lint and closes after the last check (bead context-grabber-n0rd). None lands on the bead's
  top span, and there is never a second "just test" inside the first. Parents with live children or their counts stay visible
  even when they finish quickly. A check's own fixtures (fake lanes, fake deploys) never reach the real store.
- **No stray spans.** A test's own jobs never reach the real store; no span ends before it starts; codex's model is
  named. Runs the first, unversioned report sent are not resent (their spans wait for a purge on Larry's side).

## Installs Igor can read (stories 1980-1982, bead context-grabber-bt1g)

Igor, 2026-12-14, approving the deploy-UX review (`~/tmp/agent/notes/deploy-ux-2026-12-14/review.md`): an install
trace said one true thing, but "is my fix on my phone", "what is on my iPad", "how long from merge to my phone" and
"which installs failed" could not be answered from the viewer, and two answers it seemed to give were wrong.

- **One trace per attempt.** Each attempt to put a commit on a device, or to offer it over the air, is its own trace,
  so installing the same commit twice is two traces, never one with every row doubled. It lasts from the deploy's
  start until the device had the build (or the attempt gave up, or the check of the device's session ended).
- **The name says what, where and how fresh**, outcome first when it wasn't a plain install, device first so the
  list's narrow column still tells rows apart: "phone Grabber a85d6ae3 · #1799 · 10m after merge"; "phone Grabber
  245f1899 · 13 PRs #1782–#1794 · oldest waited 7h00"; "offered ipad Grabber a85d6ae3 · 2 PRs · not installed";
  "FAILED phone Grabber a85d6ae3 · device locked"; "OFFER FAILED ipad Grabber dc6e5ebe · device not reachable";
  "UNCONFIRMED phone Grabber a85d6ae3 · #1799 · 10m after merge · no session 2m after install".
- **An offer is not an install.** A build posted for the iPad to install over the air is an offer: it has its own
  name, no per-PR rows, and never counts as the device's previous install, so the next real install still lists
  every PR since the last one the device actually took.
- **A failure is red, never nothing.** A deploy that fails (the build, a locked device or Mac, no Apple account in
  Xcode, a device not in the profile or not reachable, a failed install or one that never finished) and an offer whose upload fails are each a
  red trace with one fixed word for why. An install the device's session hasn't confirmed by the end of the check is
  UNCONFIRMED; one whose session names another build is MISMATCH.
- **Inside, drawn to scale:** one row per PR it brought, named for that PR's wait ("#1799 · merged 10m before"), then
  the attempt's own parts: the build, the install, and "app reported a85d6ae3 (MATCH)" when the device's next
  session names the build (or "no session yet").
- **Tags, the same on every row:** the app, the device, the commit in full and in its 9-character short form, the
  app's version and build number, install or offer, how it was installed, the outcome, the error's word, the launch
  (launched, locked, failed); per PR its number, title, merge time and seconds from merge to device; on the top the
  longest wait. No bead, step or attempt tag on an install.
- **Links lead to the right run.** Each PR row links to that PR's own run (so a bead with two PRs opens the one
  named), and the top span carries no anonymous links. The merge moment in a PR's trace carries its merge commit,
  long and short, so a search on the commit finds the merge and its installs together, and a link to the search for
  that PR's installs.
- **Every attempt is kept on the Mac, with its evidence (story 1982).** Beside the deploys ledger, one line per
  device per attempt: the outcome, the error's word, whether the app launched or the device refused it locked, the
  build check's verdict, and the log pull's error when it failed. That is the evidence for "installed, but the phone
  never said so" (no phone session pulled since 2026-12-11).
- **Nothing a test made.** A commit the repository doesn't have is never sent, and every check that records fake
  installs runs with the collector off.

## Acceptance
- Two steps for one bead, one on the Mac and one on another machine, land in one trace.
- A step run inside another is its child.
- A step's exit code and output are unchanged by the wrapper, with the collector up, down or slow; a slow collector
  adds at most about 2 seconds.
- Nothing is sent when no bead is named or found.
- After a merge, its bead's trace holds the run's steps, rounds, agent turns and parked spells, each once, timed as
  the gate ran them; a branch with no bead gets a trace named for the branch.
- Returning the pool slot right after the merge doesn't stop the report; a run whose report was stopped is sent by
  the next report's sweep, once; the report log says what each report did.
- A step in a branch's slot or in the gate's checkout lands in the branch's bead's trace with no bead named.
- Work, waiting and idle draw in different colours; the run's name is its verdict; every leaf is one model call, one
  command, one check or one wait with its cause; an install is its own trace linked to its PRs (stories 1958-1963).
- An install lands in its own trace, with a span for each PR it brought to the device, tagged and linked to that PR's
  run; installing the same commit again makes a second trace.
- An offer is named "offered …", has no PR rows and doesn't reset the device's previous install; a failed deploy or
  offer is a red trace with one word for why; an unconfirmed install says so.
- An install's trace lasts from the deploy's start to its end, with build, install and app-reported rows, and is
  tagged with the app, the full and short commit, version, build, outcome and minutes from merge to device.
- A reported run has no gap over about 15 seconds unexplained inside a step, round or agent turn, and each span's
  name says what it was; a backfill sends every repo's runs once.
