# Keep the Mac awake while work runs

Igor, 2026-12-13 (bead context-grabber-1rit; stories 1956, 1957). In one week 28 of 113 pipeline hours were "stalled"
inside agent calls, and the largest stalls were the Mac asleep: `pmset -g log` showed Clamshell Sleep 98 seconds into
PR #1779's run, and the Mac cycling in and out of sleep through others. The agents' clocks keep running while the Mac
sleeps, so a review that needed ten minutes took an hour.

## Goals
- While any pipeline run is at work, in any repo the gate serves, the Mac does not go to sleep on its own. At work
  means a step is running (review, test, document and the rest), or the run was parked on a decision less than half an
  hour ago. A run that only waits for someone to merge its PR, which can last days, or one left parked for longer,
  does not hold the Mac.
- While a build lane or host slot job waits or runs, the same.
- When the work ends, the Mac sleeps as it normally would. Nothing is left holding it awake.

## Non-goals
- Keeping the display on.
- Overriding a closed lid. macOS sleeps a closed laptop with no external display whatever an app asks; only an
  administrator's system setting (`pmset disablesleep`) changes that, and that is Igor's call, not this feature's.

## Behaviour
- A small watcher, started at login, checks every half minute whether the gate has a run at work. While one is, it
  holds the system's "don't sleep" request (no idle sleep; no system sleep while on power); when none is, it lets go.
  Each hold and release is a line in a log, with the time and how many runs were at work.
- If the watcher itself stops, its request ends with it: it never leaves the Mac awake behind it.
- A lane or slot job holds the same request from the moment it asks for a lane until it ends, however it ends.
- Installing and removing the watcher are one command each, run from the main checkout.

## Acceptance
- A run starts: within a poll the Mac is held awake; the run ends: within a poll it is let go; the log says both.
- A run parked a day ago, or one only waiting for its merge, holds nothing; one parked a moment ago still holds.
- The watcher killed outright: the hold ends.
- A lane or slot job: held while it waits and runs, let go when it ends.
- A closed lid on battery still sleeps (stated, not fought).
