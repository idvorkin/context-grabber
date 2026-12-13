# The pipeline week: where a week of PRs went, on one page

Igor, 2026-12-13 (bead context-grabber-t2ea; stories 1964, 1965). The trace viewer answers "why did this PR take three
hours", but not "where does time go across all PRs this week" or "is the pipeline getting faster": it has no sums
across traces. A static page built from the gate's own records answers both, and a Cockpit tile shows its headline.
The design review's mock (`~/tmp/agent/notes/analytics-ux/20-mock-weekly-rollup.png`) is the model.

## Goals
- One page Igor can open on the laptop or the phone that says, for the last seven days of merged PRs, in every repo
  the gate serves on this Mac:
  - a one-sentence verdict: what a typical PR took and how much of it was work;
  - four headline numbers: median start to merge, median work, the slowest tenth, and codex calls that failed (each
    falls back to Claude);
  - where the hours went, as one bar: agents working, checks and commands, parked at a gate, waiting for the merge,
    and stalled (the agent's clock running while it did nothing, mostly the Mac asleep);
  - a 14-day trend of median start to merge against median work, by day (days with fewer than five merges left out);
  - the slowest PRs, each with a split bar, its biggest part named, its review rounds, and a link to its trace;
  - medians by repo;
  - what the page cannot see (other Macs, lanes, simulators, installs).
- A small JSON file with the headline numbers beside the page, for a Cockpit tile.
- Both are rebuilt after every merge (the report that runs after `just pre-merge`) and can be rebuilt by hand.

## Definitions (from the gate's records)
- A PR is a pipeline run that ended with its PR merged; its start is the run's start, its merge the end of the CI step.
- Agents working: the gate's own active time for each agent call. Stalled: each call's wall time minus that.
- Parked at a gate: from a round's end to the next round's start, or to the step's end, outside the CI step.
- Waiting for merge: the CI step (this gate has no CI, so it waits for someone to merge).
- Checks and commands: the rest of the run's steps.
- Work: agents working plus checks and commands. Medians throughout, since one PR can take a day.

## Non-goals
- Live data, other Macs' runs, or anything only the trace store knows.

## Where it lives
- The page and the JSON are written on this Mac and copied to the Cockpit's data folder (`analytics/`), from where the
  Cockpit serves them and Larry's tile reads the JSON. Until the Cockpit serves that folder, the files are on this Mac.

## Acceptance
- From a fixture of runs: the medians, the slowest tenth, the hours by kind, the codex failures and the trend match
  what the runs say; the slowest PR is first, with a working trace link; a PR merged eight days ago is not in the week.
- The JSON holds the same headline numbers as the page.
- A run not merged, or still running, is not counted.
