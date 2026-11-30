# Server-driven Grabber Native, with an offline mode

**Status:** Igor picked **A, described pieces** (2026-11-30, 08:55). The first slot, a thread's chip and link (#1564),
is built. The rest is planned as slices in
[the build plan](../plans/2026-11-30-server-driven-pieces-plan.md).
**Issue:** [#1564](https://github.com/idvorkin/context-grabber/issues/1564) part 2. Igor, 2026-11-30: "Try to make it more
server driven in general for Grabber Native. Think of it how to make it server driven but also have an off-line mode."

## Summary

Today most new looks in Grabber Native need an app change and an install, even when the Cockpit already knows what to
show (a page chat, a decision, a PR's state). Server-driven means the Cockpit describes more of what the app shows,
and the app draws it, so Larry can change a row, a chip or the big widget's card without waiting for a build. For native
surfaces, the app can show the last description offline with its age and queue actions that can wait. A web page's
offline access depends on what that page supports.

## Goals

- A new kind of thread, card or action needs a Cockpit change, not an app release, for the parts Igor picks.
- Offline, a described native surface shows the last thing the Cockpit described, says *as of <time>*, and keeps
  eligible actions until they are sent.
- A Cockpit change never strands an older build: an old build shows less, never something broken.

## Non-goals

- Moving phone features such as Health, location, the mic, widgets, and the lock screen to web pages.
- Running Cockpit code in the native renderer. The app controls how descriptions are drawn and what actions are safe.

## Where the server would describe things, first to last

1. **Thread rows** (started, #1564): chips, links, badges, the row's second line.
2. **Actions** on a thread or a card: what a long press or a button offers (open, copy, archive, answer), each named by
   the Cockpit with a label and a kind the app knows.
3. **The big widget's card**: its title, lines, and up to four buttons, so *Start a chat* or a new button is a Cockpit
   change (#1563 is the first ask of this kind).
4. **Inbox cards**: decision cards already come from the Cockpit; the rest of the Inbox's sections could too.

## Options

| | A. Described pieces (recommended first) | B. Described screens | C. Cockpit web pages inside the app |
|---|---|---|---|
| What the Cockpit sends | data for named slots: a chip, an action list, the widget card | a small layout: stacks of text, buttons, images, lists, for whole screens | a page |
| What changes without a release | the contents of each slot | the layout of the screens it covers | everything on those pages |
| Looks native | yes | mostly | no |
| Offline | the last data per slot and the app's outbox | the last layout per screen and the app's outbox | only the reads and actions each page supports offline |
| Old build | ignores slots and kinds it doesn't know | needs a fallback screen per layout version | always current |
| Cost | small per slot; #1564 is the pattern | a renderer and a versioned schema | small, but every native strength is lost there |

**Recommendation:** A now, one slot at a time (rows, then actions, then the widget card), and B only for one screen if
A leaves Igor wanting more. C only for pages that are web pages anyway (blog previews, Lavish).

## Offline mode for described native surfaces (A and B)

- **Reading:** each surface keeps the last description it got, with the time, on the phone (the widget's in the shared
  container). Offline, the app draws it and says *as of 2:14 pm*; it never shows an empty screen when it once had data.
- **Doing:** each action the Cockpit describes says whether it can wait. One that can (send a message, answer a
  decision, archive) goes to the outbox the chat already has and shows *Not sent yet* until the Cockpit takes it; one
  that can't (open a live page) says it needs the network.
- **Coming back:** queued actions go first, in order, once each (they carry ids, as messages do today), then the app
  reads fresh descriptions.

Option C can reopen content a page cached for offline use and can queue actions only if the page implements that
behavior. A live page without offline support needs the network, even after Igor has visited it.

## The boundary, so a server change never strands an old build

- Every field the Cockpit adds is optional. Absent means the app's old look.
- The app tells the Cockpit its build and the kinds it understands (chip, action kinds, card layouts) on each read; the
  Cockpit sends only those, and falls back to plain text for the rest.
- A kind the app doesn't know is skipped, never an error. A value it doesn't know (a colour, a symbol) gets its plain
  default.
- The Cockpit never removes a field an installed build still reads until the ledger says no device runs that build.

## For Igor to pick

1. A, B, or C (or A then B for one named screen).
2. The order of slots after thread rows: actions, the widget card, or the Inbox.
3. Whether offline actions may be queued for a whole day, or only while the app is open.

## Decision (Igor, 2026-11-30)

1. **A, described pieces.** Slots are built one at a time, each with its Cockpit half.
2. **Order after thread rows:** actions on a thread first, together with more than one chip on a row. Then the big
   widget's card, then the Inbox's sections. The order follows what Igor touches most.
3. **How long an action may wait offline:** until it is sent, as a message does, with no expiry (Larry, 2026-11-30,
   for Igor). It shows *Not sent yet* while it waits. The Cockpit treats an action that is already done as done (an
   *Archive* of an archived thread answers ok and changes nothing), so a late send is safe.
