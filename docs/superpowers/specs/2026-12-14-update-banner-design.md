# A newer build offers itself

Story 447. Igor, 2026-12-14: every app should check the Cockpit for a newer build and offer to install it, "that one,
I can install over the web". Story 445's Updates screen answers only when opened; this makes the same answer come
to the person. The behaviour is BugKit's, shared by every app (bug-kit's spec
`docs/superpowers/specs/2026-12-14-automatic-update-check-design.md`, stories 036–037 there); this page says how it
shows in Grabber.

## What the person sees

- On the iPhone and the iPad, when Grabber opens or comes back to the foreground (at most every 30 minutes), it reads
  the Cockpit's build list, the same Cockpit Updates reads.
- When a Grabber build with a higher build number is listed, a small banner at the top of the home window says
  "Build N is ready" with *What's new* (Updates, in a sheet), *Install* (iOS asks, then installs over the web) and a
  close button. Closing it hides that build; a later build shows again.
- No Cockpit reachable: nothing shows; the session log has the check and its reason.
- The Mac app checks nothing and shows nothing, as it has no Updates row.
- A simulator checks only a Cockpit it was pointed at, so a UI test or the smoke never meets the live Cockpit's
  builds; the phone and the iPad check the live one.

## Non-goals

- The background notification (bug-kit story 037) is not turned on here.
- Nothing installs without the person: iOS asks every time.
