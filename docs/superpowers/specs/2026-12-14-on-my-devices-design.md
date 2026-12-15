# On my devices: what is installed where, and how long after its merge

Igor, 2026-12-14, approving the deploy-UX review (section 5, and its mock of what is installed where). Bead
context-grabber-sgu4. Stories 1983, 1984.

The trace viewer lists events; "what is on my iPad now" is state: the newest real install per device per app, checked
against what the device last said it runs. No trace view computes that. This page does, from records the Mac already
keeps.

## Goals
- One phone-width page answers Igor's four questions: is my fix on my phone yet; what is on my iPad, per app; how long
  from merge to my phone; which installs failed or were never confirmed.
- A small JSON beside it for a Cockpit tile with the headline ("Phone current · iPad 2 behind · 1 unconfirmed").
- The weekly pipeline page shows the median merge-to-phone time and links here.

## Non-goals
- Installing, or nudging a device to install. The page only reads.
- Apps other than Grabber beyond what their installs record: until BugKit's deploy-all writes a record for each install
  (bug-kit bead bug-16j), the page says when an app was last recorded rather than guess.
- Comparing other apps' running build: only Grabber's sessions are pulled.

## What the page shows
- **A verdict first**, one or two sentences: per device, Grabber's build, whether it is current with main or how many
  PRs behind, whether the device has confirmed it, and any pending over-the-air offer.
- **Per device, per app:** the commit, the PR it goes through, how many PRs behind main and which, when and how it was
  installed (today / yesterday / date, in Igor's time zone), minutes after its merge, whether the app's own session has
  confirmed it ("confirmed running", "recorded, not confirmed", "not compared"), an offer waiting to be tapped, the
  build check's line, and a link to the install's trace. When the device last reported running anything.
- **Merge to device, last 7 days:** each install with the PRs it brought and how long they waited, and the median
  merge-to-phone over the week.
- **Failed or unconfirmed, last 7 days:** each failed or unconfirmed deploy attempt and each over-the-air upload that
  failed, with its one-word reason or the log's words (never a host name).
- **Only real installs.** An over-the-air offer is never counted as installed; a record naming a commit the app's own
  repository doesn't have (a test's fake commit) is left out and counted, so test leftovers never show as installs.

## Where it lives
- Built by the same step that builds the weekly page after every merge, and published beside it on the Cockpit, page
  and JSON. A failure to build it never stops the weekly page.
- The weekly page gains a tile, "Median merge to phone", with a link to this page.

## Acceptance
- With a phone install that its newest session names, the phone reads "confirmed running" with the PRs it is behind.
- An offer after the iPad's last install shows as pending ("tap to install"), and the iPad still shows the build it
  really runs.
- Once the iPad's newest session runs that offer's build, the iPad shows the offer's build as what it runs, confirmed,
  with the PRs behind counted from it, and the offer is no longer pending.
- A device whose newest session since the install runs another build reads "recorded, not confirmed", never
  "confirmed running"; the check that decides it never sees a fake commit.
- An app with no recorded install says when it was last recorded (or that it never was).
- A fake commit in the records is not shown and is counted as left out.
- Each install of the week lists the PRs it brought and their waits; the median merge to phone matches them.
- A failed attempt and a failed upload of the week are listed with their reasons.
- The weekly page shows the median merge to phone and links here; both pages read at phone width and in dark mode.
