# The pipeline week: where a week of PRs went, on one page

Igor, 2026-12-13 (bead context-grabber-t2ea; stories 1964, 1965). The trace viewer explains why one PR took three
hours. A static page built from the gate's records shows where time went across the week's PRs and whether the
pipeline is getting faster. A Cockpit tile can use the page's headline numbers.
The design review's mock of a weekly roll-up is the model.

## Goals

- One page Igor can open on the laptop or the phone, covering the rolling seven days before it was built across
  every repo the gate serves on this Mac:
  - a one-sentence verdict: what a typical PR took and how much of it was work;
  - four headline numbers: median start to merge compared with the previous week, median work, the cutoff for the
    slowest tenth, and how many Codex calls failed out of all Codex calls started during the week;
  - the median merge to phone over the week, with a link to [On my devices](2026-12-14-on-my-devices-design.md),
    which owns how it is measured;
  - where the hours went, as one bar: agents working, checks and commands, parked at a gate, waiting for the merge,
    and stalled (the agent's clock running while it did nothing, mostly the Mac asleep);
  - a 14-day trend of median start to merge against median work in 24-hour windows, leaving out windows with fewer
    than five merges;
  - up to ten slowest PRs, each with a split bar, its biggest part named, its review rounds, and a link to its trace;
  - merge counts and median start to merge by repo;
  - what the page cannot see (other Macs, lanes, simulators, installs).
- A small JSON file with the headline numbers (the median merge to phone included) beside the page, for a Cockpit tile.
- They refresh in the background after the run report. If the wait for a run ends before its PR merges, the refresh
  covers the merges recorded so far. Both files can also be rebuilt by hand.

## Definitions (from the gate's records)

- A PR counts once its pipeline run has completed and its PR has merged. Start to merge is measured from the start
  of the run to the end of its CI step.
- Agents working is the gate's recorded active time, capped at the call's elapsed time. The remaining time counts
  as stalled, so a recorded zero makes the entire call stalled. If the gate recorded no active time value, all
  elapsed time counts as work.
- Parked at a gate is the wait after a round until the next round starts or the step ends, outside the CI step.
  A step rerun from its start does not count as time parked at a gate.
- Waiting for merge is the time spent in the CI step, which waits for someone to merge on this gate.
- Checks and commands are the rest of the time measured in the run's steps.
- Work is agents working plus checks and commands. The PR timings and time breakdown use merged runs. The Codex
  failure count also includes calls from runs that have yet to merge or ended without a merge.

## Non-goals
- Live data, other Macs' runs, or anything only the trace store knows.

## Where it lives

- The files are available locally as soon as they are built. Publishing copies both to the Cockpit's analytics data.
  Serving the files and reading the JSON from a tile are handled by the Cockpit.

## Acceptance

- The medians, the slowest tenth, the hours by kind, the Codex failures and the trend match the run records. The
  slowest PR appears first and links to its trace. A PR merged eight days ago is outside the weekly totals.
- The JSON holds the same headline numbers as the page.
