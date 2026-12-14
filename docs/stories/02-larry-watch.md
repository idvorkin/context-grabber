# Feeding Larry: on the Apple Watch

Chats, decisions and habits on the wrist: the watch app, its complications and the Smart Stack card, with or without the iPhone.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 1717:

- **Summary:** Grabber on the Apple Watch opens on the chats
- **Status:** built in 6f985495d and 532b1eb8f, its icon in 735e1b13c; the Chats screen verified on the watchOS simulator; the icon verified in the watchOS simulator build's bundle (CFBundleIcons names AppIcon, with the 1024 rendition), its look on the app grid and app list needs Igor's wrist; the full live and Done lists from the iPhone need a paired check (bead context-grabber-16dt) and Igor's wrist; rows without their time since in 3f6e2e83b (bead context-grabber-1c0o), the app built and launched on the watchOS simulator (a headless watch simulator can't scroll to show a whole row), the rows' look needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599), bead context-grabber-yzxr (no icon on the watch)

#### Use Case:
- **As** Igor, with Grabber on my iPhone and an Apple Watch paired
- **I want to** open Grabber on my wrist and see my chats with Larry in the iPhone's order
- **so that** I can follow a conversation without taking out the phone

#### Acceptance Criteria:
- **Scenario:** Opening Grabber on the watch
- **Given:** Grabber on my iPhone and my paired watch, with the iPhone nearby and able to reach the Cockpit
- **When:** I open Grabber from the watch's app grid or app list
- **Then:** its icon there is the same as on my iPhone, never a blank circle, and its first screen lists all Cockpit
  threads from the iPhone's *All* view in the same order, pinned first, then newest first, with finished and archived threads under *Done*. Rows show the title and the last speaker when a
  message exists, with no time since (bead context-grabber-1c0o), and an unread mark when applicable.

### User Story 1718:

- **Summary:** A thread's last messages on the wrist
- **Status:** built in 62421c18b, its *Reply* in 637fbbaf3 (story 1719); host-tested (WatchMessagesTests) and previewed; reading a real thread through the iPhone needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, on my Apple Watch
- **I want to** open a thread and read its last messages
- **so that** I know where the conversation stands

#### Acceptance Criteria:
- **Scenario:** Opening a thread
- **Given:** the Chats list on the watch
- **When:** I tap a thread
- **Then:** its last messages (about ten) show oldest at the top and newest at the bottom, scrolled to the newest, each saying who wrote it, long ones wrapped, with *Reply* below

### User Story 1719:

- **Summary:** Replying to Larry by voice from the wrist
- **Status:** built in 637fbbaf3; the states host-tested (WatchOutboxTests) and previewed; dictation and the reply reaching the Cockpit needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, reading a thread on my Apple Watch
- **I want to** reply by speaking
- **so that** I can answer Larry without the phone

#### Acceptance Criteria:
- **Scenario:** Dictating a reply
- **Given:** a thread open on the watch, with the iPhone nearby and able to reach the Cockpit
- **When:** I tap *Reply*, speak, and tap Done
- **Then:** my reply shows in the thread at once, marked as sending, then as sent; it appears on the iPhone and in the Cockpit as my message, as if typed on the iPhone

### User Story 1720:

- **Summary:** Answering a decision with one tap on the wrist
- **Status:** built in 8b7ab2dd6; the answer rule host-tested (WatchDecisionsTests) and previewed; answering for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with decisions waiting in my Inbox
- **I want to** answer an open ask on my watch with one tap
- **so that** Larry isn't left waiting for me to reach the phone

#### Acceptance Criteria:
- **Scenario:** Answering an ask
- **Given:** an open ask showing its options on the watch, with the iPhone and the Cockpit reachable
- **When:** I tap an option
- **Then:** the ask is answered with that option, and it leaves the list on the watch, the iPhone and the Cockpit

### User Story 1721:

- **Summary:** The watch falls back to the iPhone on its own
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, using Grabber on my Apple Watch
- **I want to** keep using it when my direct endpoint fails
- **so that** I never have to choose a way

#### Acceptance Criteria:
- **Scenario:** The direct endpoint can't serve
- **Given:** the watch has a direct endpoint that doesn't answer, gives something other than the Cockpit's reply, or rejects the key; and my iPhone is nearby and reaches the Cockpit
- **When:** I open Grabber on the watch
- **Then:** the chats load through the iPhone and the screen looks as it always does

### User Story 1722:

- **Summary:** A decision notification opens that ask on the wrist
- **Status:** built in 8b7ab2dd6; the alert's ask id host-tested (WatchDecisionsTests); a mirrored alert's tap needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, wearing my Apple Watch while my iPhone is put away
- **I want to** tap a "New decision" notification on the watch and land on that ask
- **so that** I can answer it right there

#### Acceptance Criteria:
- **Scenario:** Tapping a mirrored notification
- **Given:** a "New decision" alert for an open ask mirrored from my iPhone to my watch, with the iPhone and the Cockpit reachable
- **When:** I tap it on the watch
- **Then:** Grabber opens on the watch directly on that ask, with its options, with no other screen first

### User Story 1766:

- **Summary:** On the watch, a tap aimed at the last decision never answers the one a tapped alert put in its place
- **Status:** implemented in [8cfdf8db](https://github.com/idvorkin/context-grabber/commit/8cfdf8db); `WatchTapGuardTests` passed on the host (rung 1) and the watch app builds for the watchOS simulator; the swap under a finger needs Igor's wrist (an alert can't be tapped on a watch simulator from the command line)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** context-grabber-sczt

#### Use Case:
- **As** Igor, about to tap an option on a decision on my watch
- **I want to** a tap that lands just as a tapped alert puts another decision on the screen to do nothing, and to feel that it did nothing
- **so that** one tap never records a decision I didn't see, as on the iPhone (story 1763)

#### Acceptance Criteria:
- **Scenario:** A tapped alert swaps the decision under my finger
- **Given:** a decision's options on my watch
- **When:** I tap a "New decision" alert for another decision, and my tap on an option lands within 0.6 seconds of the new decision appearing
- **Then:** nothing is answered, the options dim briefly and my wrist gets a light tap, and a tap on the new decision's option after that moment answers it

### User Story 1771:

- **Summary:** On the watch, a decision that comes back to the ask screen answers the first tap
- **Status:** implemented in [8cfdf8db](https://github.com/idvorkin/context-grabber/commit/8cfdf8db); `WatchTapGuardTests.testTheSameDecisionComingBackIsReadyAtOnce` passed on the host (rung 1)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** context-grabber-sczt

#### Use Case:
- **As** Igor, opening a decision on my watch that I've already seen there
- **I want to** its options to answer my first tap
- **so that** the guard against a swapped decision (story 1766) never drops a tap on one that didn't change

#### Acceptance Criteria:
- **Scenario:** The same decision comes back
- **Given:** a decision I last saw on the watch's ask screen
- **When:** it opens on that screen again, from *Decisions* or its alert
- **Then:** its options answer the first tap, with no wait

### User Story 1723:

- **Summary:** Installing Grabber on the iPhone puts it on the watch
- **Status:** built in 6f985495d; the watch app is embedded in the iOS build with the iPhone's build number (simulator build, and a keyed archive at build 4310); installing from /builds needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with an Apple Watch paired to my iPhone
- **I want to** get Grabber on the watch with the phone's install
- **so that** I never install it twice

#### Acceptance Criteria:
- **Scenario:** Installing from /builds
- **Given:** my watch paired, with the iPhone nearby
- **When:** I install Grabber on the iPhone from /builds
- **Then:** Grabber is on the watch without a separate install, with the same build number as the iPhone

### User Story 1724:

- **Summary:** Pulling down refreshes the watch's chats
- **Status:** built in 6f985495d; the watchOS pull gesture and refresh against the iPhone need a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, looking at my chats on my Apple Watch
- **I want to** refresh the list
- **so that** I know it's current

#### Acceptance Criteria:
- **Scenario:** Pulling to refresh
- **Given:** the Chats list on the watch, with the iPhone and the Cockpit reachable, and a new message available
- **When:** I pull down from the top and release, including when the list is empty
- **Then:** the list matches the iPhone's chat list as it is now

### User Story 1725:

- **Summary:** Replying without speaking from the wrist
- **Status:** built in 637fbbaf3; the quick replies and scribble previewed; sending one needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, reading a thread on my Apple Watch where I can't speak
- **I want to** reply by scribble or a quick reply
- **so that** I can answer quietly

#### Acceptance Criteria:
- **Scenario:** Sending a quick reply or scribble
- **Given:** the watch's reply input open, offering scribble and quick replies (Yes, No, Later, Thanks)
- **When:** I pick a quick reply or finish a scribble
- **Then:** it is sent as my message, just as a dictated reply is

### User Story 1726:

- **Summary:** A wrist reply waits on the iPhone while the Cockpit is away
- **Status:** built in 637fbbaf3; waiting host-tested (WatchOutboxTests); the iPhone holding it off the Cockpit needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, replying from my Apple Watch
- **I want to** have the iPhone hold a reply the Cockpit can't take yet
- **so that** I don't have to send it again

#### Acceptance Criteria:
- **Scenario:** The iPhone is near but the Cockpit can't be reached
- **Given:** a thread open on the watch, no direct endpoint (or one that doesn't answer), and the iPhone nearby and unable to reach the Cockpit
- **When:** I send a reply
- **Then:** it shows as waiting on the iPhone, and goes by itself once the iPhone reaches the Cockpit
- **And:** while it waits, opening its thread with the iPhone out of reach still shows it as waiting
- **And:** if I delete it on the iPhone before it goes, it is never sent, and the watch says "Not sent: Deleted on the iPhone" when the thread next opens with the Cockpit in reach

### User Story 1727:

- **Summary:** A reply made out of reach says it couldn't send
- **Status:** built in 637fbbaf3; "Couldn't send" with Retry host-tested (WatchOutboxTests) and previewed; out of reach for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, replying on my Apple Watch with no way to the Cockpit
- **I want to** be told my reply didn't go and keep its words
- **so that** I can send it later without saying it again

#### Acceptance Criteria:
- **Scenario:** Replying out of reach
- **Given:** a thread open on the watch, no direct endpoint (or one that doesn't answer), and my iPhone out of reach
- **When:** I send a reply
- **Then:** it shows in the thread marked "Couldn't send", with *Retry*, and stays there while Grabber stays running on the watch

### User Story 1728:

- **Summary:** Retrying a wrist reply posts it once
- **Status:** built in 637fbbaf3; Retry keeps the id (WatchOutboxTests) and the phone never adds an id it holds; posting once for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with a reply marked "Couldn't send" on my Apple Watch
- **I want to** retry it without doubling it
- **so that** Larry reads it once

#### Acceptance Criteria:
- **Scenario:** Retrying a reply
- **Given:** a reply marked "Couldn't send", whether or not it had got through either way, and a way to the Cockpit again (the direct endpoint, or the iPhone)
- **When:** I tap *Retry*
- **Then:** the message is in the thread exactly once, and the watch marks it sent

### User Story 1729:

- **Summary:** A decision shows its options on the wrist
- **Status:** built in 8b7ab2dd6; order and marks host-tested (WatchDecisionsTests) and previewed; the Decisions row seen on the watchOS simulator
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with decisions waiting in my Inbox
- **I want to** open one on my Apple Watch and see its options
- **so that** I know what I'm choosing between

#### Acceptance Criteria:
- **Scenario:** Opening an ask
- **Given:** the watch's Decisions screen listing the open asks in the Cockpit's order
- **When:** I tap one
- **Then:** it shows its question, its context shortened, and one button per option: the recommended one first, marked "Recommended", and a different default marked "Default" in its own place

### User Story 1730:

- **Summary:** A wrist answer that is refused says why
- **Status:** built in 8b7ab2dd6; the refusal shown and the ask kept (previewed); a real refusal needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, answering an ask on my Apple Watch
- **I want to** know my answer didn't go
- **so that** I can tap again

#### Acceptance Criteria:
- **Scenario:** A refused or failed answer
- **Given:** an open ask on the watch, and either the Cockpit refusing the answer or the iPhone, carrying it, offline
- **When:** I tap an option
- **Then:** the watch says why, the ask stays with its options, and nothing is sent later by itself

### User Story 1731:

- **Summary:** A wrist answer to an ask already answered says so
- **Status:** built in 8b7ab2dd6; "Already answered elsewhere" from the phone's outcome; for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with an ask open on my Apple Watch
- **I want to** know it was already answered
- **so that** I don't think my tap counted

#### Acceptance Criteria:
- **Scenario:** Already answered elsewhere
- **Given:** an ask on the watch that has since been answered or closed
- **When:** I tap an option
- **Then:** the watch says "Already answered elsewhere" and the ask leaves the list

### User Story 1732:

- **Summary:** A wrist answer to a changed ask shows it again
- **Status:** built in 8b7ab2dd6; the version the watch showed decides changed, and the ask shows again (previewed); for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with an ask open on my Apple Watch
- **I want to** see what changed before answering
- **so that** I don't answer the wrong question

#### Acceptance Criteria:
- **Scenario:** The ask changed
- **Given:** an ask on the watch that has been edited since it loaded and is still open
- **When:** I tap an option
- **Then:** the watch says "This decision changed since it loaded — look again" and shows the ask as it now is, for a fresh tap

### User Story 1733:

- **Summary:** A tapped alert for a finished ask shows its answer
- **Status:** built in 8b7ab2dd6; "No longer open" with Decisions previewed; the recorded answer shows only when the Cockpit gives one, which its open-asks list doesn't today; a real alert needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, tapping an older "New decision" alert on my Apple Watch
- **I want to** see how that ask ended
- **so that** I'm not left on an empty screen

#### Acceptance Criteria:
- **Scenario:** The ask is no longer open
- **Given:** a mirrored alert for an ask already answered or closed, with the iPhone and the Cockpit reachable
- **When:** I tap it on the watch
- **Then:** that ask's screen says it is no longer open, shows its recorded answer when the Cockpit has one, and offers *Decisions*

### User Story 1734:

- **Summary:** A tapped alert whose ask can't be read offers Retry
- **Status:** built in 8b7ab2dd6; the "Can't reach…" line and Retry previewed; a real alert needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, tapping a "New decision" alert on my Apple Watch
- **I want to** be told when the ask can't be read
- **so that** I can try again

#### Acceptance Criteria:
- **Scenario:** The ask can't be read
- **Given:** a mirrored alert, and no way to the Cockpit (neither the direct endpoint, if any, nor the iPhone)
- **When:** I tap it on the watch
- **Then:** that ask's screen shows the "Can't reach…" line for what can't be reached and offers *Retry* for the same ask

### User Story 1735:

- **Summary:** The watch refreshes when the iPhone is back
- **Status:** built in 6f985495d; reconnect overlapping an earlier refresh needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with a line saying it can't reach my iPhone on my Apple Watch
- **I want to** have it catch up by itself
- **so that** I'm not left with a stale screen

#### Acceptance Criteria:
- **Scenario:** The iPhone comes back
- **Given:** Grabber open on the watch, saying it can't reach the iPhone, and the Cockpit reachable from the iPhone
- **When:** the iPhone comes back in reach
- **Then:** the line goes away and the lists, and the thread on screen, refresh. An older request finishing afterward leaves the new result in place.

### User Story 1736:

- **Summary:** An answer made out of reach says it couldn't send
- **Status:** built in 8b7ab2dd6; not sent with no way host-tested (WatchDecisionsTests); out of reach for real needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, answering on my Apple Watch with no way to the Cockpit
- **I want to** know my answer didn't go
- **so that** I tap it again later

#### Acceptance Criteria:
- **Scenario:** Answering out of reach
- **Given:** an open ask on the watch, no direct endpoint (or one the watch can't connect to), and my iPhone out of reach
- **When:** I tap an option
- **Then:** the watch says it couldn't send, the ask stays with its options, and nothing is sent later by itself

### User Story 1737:

- **Summary:** With a direct endpoint, the watch loads chats without the iPhone
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with my iPhone at home and my Apple Watch on my wrist
- **I want to** open Grabber on the watch and see my chats with Larry
- **so that** I can leave the phone behind

#### Acceptance Criteria:
- **Scenario:** The iPhone left at home
- **Given:** a direct Cockpit endpoint set up, its address and key passed to the watch by my iPhone once, and my
  iPhone now out of reach
- **When:** I open Grabber on the watch on its own Wi-Fi or cellular
- **Then:** the chats load and look exactly as they do through the iPhone, with no address or key typed on the watch

### User Story 1738:

- **Summary:** The watch says so when neither way works
- **Status:** built in 6f985495d and 532b1eb8f; the three lines host-tested (WatchRouteTests), and "Can't reach your iPhone" seen on the watchOS simulator with no iPhone; first-failure and offline relaunch behavior need a paired check (bead context-grabber-16dt); the line without the time since the last refresh in 3f6e2e83b (bead context-grabber-1c0o), seen on the watchOS simulator with a saved list and no iPhone
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, using Grabber on my Apple Watch
- **I want to** see when it can't reach anything
- **so that** a stale screen never fools me

#### Acceptance Criteria:
- **Scenario:** Neither way works
- **Given:** no way to the Cockpit, with chats loaded earlier
- **When:** I open Grabber on the watch or the next refresh fails
- **Then:** it shows the last list saved locally on this watch, with no time since it last updated (bead
  context-grabber-1c0o), and a line:
  "Can't reach your iPhone" with no direct endpoint, "Can't reach the Cockpit or your iPhone" when the endpoint failed
  too, or "Can't reach the Cockpit" when the iPhone was reached but can't reach it.

### User Story 1739:

- **Summary:** Replying without the iPhone
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with my iPhone at home and my Apple Watch on my wrist
- **I want to** reply to Larry
- **so that** I can leave the phone behind

#### Acceptance Criteria:
- **Scenario:** A direct reply
- **Given:** a direct Cockpit endpoint set up, and my iPhone out of reach, with a thread open on the watch
- **When:** I send a reply
- **Then:** it shows as sending, then as sent, and is in the Cockpit as my message

### User Story 1740:

- **Summary:** Answering a decision without the iPhone
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with my iPhone at home and my Apple Watch on my wrist
- **I want to** answer an ask
- **so that** Larry isn't left waiting

#### Acceptance Criteria:
- **Scenario:** A direct answer
- **Given:** a direct Cockpit endpoint set up, and my iPhone out of reach, with an open ask on the watch
- **When:** I tap an option
- **Then:** the ask is answered with that option and leaves the list on the watch and in the Cockpit

### User Story 1741:

- **Summary:** A wrist answer that may have got through is checked, not resent
- **Status:** built in 8b7ab2dd6; unconfirmed, never resent, host-tested (WatchDecisionsTests); the ask read again after it needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, answering an ask on my Apple Watch
- **I want to** know when my answer is uncertain
- **so that** it isn't sent twice

#### Acceptance Criteria:
- **Scenario:** The answer is sent but not confirmed
- **Given:** an open ask on the watch, and a way that takes my answer but gives no certain reply
- **When:** I tap an option
- **Then:** the watch says "Couldn't confirm your answer", sends nothing more, and shows the ask read again: its options if still open, that it's no longer open if not (with its recorded answer when the Cockpit has one), or the ask as it was if that read fails

### User Story 1742:

- **Summary:** The watch tries the direct endpoint again on a pull
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with a "Can't reach…" line on my Apple Watch and my iPhone away
- **I want to** pull to try again
- **so that** I can catch up once the endpoint is back

#### Acceptance Criteria:
- **Scenario:** The endpoint is back
- **Given:** Grabber open on the watch with a "Can't reach…" line, and the direct endpoint answering again
- **When:** I pull the list down
- **Then:** the line goes away and the list refreshes

### User Story 1743:

- **Summary:** A wrist reply that falls back posts once
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, replying on my Apple Watch
- **I want to** have a reply sent both ways count once
- **so that** Larry reads it once

#### Acceptance Criteria:
- **Scenario:** The endpoint posts the reply but doesn't answer
- **Given:** a thread open on the watch, a direct endpoint that posts a reply but is never heard back from, and my iPhone nearby and reaching the Cockpit
- **When:** I send a reply
- **Then:** the message is in the thread exactly once, and the watch marks it sent

### User Story 1744:

- **Summary:** Refreshing a thread on the wrist
- **Status:** built with story 1718 (62421c18b); the problem line staying in sight and the latest read winning need a paired check (bead context-grabber-16dt) and Igor's wrist; the problem line and messages without their time since in 3f6e2e83b (bead context-grabber-1c0o), a fixture thread's messages seen with no age on the watchOS simulator
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, reading a thread on my Apple Watch
- **I want to** read it again with a tap
- **so that** I see what was said since I opened it

#### Acceptance Criteria:
- **Scenario:** Tapping *Refresh*
- **Given:** a thread open on the watch
- **When:** I tap *Refresh* below its messages
- **Then:** its last messages show as the Cockpit now has them. If the read fails, the messages stay, and the reason
  shows without scrolling, with no time since they last updated (bead context-grabber-1c0o). An older read finishing afterward changes nothing.

---

### User Story 1749:

- **Summary:** Starting a new chat with Larry from the wrist
- **Status:** built in 17262d14c, opening only from Chats in ff06f67fe; the states host-tested (WatchNewChatTests); *New chat* on Chats seen on the watchOS simulator; dictation, the phone starting the thread and the thread opening need a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, with my Apple Watch and something new to tell Larry
- **I want to** start a new chat by speaking its first message
- **so that** I don't need the phone to start a conversation

#### Acceptance Criteria:
- **Scenario:** Starting a chat by voice
- **Given:** Chats open on the watch, with the iPhone nearby and able to reach the Cockpit
- **When:** I tap *New chat*, speak, and tap Done
- **Then:** the watch says "Starting a chat…", then opens the new thread with my message in it if I'm still on Chats; the iPhone and the
  Cockpit show one new chat whose first message is mine, as if started with *Start a chat* on the iPhone

### User Story 1750:

- **Summary:** Retrying a new chat makes one thread
- **Status:** built with story 1749 (17262d14c); the state host-tested (WatchNewChatTests); one thread on the Cockpit needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** send a new chat again when it couldn't go
- **so that** nothing I said is lost or said twice

#### Acceptance Criteria:
- **Scenario:** The answer is lost and I retry
- **Given:** I started a chat and the watch said it couldn't send
- **When:** I tap *Retry*, once or more
- **Then:** at most one new chat exists, holding my message once

### User Story 1751:

- **Summary:** A new chat waits on the iPhone
- **Status:** built with story 1749 (17262d14c); the state host-tested (WatchNewChatTests); the chat starting by itself needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** leave a chat with my iPhone while it is offline
- **so that** I don't have to say it again later

#### Acceptance Criteria:
- **Scenario:** The iPhone can't reach the Cockpit
- **Given:** the iPhone is near but offline
- **When:** I start a chat
- **Then:** the watch says "Waiting on your iPhone", and the chat starts by itself once the iPhone is back online

### User Story 2051:

- **Summary:** Reading a thread doesn't lose a waiting new chat
- **Status:** built in [8cad76bf2](https://github.com/idvorkin/context-grabber/commit/8cad76bf2). The rule is [host-tested](../TESTING.md#apple-watch-verification) since [c2dac811f](https://github.com/idvorkin/context-grabber/commit/c2dac811f) (bead context-grabber-3hcl). The watch build compiles. The paired check is tracked in bead context-grabber-16dt. Since [187d39b3](https://github.com/idvorkin/context-grabber/commit/187d39b3) the host test waits for each fetch on a signal from its gate, failing after 30 s rather than hanging (bead context-grabber-qret).
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-72yo (a read mark's list reload skipped the ask), bead context-grabber-qret (the host test spun yields with no bound)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** read a thread while a new chat waits on my iPhone
- **so that** the new chat still opens by itself once the iPhone has it

#### Acceptance Criteria:
- **Scenario:** Reading a thread while a new chat waits
- **Given:** a new chat waiting on the iPhone, and a refresh of Chats under way
- **When:** reading a thread to its end starts a reload before that refresh finishes
- **Then:** only the reload can update Chats and ask the iPhone about the waiting chat, whichever response arrives first. The new chat opens once the Cockpit has it if I'm on Chats.

### User Story 1752:

- **Summary:** A new chat the iPhone can't place
- **Status:** built with story 1749 (17262d14c); the state host-tested (WatchNewChatTests); the list refreshing needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** be told where to look when my iPhone can't say which thread it made
- **so that** I find the chat instead of starting it twice

#### Acceptance Criteria:
- **Scenario:** The iPhone no longer has the message
- **Given:** a chat waiting on the iPhone that was sent while the watch wasn't asking, or deleted on the iPhone
- **When:** Chats refreshes on the watch
- **Then:** the watch says "Look for it in Chats" and reads the list again

### User Story 1753:

- **Summary:** A new chat never replaces one that hasn't gone
- **Status:** built in ff06f67fe; which states hold *New chat* off host-tested (WatchNewChatTests); the button needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** keep the chat I just spoke until my iPhone has it
- **so that** a second one never loses the first

#### Acceptance Criteria:
- **Scenario:** *New chat* while one is starting or couldn't send
- **Given:** a chat that says "Starting a chat…" or "Couldn't send"
- **When:** I tap *New chat*
- **Then:** nothing opens, and the first chat keeps its message and its *Retry*; *New chat* works again once the iPhone has it

### User Story 1754:

- **Summary:** A new chat landing leaves me where I am
- **Status:** built in ff06f67fe; Igor confirmed the behaviour on 2026-12-02; not yet seen on a watch: needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** stay on what I'm reading or saying when an earlier chat starts
- **so that** my screen never changes under me

#### Acceptance Criteria:
- **Scenario:** The chat lands while I'm elsewhere
- **Given:** a chat waiting on the iPhone, and I have opened another screen or am speaking another new chat
- **When:** the Cockpit makes its thread
- **Then:** my screen stays as it is, and the new thread is in Chats

### User Story 1755:

- **Summary:** The decisions waiting, on my watch face
- **Status:** built in 593ebc5e1; the count's rules host-tested (WatchGlanceTests) and its faces seen on the watchOS simulator through the gallery launch hook; on a real face it needs Igor's watch (simctl can't edit a face)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9 (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, glancing at my watch
- **I want to** see how many decisions are waiting for me
- **so that** I know whether Larry is blocked on me without opening anything

#### Acceptance Criteria:
- **Scenario:** A count on the face
- **Given:** the *Decisions* complication on my watch face and three asks open in the Inbox
- **When:** I look at my watch
- **Then:** it shows 3; in the wide spot, "3 decisions waiting" and how long ago it was counted

### User Story 1756:

- **Summary:** Starting a chat from my watch face in one tap
- **Status:** built in 593ebc5e1, holding off a blocked chat in 263e92f2b; its link host-tested (WatchGlanceTests) and its faces seen on the watchOS simulator through the gallery launch hook; the tap opening dictation needs Igor's watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, with something to tell Larry
- **I want to** tap a complication and start speaking
- **so that** a new chat is one tap from the face

#### Acceptance Criteria:
- **Scenario:** One tap into dictation
- **Given:** the *New chat* complication on my watch face
- **When:** I tap it
- **Then:** Grabber opens the new-chat input directly, dictation first; what I say starts a new chat as in story 1749

### User Story 1757:

- **Summary:** The face's count keeping up with the iPhone
- **Status:** built in 593ebc5e1, each count stamped when its read began in 263e92f2b; newest-count-wins host-tested (WatchGlanceTests); the iPhone's push needs a paired phone and watch (transferCurrentComplicationUserInfo doesn't run on simulators; bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, answering decisions on the phone, the laptop or the watch
- **I want** the watch face's count to follow
- **so that** it never tells me a decision waits after I answered it

#### Acceptance Criteria:
- **Scenario:** Answered elsewhere
- **Given:** the face shows 2 and the iPhone is near
- **When:** I answer one on the laptop and the iPhone's Grabber learns of it
- **Then:** the face shows 1 within about a minute, or as soon as Apple's limit on face updates allows

### User Story 1758:

- **Summary:** Never a made-up 0 on my watch face
- **Status:** built in 593ebc5e1 and 263e92f2b; the dash host-tested (WatchGlanceTests)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, glancing at my watch
- **I want to** see a dash when nothing has been counted
- **so that** a 0 always means no decisions wait

#### Acceptance Criteria:
- **Scenario:** Before any count
- **Given:** Grabber has never counted the decisions on this watch
- **When:** I add the complication
- **Then:** it shows a dash, not 0

### User Story 1759:

- **Summary:** Tapping the count opens Decisions
- **Status:** built in 593ebc5e1 and 263e92f2b; its link host-tested (WatchGlanceTests); the tap needs Igor's watch (simctl can't open a watch link)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, seeing decisions waiting on my watch face
- **I want to** tap the count and be on the list
- **so that** I can answer without finding my way there

#### Acceptance Criteria:
- **Scenario:** Tapping it
- **Given:** the complication on my face
- **When:** I tap it
- **Then:** the watch opens *Decisions* directly, with no screen between

### User Story 1760:

- **Summary:** The face's count following the watch's own read
- **Status:** built in 593ebc5e1 and 263e92f2b; newest-count-wins host-tested (WatchGlanceTests); the read needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, reading *Decisions* on my watch
- **I want** the face to show the same number
- **so that** the two never disagree

#### Acceptance Criteria:
- **Scenario:** The watch reads the list itself
- **Given:** the face shows 2
- **When:** I open *Decisions* on the watch and it lists 1
- **Then:** the face shows 1

### User Story 1775:

- **Summary:** A slow, old count never leaves my watch face wrong
- **Status:** built in 3d73446bb, with the correcting push in 6b1dd17a8; host-tested (WatchGlanceFeedTests, failing on the old rule) with the watch's own keep rule; the iOS app builds for the simulator; the push itself needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-4yjb

#### Use Case:
- **As** Igor, glancing at my watch while the iPhone's reads overlap
- **I want** the face to recover from a count that arrives late
- **so that** a wrong number never stays until the count happens to change again

#### Acceptance Criteria:
- **Scenario:** A late older count, then a current one
- **Given:** the face shows 3, and a slower read that began before that count then finishes with 2
- **When:** the iPhone next reads the decisions and finds 2
- **Then:** the face shows 2

### User Story 1776:

- **Summary:** My watch's own slow read never leaves the face wrong
- **Status:** built in 6b1dd17a8; since 23185a0f7 and 966d6c365 the iPhone drops the slow read itself (story 1791), so the correcting push is only a backstop; the push host-tested (WatchGlanceFeedTests, failing without the correcting push) with the watch's own keep rule; the push itself needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-4yjb

#### Use Case:
- **As** Igor, opening *Decisions* on my watch while the iPhone is also reading
- **I want** my watch to get the newer count
- **so that** the face doesn't go wrong while the real count stays the same

#### Acceptance Criteria:
- **Scenario:** The watch's read ends late
- **Given:** the face shows 3, and the iPhone finds 3 again while a slower read for the watch is still running
- **When:** the slower read ends with 2
- **Then:** the watch gets the newer list, and the face stays at 3

### User Story 1777:

- **Summary:** The New chat tap never loses a chat already under way
- **Status:** built in 263e92f2b; which states hold *New chat* off host-tested (WatchNewChatTests); the tap needs Igor's watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, with a chat that is starting or couldn't send
- **I want** the *New chat* complication to leave it alone
- **so that** its message and its *Retry* are never lost

#### Acceptance Criteria:
- **Scenario:** Tapping it while a chat is under way
- **Given:** a chat on the watch that is starting or couldn't send (story 1753)
- **When:** I tap the *New chat* complication
- **Then:** Chats opens and shows that chat, with its *Retry* if it couldn't send; no input opens

### User Story 1778:

- **Summary:** Going offline never turns my watch face to 0
- **Status:** built in 263e92f2b; seeing it needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, glancing at my watch while the iPhone can't reach the Cockpit
- **I want** the last real count to stay
- **so that** a 0 always means no decisions wait

#### Acceptance Criteria:
- **Scenario:** The iPhone goes offline
- **Given:** the face shows 3
- **When:** the iPhone goes offline or loses its Cockpit address
- **Then:** the face still shows 3

### User Story 1779:

- **Summary:** Tapping the count closes an input left open
- **Status:** built in 263e92f2b; the tap needs Igor's watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, with a reply or new-chat input left open on my watch
- **I want** a tap on the count to land on *Decisions*
- **so that** nothing covers the list

#### Acceptance Criteria:
- **Scenario:** An input is open
- **Given:** an input left open in Grabber on the watch, and the *Decisions* complication on my face
- **When:** I tap the complication
- **Then:** the input closes and *Decisions* shows

### User Story 1780:

- **Summary:** A new complication gets the count at once
- **Status:** built in 263e92f2b; seeing it needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, putting Grabber on my watch face
- **I want** the count the iPhone already knows
- **so that** the face isn't empty until something changes

#### Acceptance Criteria:
- **Scenario:** Adding the complication
- **Given:** the iPhone has counted 3 decisions
- **When:** I install the watch app or add a Grabber complication, and the iPhone learns of it
- **Then:** the iPhone sends the watch that count without waiting for it to change

### User Story 1791:

- **Summary:** An older decisions read never replaces a newer one
- **Status:** built in 23185a0f7, 966d6c365; the rule host-tested (ChatReadClockTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md), [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-sv12

#### Use Case:
- **As** Igor, with two decisions open
- **I want** a slow, older read to change nothing
- **so that** answering one never hides the other

#### Acceptance Criteria:
- **Scenario:** A late older read
- **Given:** a newer read shows two decisions, and a slower read that began before it
- **When:** the slower read ends with only one decision or fails
- **Then:** the phone and watch can still use the newer list of both decisions

### User Story 1792:

- **Summary:** Answering a decision doesn't make the list look newly read
- **Status:** built in 23185a0f7, 966d6c365; the rule host-tested (ChatReadClockTests; WatchGlanceFeedTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md), [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-sv12

#### Use Case:
- **As** Igor, glancing at my watch face
- **I want** the count's age to be when the decisions were last read
- **so that** an old count never looks fresh

#### Acceptance Criteria:
- **Scenario:** Answering with an old list
- **Given:** the decisions were last read 40 minutes ago and another read is on its way
- **When:** I answer one on the phone
- **Then:** the number goes down by one at the same age, and the in-flight read can't restore the decision or show an error

### User Story 1793:

- **Summary:** Marking a chat read doesn't hide a newer list
- **Status:** built in 23185a0f7, 966d6c365; the rule host-tested (ChatReadClockTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md), [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-sv12

#### Use Case:
- **As** Igor, opening a chat while the list is being read
- **I want** that read to still show its new chats
- **so that** I never miss one

#### Acceptance Criteria:
- **Scenario:** A list read is on its way
- **Given:** a list read that began before I opened a chat
- **When:** it ends with a new chat
- **Then:** opening the chat clears its unread count at the old list's age, and the new chat shows at the new read's age

### User Story 1761:

- **Summary:** Unread chats with Larry, on my watch face
- **Status:** built in ce7980413; the count and its words host-tested (WatchGlanceTests); its faces seen in the watch simulator's gallery; not yet seen on a watch face
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, glancing at my watch
- **I want** to see how many chats have a reply I haven't read
- **so that** I know Larry answered without opening anything

#### Acceptance Criteria:
- **Scenario:** A count on the face
- **Given:** the *Unread* complication on my face, and Larry replied in two chats I haven't opened
- **When:** I look at my watch
- **Then:** it shows 2; in the wide spot, "2 unread chats" and how long ago it was counted; a dash before any count

### User Story 2000:

- **Summary:** A chat read on the phone, the laptop or the watch lowers the unread count on my watch face
- **Status:** built in ce7980413 and e0bae8b1; host-tested (rung 1) in WatchGlanceFeedTests for the push rule and WatchSeenTests for watch read marks. The watch-to-phone relay and the face update still need paired devices.
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"; reading on the watch counts since stories 2027–2030, bead context-grabber-7mlv: Larry, 2026-12-03)

#### Use Case:
- **As** Igor, glancing at my watch
- **I want** a chat I read elsewhere to leave the count
- **so that** the face never sends me to a reply I have seen

#### Acceptance Criteria:
- **Scenario:** Read elsewhere
- **Given:** the face shows 2 and the iPhone is near
- **When:** I read one of those chats on the phone, the laptop or the watch, and the iPhone's Grabber learns of it
- **Then:** the face shows 1 within about a minute, or as soon as Apple's limit on face updates allows, and the
  decisions count beside it keeps its own time

### User Story 2001:

- **Summary:** A late, older chat read never leaves an old unread count
- **Status:** built in ce7980413; host-tested (rung 1) in ChatReadClockTests for selection of the newer list and WatchGlanceFeedTests for late counts. Since 20d561b11 an overtaken phone refresh still reads decisions and goes on retrying. Since 25aafc39c only a failure the phone's list shows stops an older read, one only the watch or the background check heard stopping nothing (ChatReadClockTests). Overlapping reads still need an app check.
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, glancing at my watch
- **I want** a slow, older read to change nothing
- **so that** the number on the face is the newest one known

#### Acceptance Criteria:
- **Scenario:** A late older read
- **Given:** the face shows 3, and the iPhone finds 3 again while a slower Chats read for the watch is still running
- **When:** the slower read ends with 2
- **Then:** the face ends at 3, and the watch is given the newer list

### User Story 2002:

- **Summary:** Tapping the unread count opens Chats
- **Status:** built in ce7980413; its link host-tested (WatchGlanceTests); the tap not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, with a reply waiting
- **I want** the unread count to open Chats directly
- **so that** I am one tap from the reply

#### Acceptance Criteria:
- **Scenario:** Tapping it
- **Given:** the complication on my face
- **When:** I tap it
- **Then:** the watch opens Chats directly

### User Story 2003:

- **Summary:** A reply I saw never notifies again because of a slow read
- **Status:** built in 69eb5723, e06b7637; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, hearing back from Larry
- **I want** each reply to notify me at most once
- **so that** a notification always means something new

#### Acceptance Criteria:
- **Scenario:** A background check's read ends late
- **Given:** a background read that began before the chat list showed me Larry's newest reply
- **When:** that older read ends
- **Then:** that reply notifies neither now nor at the next check

### User Story 2004:

- **Summary:** A slow background check still tells me about the newest reply
- **Status:** built in 69eb5723, e06b7637; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, away from Grabber
- **I want** the check to use the newest list read
- **so that** a reply isn't held back by a slow read

#### Acceptance Criteria:
- **Scenario:** A newer list arrived behind Home
- **Given:** a background read on its way, and a newer read behind Home that found a reply I haven't seen
- **When:** the older read ends
- **Then:** that newest reply notifies

### User Story 2005:

- **Summary:** A late answer or failure never sets the chat list back
- **Status:** built in 69eb5723; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, opening my chats
- **I want** the next read to start from the newest list
- **so that** an old list never comes back

#### Acceptance Criteria:
- **Scenario:** An older read ends last
- **Given:** a newer read has already brought the list
- **When:** an older read ends with an old list or a failure
- **Then:** the next read that finds nothing changed still shows the newer list

### User Story 2006:

- **Summary:** The watch gets the newest chat list
- **Status:** built in 69eb5723, e06b7637; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, reading my chats on the watch
- **I want** the newest list the phone has
- **so that** a slow read doesn't show me old chats

#### Acceptance Criteria:
- **Scenario:** The watch's read ends after a newer one
- **Given:** the watch asked for the chats, and a read begun later has already got through
- **When:** the watch's read ends
- **Then:** the watch gets the newer list

### User Story 2025:

- **Summary:** A reply I see in a list opened from memory never notifies
- **Status:** built in e06b7637; no test covers it; not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, opening my chats while a slow read is on its way
- **I want** the replies on screen to count as seen at once
- **so that** I'm not notified about what I'm looking at

#### Acceptance Criteria:
- **Scenario:** The list opens from memory
- **Given:** a read behind Home already brought a new reply, and a slower background read is on its way
- **When:** I open the chat list and see that reply, then the background read ends
- **Then:** that reply doesn't notify, even if the read started by opening the list hasn't finished or fails

### User Story 2026:

- **Summary:** A failed newer read doesn't give the watch an old list
- **Status:** built in e06b7637, 119982ab and ebefdab6 (the watch's list published only after the read order is settled); the watch's answer host-tested through the phone's read order and list cache together (ChatReadClockTests, the three reads in order); the watch's request for its chats run on the iPhone simulator through the phone's real handler against the fake Cockpit (`GRABBER_WATCH_REQUEST=threads` in the chat smoke, 898dda24: it passes on ebefdab6 and fails on 119982ab, which aborted on Swift's exclusivity check); the overlapping reads not yet seen in the app, and a real watch not yet tried
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, reading my chats on the watch
- **I want** never an older list than one that got through, even after a failed read
- **so that** a failure doesn't bring back old chats

#### Acceptance Criteria:
- **Scenario:** A still newer read failed
- **Given:** three reads, of which the newest failed and the middle one brought the list
- **When:** the watch's read, the oldest, ends
- **Then:** the watch gets nothing, never the oldest read's list, and the next refresh shows the newest list

### User Story 2027:

- **Summary:** A reply I read on the watch counts as read
- **Status:** built in e0bae8b1 and 715e54df; ordered marks and the request body host-tested (rung 1) in WatchSeenTests and ChatTests. The dwell still needs a simulator check and the relay needs paired devices.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** a reply to count as read once I have seen its end
- **so that** the unread count never sends me to a reply I have read

#### Acceptance Criteria:
- **Scenario:** A reply I read on the watch counts as read
- **Given:** a chat with one unread reply
- **When:** its end stays on screen a moment while I look at the thread
- **Then:** the Cockpit has it read, and the watch, the phone and the laptop stop showing the chat as unread

### User Story 2028:

- **Summary:** A reply I haven't seen to its end stays unread
- **Status:** built in e0bae8b1; skipped, hidden and attachment-only replies host-tested (rung 1) in WatchSeenTests. The Cockpit's same-second refusal still needs a paired relay check.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** a reply I skipped to stay unread
- **so that** I never miss one

#### Acceptance Criteria:
- **Scenario:** A reply I haven't seen to its end stays unread
- **Given:** a chat with two unread replies
- **When:** I see the end of the newer one only
- **Then:** both stay unread

### User Story 2029:

- **Summary:** A read mark that couldn't go goes again
- **Status:** built in e0bae8b1; offering a failed mark again host-tested (rung 1) in WatchSeenTests. Timed rereads after a connection failure still need paired devices.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** a mark that failed to go by itself later
- **so that** a lost connection never leaves a read reply unread

#### Acceptance Criteria:
- **Scenario:** A read mark that couldn't go goes again
- **Given:** a reply whose end I saw while the Cockpit was out of reach
- **When:** the watch retries while the thread is open and can read it again
- **Then:** the reply is marked read

### User Story 2030:

- **Summary:** A cut reply says there is more
- **Status:** built in e0bae8b1 and 715e54df; the cut indicator host-tested (rung 1) in WatchSeenTests. The line's dwell still needs the simulator launch hook check.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** to see that a long reply goes on
- **so that** I know to read the rest on the phone

#### Acceptance Criteria:
- **Scenario:** A cut reply says there is more
- **Given:** a reply too long for the watch
- **When:** I reach the end of what the watch shows
- **Then:** it ends with "… more on phone", and the reply counts as read once that line has been on screen a moment

### User Story 2041:

- **Summary:** Snoozing a decision from the wrist in two taps
- **Status:** built in [611b97adb](https://github.com/idvorkin/context-grabber/commit/611b97adb); the request, the phone's answer and the wrist's landing host-tested (WatchSnoozeTests), the screens seen in the watch simulator from the GRABBER_WATCH_SNOOZE hook; snoozing for real needs Igor's wrist (bead context-grabber-utv3)
- **Spec:** [Grabber on the Apple Watch — Snoozing a decision](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-utv3

#### Use Case:
- **As** Igor, with a decision on my watch that I can't settle right now
- **I want to** snooze it from the wrist with the same choices the iPhone gives me
- **so that** it leaves my lists until a better time without my reaching for the phone

#### Acceptance Criteria:
- **Scenario:** Snoozing an open ask
- **Given:** an open ask on the watch, with the iPhone and the Cockpit reachable
- **When:** I tap *Snooze* and then *Tomorrow morning* (or *Later today*, or *Next week*, the iPhone's three)
- **Then:** the ask is snoozed as the iPhone's Inbox snoozes it, the watch says "Snoozed until …" with when it wakes, and the ask leaves the list on the watch, the iPhone and the Cockpit until it wakes

### User Story 2042:

- **Summary:** A wrist snooze with the iPhone out of reach says not sent
- **Status:** built in [611b97adb](https://github.com/idvorkin/context-grabber/commit/611b97adb); "— not sent" and the ask kept host-tested (WatchSnoozeTests) and seen in the watch simulator; for real needs Igor's wrist (bead context-grabber-utv3); one outcome mapper and one landing shared with an answer in [95512b20d](https://github.com/idvorkin/context-grabber/commit/95512b20d) (bead context-grabber-85wi), host-tested (WatchTapTests: both taps say and land the same but for a taken tap's line), the phone and watch apps built for the simulator
- **Spec:** [Grabber on the Apple Watch — Snoozing a decision](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-utv3

#### Use Case:
- **As** Igor, snoozing a decision on my watch
- **I want to** be told plainly when the snooze didn't go
- **so that** I never think a decision is put off when it isn't

#### Acceptance Criteria:
- **Scenario:** No way to the Cockpit
- **Given:** an open ask on the watch, and the iPhone out of reach or unable to reach the Cockpit
- **When:** I snooze it
- **Then:** the watch says "Can't reach your iPhone — not sent" (or "Can't reach the Cockpit — not sent"), the ask stays with its options and *Snooze*, and nothing is sent later by itself

### User Story 2043:

- **Summary:** A wrist snooze that may have gone is checked, not sent twice
- **Status:** built in [611b97adb](https://github.com/idvorkin/context-grabber/commit/611b97adb); host-tested (WatchSnoozeTests: read again, never resent, never "not sent"); for real needs Igor's wrist (bead context-grabber-utv3); one outcome mapper and one landing shared with an answer in [95512b20d](https://github.com/idvorkin/context-grabber/commit/95512b20d) (bead context-grabber-85wi), host-tested (WatchTapTests: both taps say and land the same but for a taken tap's line), the phone and watch apps built for the simulator
- **Spec:** [Grabber on the Apple Watch — Snoozing a decision](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-utv3

#### Use Case:
- **As** Igor, snoozing a decision on my watch
- **I want to** know when the watch can't tell whether my snooze went
- **so that** I'm not told "not sent" about a snooze that landed

#### Acceptance Criteria:
- **Scenario:** Sent, but nothing certain came back
- **Given:** an open ask on the watch, and a snooze the iPhone or the Cockpit took without the watch hearing back
- **When:** the wait runs out
- **Then:** the watch says "Couldn't confirm your snooze", reads the ask again without resending, and shows it open with its options or no longer open

### User Story 1799:

- **Summary:** My daily habits at the bottom of the watch's Chats
- **Status:** built in f5622a60 and 639c1595; host-tested (WatchHabitsTests: the phone's answer, its order and notes, the wire bodies), seen on the watchOS simulator from fixtures (GRABBER_WATCH_HABITS=1) and read from the iPhone simulator's strip through GRABBER_WATCH_REQUEST (habits → all five); the phone's real strip on the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, with my watch on and the phone in a bag
- **I want to** see at a glance which of my daily habits today already counts and how long since the others
- **so that** I know what's left today without taking out the phone

#### Acceptance Criteria:
- **Scenario:** Scrolling to the bottom of Chats
- **Given:** the phone in reach, with Gym checked today, Journal last written three days ago and two balloons today
- **When:** I open Grabber on the watch and scroll past *Done*
- **Then:** the last line shows Gym, Meditation, Journal, Balloons and Magic in the phone's order and drawings: Gym
  green with ✓, Journal grey with *3d*, Balloons with 2, and the others as the phone shows them

### User Story 2044:

- **Summary:** Before the phone has answered, the watch's habits say unknown
- **Status:** built in f5622a60 and 639c1595; host-tested (WatchHabitsTests: only the watch's own today is today), seen on the watchOS simulator with no paired iPhone (GRABBER_WATCH_HABITS=0: real Chats, *?* before a first answer); on the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, opening Grabber on my watch first thing
- **I want** the habit line never to invent values
- **so that** I don't mistake yesterday's or made-up habits for today's

#### Acceptance Criteria:
- **Scenario:** Before the phone has answered today
- **Given:** the watch has never read the strip, or last read it on an earlier day
- **When:** I scroll to the habit line
- **Then:** each habit shows its drawing with *?*, and VoiceOver says unknown, never yesterday's values as today's

### User Story 2039:

- **Summary:** A tap on the watch checks a habit on the phone
- **Status:** built in f5622a60, 639c1595 and 2367798e; the wire bodies host-tested (WatchHabitsTests); the iPhone simulator smoke through GRABBER_WATCH_REQUEST (habits, habit:journal, habits again: journal 0 → 1, logged daily_strip via watch); a real tap from the wrist reaching the phone and the iPad needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, just back from my desk with only my watch to hand
- **I want to** tap a habit on my wrist to mark it
- **so that** recording it takes a second, and the phone and the iPad agree

#### Acceptance Criteria:
- **Scenario:** Checking a habit from the wrist
- **Given:** the phone in reach and Journal not yet written today
- **When:** I tap Journal on the watch's habit line
- **Then:** Journal turns green on the watch, the phone's strip shows Journal done, and the iPad follows as it does for
  a tap on the phone

### User Story 2045:

- **Summary:** A tap on the watch counts one more of a counter habit
- **Status:** built in f5622a60 and 639c1595; the counter's value in the phone's answer and the tap's wire body host-tested (WatchHabitsTests); a counter tap not yet run on a simulator; a real tap from the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, having just blown a balloon
- **I want to** add it from my wrist
- **so that** the count on the phone is right without reaching for it

#### Acceptance Criteria:
- **Scenario:** Counting a balloon from the wrist
- **Given:** the phone in reach and two balloons today
- **When:** I tap Balloons on the watch's habit line
- **Then:** the watch and the phone's strip both show three balloons

### User Story 2046:

- **Summary:** A second tap on the watch takes a check back
- **Status:** built in f5622a60 and 639c1595; the phone takes it back with the strip's own tap; not yet run on a simulator; a real second tap from the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, who tapped Journal on my watch by mistake
- **I want to** tap it again to undo it
- **so that** a slip of the finger doesn't leave a false check

#### Acceptance Criteria:
- **Scenario:** Taking a check back from the wrist
- **Given:** the phone in reach and Journal checked today by a tap
- **When:** I tap Journal on the watch's habit line
- **Then:** Journal is no longer checked on the watch or the phone's strip

### User Story 2047:

- **Summary:** A check the timer, breathing or Health supplied stays on a watch tap
- **Status:** built in f5622a60 and 639c1595; the fixed check in the phone's answer host-tested (WatchHabitsTests); the wrist's failure tap needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, who finished a Gym Timer workout today
- **I want** the watch not to let me undo what the timer recorded
- **so that** the strip stays true to what I actually did

#### Acceptance Criteria:
- **Scenario:** Tapping a check the Gym Timer supplied
- **Given:** the phone in reach and Gym checked today by the Gym Timer
- **When:** I tap Gym on the watch's habit line
- **Then:** Gym stays checked on the watch and the phone, and the wrist gives a light failure tap

### User Story 2040:

- **Summary:** With the phone out of reach, the habit line says so and a tap changes nothing
- **Status:** built in f5622a60 and 639c1595; the greyed line and 'Can't reach your iPhone' seen on the watchOS simulator (GRABBER_WATCH_HABITS=away); the real out-of-reach tap needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, on a run with the phone at home
- **I want** the watch to be honest about what it can't record
- **so that** I never think a habit counts when the phone never got it

#### Acceptance Criteria:
- **Scenario:** Tapping a habit with no phone
- **Given:** the phone out of the watch's reach
- **When:** I scroll to the habit line and tap Gym
- **Then:** the line shows what it last read, greyed, naming what it can't reach; the tap says it wasn't sent, Gym
  doesn't turn green, and nothing is sent later by itself

### User Story 2048:

- **Summary:** A watch tap with no answer is checked, never sent twice
- **Status:** built in f5622a60, 639c1595 and 2367798e; not host-tested (the watch's link to the phone has no host test) and not run on a simulator (the watch simulator has no paired iPhone, bead 16dt); a lost reply on the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, tapping Balloons as the phone drops the answer
- **I want to** know the watch can't tell whether my tap landed
- **so that** a balloon is never counted twice or a check undone by a retry

#### Acceptance Criteria:
- **Scenario:** A tap that left with no answer
- **Given:** the phone in reach as I tap Balloons, but its answer never comes back
- **When:** the wait runs out
- **Then:** the line says *Not confirmed — check the phone*, greyed, never sends the tap again, and reads the phone's
  strip again shortly, or once the phone is back in reach

### User Story 2007:

- **Summary:** The Smart Stack card shows the top decision and its recommended option
- **Status:** built in 9a49eb572 and 38190c717, its push capped in bytes as well as characters in 52a8fd838; host-tested (WatchDecisionCardTests); drawn at the 46 mm Smart Stack size in the watch simulator's gallery (a long title keeps one line beside the option); not yet seen in a watch's Smart Stack
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, looking at my watch
- **I want** the first waiting decision and what Larry recommends on a card
- **so that** I know what's being asked without opening anything

#### Acceptance Criteria:
- **Scenario:** A decision waits
- **Given:** a decision read within the hour, with a recommended option
- **When:** I see the *Top decision* card
- **Then:** it shows the decision's title, the recommended option, how many wait and how long ago they were read

---

### User Story 2008:

- **Summary:** An old reading on the card says it is old
- **Status:** built in 9a49eb572; host-tested (WatchDecisionCardTests); its old card seen in the watch simulator's gallery; not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, with my iPhone out of reach for a while
- **I want** the card to say when its reading is old
- **so that** I never take an old recommendation for a current one

#### Acceptance Criteria:
- **Scenario:** The reading is over an hour old
- **Given:** the card's last reading is over an hour old
- **When:** I see the card
- **Then:** it says "As of" with the reading's age and shows no recommended option

---

### User Story 2049:

- **Summary:** An unchanged decision stays current on the card while the iPhone reads
- **Status:** built in [62bf0edc2](https://github.com/idvorkin/context-grabber/commit/62bf0edc2), [f81fe9a9](https://github.com/idvorkin/context-grabber/commit/f81fe9a9), [4990403a](https://github.com/idvorkin/context-grabber/commit/4990403a) and [867d36ff](https://github.com/idvorkin/context-grabber/commit/867d36ff) (no separate 55-minute wait for the face: every resend above the reserve wakes it); host-tested (WatchGlanceResendTests: the resend at 45 minutes, the card never old while the iPhone reads, nor on the face above the reserve, at most about 32 a day); not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-1yhr

#### Use Case:
- **As** Igor, with the same decision waiting all afternoon
- **I want** the *Top decision* card to keep showing it as current, with its recommended option
- **so that** "As of" means my iPhone really is out of reach, not that nothing changed

#### Acceptance Criteria:
- **Scenario:** The same decision for over an hour
- **Given:** the iPhone in reach and reading the decisions, the same top decision for over an hour, and more than 20 of the day's complication updates left
- **When:** I look at the card on the face
- **Then:** it shows the decision and its recommended option, never "As of", because the iPhone tells the watch again once what it last sent is 45 minutes old, at most one more message about every 45 minutes

---

### User Story 2053:

- **Summary:** A resend keeps 20 of the face's daily updates for real changes
- **Status:** built in [f81fe9a9](https://github.com/idvorkin/context-grabber/commit/f81fe9a9), [4990403a](https://github.com/idvorkin/context-grabber/commit/4990403a) and [867d36ff](https://github.com/idvorkin/context-grabber/commit/867d36ff) (every resend above the reserve wakes the face, about every 45 minutes); host-tested (WatchGlanceResendTests: a resend plain at 20 left, on the complication above that, a real change still on it, and a whole day on the face never "As of" above the reserve); not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-1yhr

#### Use Case:
- **As** Igor, with a Grabber complication on the face and the same decision waiting all day
- **I want** the iPhone's resends to spend only part of the face's 50 complication updates a day
- **so that** a new decision or a new unread chat still wakes the face late in the day

#### Acceptance Criteria:
- **Scenario:** The same top decision told again
- **Given:** a Grabber complication on the face, and the same top decision told again after 45 minutes
- **When:** the iPhone sends it
- **Then:** it wakes the face about every 45 minutes until 20 of the day's complication updates remain (at most 30 a day, fewer when real changes use some), with about 32 resends in all; otherwise it goes as an ordinary message that refreshes the card when the watch app next runs

---

### User Story 2009:

- **Summary:** The card says calmly when nothing waits
- **Status:** built in 9a49eb572; host-tested (WatchDecisionCardTests); its empty card seen in the watch simulator's gallery; not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, with nothing to decide
- **I want** the card to say so plainly
- **so that** an empty card doesn't look broken

#### Acceptance Criteria:
- **Scenario:** None waiting
- **Given:** a reading within the hour with no decisions
- **When:** I see the card
- **Then:** it says "No decisions waiting"

---

### User Story 2010:

- **Summary:** Tapping the card opens that decision
- **Status:** built in 9a49eb572; its link host-tested (WatchDecisionCardTests); the tap not yet seen on a watch (`simctl openurl` fails on watchOS)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, ready to answer
- **I want** a tap on the card to open the decision it shows
- **so that** I am on it with no screen between

#### Acceptance Criteria:
- **Scenario:** Tapping it
- **Given:** the card shows a decision
- **When:** I tap it
- **Then:** the watch opens that decision directly, read afresh
