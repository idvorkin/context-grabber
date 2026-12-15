# Native What's New: the app's recent changes, by day — Design Spec

Issue [#165](https://github.com/idvorkin/context-grabber/issues/165). Igor, 2026-10-06: *"Add what's new. Maybe
have it by day. Keep it up to date so I can remember."* Story
[148](../../stories/08-reporting-problems.md#user-story-148). Part of the
[Swift-native app](2026-10-04-swift-native-app-design.md).

## Summary

The native app changes several times a day while journeys move over, and Igor installs builds faster than he can
remember what each one brought. The home screen gets a **What's new** row naming the latest day and its first
change; it opens a list of the last thirty days of changes, grouped by day, newest first. Nobody writes it: every
build makes it from the project's own history, so it is never stale and never forgotten.

## Goals

- Igor can see at a glance what the build on his phone brought, and look back a month.
- Each change reads as a person would say it, not as a commit message.
- It costs nothing to keep up: a change that is recorded the usual way (a story, a commit naming it) appears on
  its own.

## Non-goals

- Release notes for anyone but Igor; marketing copy; a badge or a pop-up after an update.
- Anything older than about a month.
- Changes to the React Native app.

## What counts as a change

- A change is a commit to the native app whose title names a user story: either it starts with *Story NNN*
  (the convention from 2026-10-06 on), or it ends naming its stories in brackets — *(story 133)*,
  *(stories 160-165)* — as the earlier native commits do.
- Bookkeeping is left out: the follow-up commits that only record a story's status, merges, work-in-progress
  commits and review fix-ups.
- The words shown are the story's own one-line summary when the change starts with its story; otherwise the
  commit's title without the story prefix or the bracketed list. A change that names an issue (in its title, or
  on its story) shows the issue number.
- One line per story per day: several commits for the same story on the same day are one change.
- The day is the local day the change landed, on the Mac that built the app.

## What Igor sees

**On the home screen**, above the launchers, one compact row: *What's new · Oct 5 — Think of a card opens Igor's
Think a Card Trainer*, with an **✕** at its end — **until it is dismissed** (Igor, 2026-10-06: *"release notes
should disappear once clicked, and then be in the settings"*, then *"give what's new an x button so I explicitly
dismiss it after builds"*). Tapping the row opens the list and leaves the row where it is; tapping ✕ dismisses it,
and it comes back only when a later build brings a change newer than the one dismissed. With nothing to show (no recent
changes, or a build made without the project's history) there is no row on the home screen.

**In the cog's sheet**, under *About and diagnostics*, *What's new* is always there, seen or not, and opens the
same screen.

**The What's new screen** has one section per day, newest first, headed by the weekday and date (*Monday, Oct
5*). Each change is a line of text with, under it in small type, the story and the issue it belongs to
(*Story 133 · #142*). **Every change opens its story** (Igor, iPad, 2026-10-08, #232: *"The what's new should
always link to the story so I can click on that"*): a tap on the line opens that user story, its use case and
acceptance criteria, on GitHub in Safari, at the story itself rather than the top of its journey. A line shows it
is a link (an arrow at its end). An empty list says there is nothing new in the last thirty days. Back returns
home.

## Updates: is a newer build waiting? (story 445, BugKit 0.3.20, bug-kit #151)

Igor, 2026-11-30: a shared Updates screen that compares the app's build with the Cockpit's builds, offers Install
for the newest, and lists the changelogs of the newer builds so he can pick one. On the iPhone and the iPad, the
cog's sheet has *Updates* right under *About*. It opens the same screen every app of Igor's has:

- *Up to date* when the newest build the Cockpit keeps is the one running.
- Otherwise *N newer builds are on the Cockpit* (kept builds: the Cockpit keeps one a day for a week, so this is not
  a count of commits), an *Install* button for the newest, and for each newer build its own *Install* and the stories
  it added, from that build's own What's new.
- A build the Cockpit doesn't list (one built on the Mac, or older than it keeps) sees every listed build.
- A build that names no commit can't be compared: the screen says so and lists every build with *Install*.
- No reachable Cockpit (off the tailnet, the Cockpit down) shows *Can't reach the Cockpit* as a copyable error with
  Retry; it is not filed as a bug, because being offline is expected.
- Only main's builds count (BugKit 0.4.15, bug-kit bug-e2b): a build made from a branch or with local changes is
  neither listed nor offered, and newer means a higher build number, not a later file. The update banner (story 447)
  offers by the same rule, an offer remembered from an earlier check included. When the Cockpit lists only branch
  builds, the screen says so rather than that it has none; a branch build running says it is one rather than that it
  isn't on the Cockpit (BugKit 0.4.19, bug-kit bug-0fb).

It reads the same Cockpit address the Cockpit screen opens. Installing hands the build's over-the-air link to iOS,
which asks before it installs; nothing installs on its own. The Mac build has no *Updates* row: an over-the-air
build is for the iPhone and the iPad.

## Explaining itself

Opening the screen is logged (`ui`, action open_whats_new), with how many days and changes it held and the
newest day. A tap on a change is logged (`ui`, action open_story) with the story and the address.

## Acceptance criteria

- A build lists the last thirty days of story changes, by day, newest first, with no one editing a list.
- A commit starting *Story NNN* shows that story's summary; a commit naming its stories in brackets shows its
  own title without them; status and merge commits never show.
- A commit whose title names no story still shows, under its own title, when its message names the story or its
  title names an issue that a story lists (#246); a commit that reaches no story by any of these does not show.
- The same story twice on one day is one line; on two days it is a line on each.
- The issue number shows when the commit or its story names one.
- The home row names the newest day and its first change, with an ✕; opening it keeps it, ✕ removes it until a
  newer change arrives, and a relaunch does not bring it back. With no history there is no home row.
- The cog's sheet always offers *What's new*; neither a missing nor an empty history breaks it or the screen.
- Tapping any change opens its story on GitHub, scrolled to that story; the log has `ui` open_story (#232).
- *Fixed in this build* (BugKit 0.3.11, Igor 2026-10-29: bring every app's BugKit up to date): a change whose
  commit closes an issue filed from one of this phone's own reports shows that report under it, and the home row
  headlines the fix only in the build that brought it. The match is made on the phone; nothing about the reports
  leaves it. A build made without GitHub access simply has no fixed reports.
- *Updates* (story 445): the cog's sheet on the iPhone and the iPad offers *Updates* under *About*; it says *Up to
  date* when the Cockpit's newest kept build is this one, otherwise how many newer kept builds there are with
  *Install* for the newest and, per newer build, its stories; a build without a commit never counts as newer; no
  Cockpit is a copyable *Can't reach the Cockpit* with Retry, never filed; the Mac build has no row.
