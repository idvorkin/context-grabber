# Pipeline spans: watch a feature go from request to the phone

From Igor via Larry (2026-12-04, 07:04). The design is Larry's. Bead context-grabber-30h7. Stories 1927–1929 and 1914 (split from 1928, bead context-grabber-u74d).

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

## Acceptance
- Two steps for one bead, one on the Mac and one on another machine, land in one trace.
- A step run inside another is its child.
- A step's exit code and output are unchanged by the wrapper, with the collector up, down or slow; a slow collector
  adds at most about 2 seconds.
- Nothing is sent when no bead is named.
