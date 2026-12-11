# Each test group says what its simulator needs

Beads `context-grabber-w29m` (the ladder) and `context-grabber-c7wt` (everything else, the smoke by section, slim by
default). Rule: the ios-codev skill's "Run each test on the slimmest simulator it can pass on"
(Igor, 2026-11-30: "split tests for what it needs so that we can maintain minimum size"). Builds on story 1627, which
slims every lane's simulator with one keep-list.

## Summary

Today every build lane's simulator keeps the same five system services running (widgets, Siri, Health, iCloud,
Photos, plus the App Intents index), because some test somewhere needs each of them. Most tests need none of them.
Instead, each UI test group declares the services it needs, and a simulator runs only what the tests it is about to
run declared. A group that declares nothing runs on a fully slim simulator.

## Why

Memory, not time. Measured 2026-12-10 on lane 1's iPad Pro 11-inch (M5) simulator, idle a minute after each switch:
the kept services cost 1.7 GB per booted simulator (4.61 GB footprint with them on, 2.87 GB with them off, the same
both rounds), and 10.17 GB against 2.87 GB on a simulator that had been running tests with them on (some of that the processes the switch ended with them). Three quarters of the
simulator rung's time (the whiteboard's and the iPad's classes: 40.7 of 55 hours over 296 climbs, 2026-11-21 to 12-08)
is tests that need none of them. Earlier measurements showed slimming doesn't change how long a test takes.

## Goals

- Every UI test group that needs a system service says so in one committed list, with the reason.
- Each set of services is a committed simslim profile, so anyone can apply the same one by hand.
- The ladder runs each simulator with exactly the services its climb's groups declared: fully slim when none did.
- Switching between profiles costs seconds, not a reboot, when the simulator is already up.
- A new test that uses a service without declaring it fails the host rung.
- Every other way onto a simulator (the suites, the store walk, the nightly ladder, hot reload, the standalone smoke,
  the Health recipe and the contracts) also runs with only what it declared, and the smoke only what the sections it
  runs need.

## Non-goals

- Making runs faster.

## Behaviour

- **The needs list.** One line per test group: the profile it needs, the group (a UI test class, or a named set such
  as the smoke), and why. A group with no line needs nothing. A class that shows a service's sign but was reviewed as
  not needing it says so for that one service; the review covers no other service.
- **Profiles.** Fully slim (nothing kept), widgets (widgets and the App Intents index a widget's tap needs), Health,
  iCloud, and the full keep-list of story 1627 for callers that declare nothing. A run that needs two profiles gets
  both. Every profile stays within the full keep-list.
- **The smoke, by section.** Each section of the launch smoke is its own group: the mirror's needs Health (its
  HealthKit check reads the simulator's Health store), the whiteboard's needs iCloud (fully slim it failed on
  CloudKit), the call's needs Widgets (the call's Live Activity was unavailable fully slim); the others need nothing. A
  smoke runs with the union of what its sections need, so one that runs only, say, the timer and Places runs fully
  slim. A smoke of every section needs all three. A line naming a section the smoke doesn't have fails the host check.
- **On the ladder.** Before it runs a device's steps, the ladder works out what those steps' groups need and brings
  that device's simulator to exactly that: services turned on or off in place when it is already booted, a reboot only
  when switching in place fails or the simulator has never been slimmed. It says which profile it used and how long
  the switch took. When a climb runs the phone's and the iPad's steps on the same simulator, it gets the union.
- **Everyone else declares too.** The chat and whiteboard suites run with what their classes declare (the chat
  suite's widget class keeps Widgets for it; the whiteboard suite's declare nothing, so it runs fully slim); the nightly ladder and the store walk climb the ladder, so they get the same. The
  standalone smoke works out its own from its sections. The Health recipe runs with what its Health class declares,
  the contracts with what theirs does. Hot reload keeps the full keep-list, declared as a group of its own: a person
  using the app by hand can reach any service.
- **Slim by default.** A caller that declares nothing now gets a fully slim simulator, not the full keep-list. A new
  caller that needs a service and forgets to say so fails rather than silently keeping everything on: the host check
  catches a test that shows the service's sign, and the simulator rung catches what has no visible sign (the test
  fails fully slim, as the 2026-12-10 runs that set the list found).
- **Never fails the caller** in the ways story 1627 doesn't: no simslim, slimming switched off for the run, or a
  failed slim still run.
  A switch that leaves the simulator down fails the boot.
- **The host check** (part of the host rung). It fails when a UI test file shows a sign of a service (the widget gallery, Health's access
  sheet, the photo picker, iCloud) and its class has no line for that service, or reviews a different one. It also
  fails for a review that names no service, a line whose class is gone, or whose profile doesn't exist, names a service
  simslim doesn't know, or keeps something the full keep-list doesn't. It can't see a service the app reaches
  with no visible sign in the test. The run that set the list found those by running every class fully slim.

## Acceptance criteria

- A climb of whiteboard classes alone leaves the iPad simulator fully slim, and they pass.
- A climb that runs a widget class turns widgets and the App Intents index on for it, and that class passes.
- A climb that runs the smoke's every section keeps Health, iCloud and Widgets on for it; one whose smoke runs only
  sections that need nothing (the timer and Places, say), and no class that needs a service, runs fully slim.
- The whiteboard suite runs fully slim, and the chat suite with Widgets only (its widget class), and both pass.
- The standalone smoke of one section that needs nothing runs fully slim; of every section, with Health, iCloud and
  Widgets.
- Hot reload's simulator keeps the full keep-list.
- A caller that declares nothing gets a fully slim simulator.
- A line for a smoke section that doesn't exist fails the host rung.
- A simulator already in the profile a climb needs is left alone.
- Adding a test that opens the widget gallery without a line in the list fails the host rung, naming the class and the
  service.
- A class reviewed as not needing Health that later opens the widget gallery fails the host rung.
