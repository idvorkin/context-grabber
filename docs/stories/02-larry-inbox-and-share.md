# Feeding Larry: the Inbox and the share card

Sharing anything from another app to Larry: the Inbox that holds it until it goes, and the share card that picks its chat.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 038:

- **Summary:** Share anything to Grabber Native and it waits in my Inbox
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); verified by `InboxTests` (host: newest first, the count, sent and refused leaving it, delete taking the image, an empty note, an unreadable file named not fatal; previews are bounded thumbnails since [8589513](https://github.com/idvorkin/context-grabber/commit/8589513)); the simulator build, the `GRABBER_INBOX_FIXTURE` Inbox and a swipe in the next build turn; sharing from Safari, Notes and Photos in aeroplane mode on the phone still for Igor; any text the share sheet offers (RTF and HTML turned plain) and a copyable reason when a share cannot be read, in [d5095e8](https://github.com/idvorkin/context-grabber/commit/d5095e8); the tile's picture, the raccoon posting a letter (#395): [3efd0b8](https://github.com/idvorkin/context-grabber/commit/3efd0b8), verified by `scripts/native/test-tile-art.sh` (host: transparent, square, filling the tile) and by eye on light and dark; the phone in the next build turn; #673: the card's field is headed *Message*, in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3)
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305), [#395](https://github.com/idvorkin/context-grabber/issues/395) (the tile's picture), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*)
- **Spec:** [Share into Grabber Native, and Larry's inbox](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who comes across things worth talking about all day
- **I want to** share a link, some text or a photo from any app to Grabber Native, with a message
- **so that** it is kept for Larry the moment I see it, even with no signal

#### Acceptance Criteria:
- **Scenario:** Sharing from three apps in aeroplane mode
- **Given:** the phone is in aeroplane mode
- **When:** I share a Safari link, a Notes text and a Photos image to *Grabber Native*, adding a message to one and tapping *Add to Inbox* (*Start a chat* since #438, story 275) each time
- **Then:** each card closes at once, the Inbox lists the three newest first with what each is, the message, the link's site and when, the Inbox tile (the raccoon posting a letter) counts three not yet sent, a swipe deletes one and the count follows, and when I next open the app the log has an `inbox` added line for each with its kind and size but never its content

---

### User Story 039:

- **Summary:** What is in my Inbox reaches Larry, once each
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); verified by `InboxTests` (host: the request per cockpit#63 with the Cockpit's Origin and no token, every answer class, a HEIC as JPEG, an image over the cap made smaller, oldest first and stopping at the first unreachable, an unreadable image refused without asking, a fixture never sent; an item deleted while the send is out is not sent, in [8589513](https://github.com/idvorkin/context-grabber/commit/8589513)); a share made while a send is out goes in one more pass when it ends, in [3bf50ec](https://github.com/idvorkin/context-grabber/commit/3bf50ec); a send over the tailnet from the phone still for Igor; since #438 an item goes to the Cockpit's chat, not its inbox (stories 274, 275); since context-grabber-gp7, one send at a time and the extra pass for a share made meanwhile are `InboxOutboxTests` (host, a held transport); the host test wait was fixed in [33f5b7d8](https://github.com/idvorkin/context-grabber/commit/33f5b7d8). On the host, a 500 ms delay before the second request reproduced the failure with the original wait. The revised test passed with the same delay. A forced one-second timeout reported two of five requests. All 25 repeats of `InboxOutboxTests` passed, and `just test` passed.
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305), bead context-grabber-9lbn (the host test failed under load)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client with things waiting in the Inbox
- **I want to** have them reach Larry's inbox on their own when the phone can reach the Cockpit
- **so that** Larry sees what I shared, the message and when, without me sending anything

#### Acceptance Criteria:
- **Scenario:** Back on the tailnet
- **Given:** three items wait in the Inbox, one of them a HEIC photo
- **When:** I open Grabber Native with the Cockpit reachable
- **Then:** each goes to Larry once, oldest first, and reads *sent to Larry* with the time, the photo arrives as a JPEG, and the log has an `inbox` sent line for each with the Cockpit's answer

---

### User Story 260:

- **Summary:** An item Larry's inbox refuses says why and is never resent
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); verified by `InboxTests` (host: a 4xx answer recorded as refused with the Cockpit's reason and not sent again, an unreadable image refused without asking); the copyable reason on the phone still for Igor; a 408 or 429 no longer counts as refused in [8bdd0381](https://github.com/idvorkin/context-grabber/commit/8bdd0381) (#1452, story 261): host `ChatTests`
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client with something in the Inbox the Cockpit cannot take
- **I want to** see the Cockpit's reason, copyable, instead of it trying forever
- **so that** I can fix it or delete it, and nothing else waits behind it

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses an item
- **Given:** an item waits in the Inbox that the Cockpit will answer with a 4xx that says the item is wrong (too big,
  an unreadable image), not one that says to try later (a timeout reading the upload, or too many at once)
- **When:** I open Grabber Native with the Cockpit reachable
- **Then:** the item reads *Larry's inbox refused it* with the Cockpit's reason, copyable, it is not sent again on later opens, the items after it still go, and the log has an `inbox` refused line with the status and the reason

---

### User Story 261:

- **Summary:** With the Cockpit out of reach, the Inbox waits for the next open
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); #406's wording and the failed-send regression in [7efc955](https://github.com/idvorkin/context-grabber/commit/7efc955); verified by `InboxTests` (host: no answer or a 5xx leaves the item waiting and stops the send, oldest first; a transport failure retains the item and a later success sends it once); off the tailnet on the phone still for Igor; a 408 or 429 on a send waits rather than reads refused (#1452) in [8bdd0381](https://github.com/idvorkin/context-grabber/commit/8bdd0381): host `ChatTests` testATimeoutOrBusyAnswerWaitsRatherThanRefuses and testATimedOutUploadWaitsWithoutHoldingUpTheRestButTooManyStopsThem (rung 1); a slow upload on the phone not yet
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305), [#406](https://github.com/idvorkin/context-grabber/issues/406), [#1452](https://github.com/idvorkin/context-grabber/issues/1452) and [#1453](https://github.com/idvorkin/context-grabber/issues/1453) (a 408 on a photo's upload read as refused, and the photo was lost)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client away from the tailnet
- **I want to** have what I shared wait, not fail
- **so that** it reaches Larry by itself once the phone can reach the Cockpit again

#### Acceptance Criteria:
- **Scenario:** Off the tailnet
- **Given:** three items wait in the Inbox
- **When:** I open Grabber Native with the Cockpit unreachable or answering 5xx
- **Then:** all three stay *Not sent yet*, the log has one `inbox` failed line with the reason and the rest of that send waits, and on the next open with the Cockpit reachable they go, oldest first

- **Scenario:** The Cockpit timed out reading a photo (#1452)
- **Given:** a photo waits in the Inbox, and the Cockpit answers its upload with 408 (it gave up waiting for the
  body, as a 2.2 MB photo on a slow link did on 2026-11-25) or 429 (too many at once)
- **When:** it is sent
- **Then:** it stays *Not sent yet*, never *Larry refused it*, and goes again with the next send; no automatic report
  is filed for it, and the log has the `chat` failed line with the status and the reason
- **And:** after a 408 the items behind it still go in that send, so one photo that keeps timing out never holds up
  the rest; after a 429 the rest of that send waits, like an unreachable Cockpit

---

### User Story 269:

- **Summary:** My Inbox waits offline and sends itself when the network returns
- **Status:** native app only: implemented in [7efc955](https://github.com/idvorkin/context-grabber/commit/7efc955); the retry on a path change after a failed send (Codex on #409) in [22c36ef](https://github.com/idvorkin/context-grabber/commit/22c36ef), and for a change that came while the failing send was out in [77d67d6](https://github.com/idvorkin/context-grabber/commit/77d67d6); a network that comes up on demand (an on-demand VPN) counts as available in [4be2267](https://github.com/idvorkin/context-grabber/commit/4be2267); verified by `InboxSendPolicyTests` and `InboxTests` with the full `just test` (host); the offline line and the send on the network's return on the phone not yet; #565, a failed send tried again on its own while the app is open (30 s doubling to 5 min) in [5a76646](https://github.com/idvorkin/context-grabber/commit/5a76646), verified by `InboxSendPolicyTests` (host) and a simulator build; the `inbox` backoff line on the phone not yet; #633, a refused file goes again on *Send again* in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294), verified by `ChatFileTests` (host); since context-grabber-gp7, the send's timing (waiting for the first path reading, offline skipped, the network's return, a new route's half-second retry, the backoff's 30 s then 60 s and what stops it) is `InboxOutboxTests` (host, an injected clock, timers and transport)
- **Issues:** [#406](https://github.com/idvorkin/context-grabber/issues/406), [#565](https://github.com/idvorkin/context-grabber/issues/565), [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client sharing things away from a network
- **I want to** see that my items have not been sent and have them send when I am back online
- **so that** I trust they are kept without remembering to reopen the app

#### Acceptance Criteria:
- **Scenario:** The network returns with the app running
- **Given:** items wait in the Inbox after losing the network or failing to reach the Cockpit, each reads *Not sent yet* and the tile counts them; while the phone is offline the screen quietly says “No network — these go to Larry when you're back online” without attempting a send
- **When:** the network returns while the app is running, including a tailnet reconnect after a failed send while Wi-Fi or cellular stayed available
- **Then:** the offline line disappears if shown and waiting items send automatically without overlapping sends; a network that comes up on demand (an on-demand VPN) counts as available, so the send is tried and no offline line shows; after a failure (or during the send that then fails), a changed interface or metered/constrained access retries once after a burst settles for half a second, identical updates and an empty Inbox never retry; a failed send leaves its item waiting and counted, and the log records `inbox` offline_skipped, network_back and network_changed events as applicable

- **Scenario:** The Cockpit is away while the app stays open (#565)
- **Given:** the phone is online but the Cockpit is not answering, and a message waits after a send that did not get through
- **When:** the app stays open
- **Then:** the message is tried again on its own after 30 seconds, then a minute, two, four, and every five minutes after that, each wait logged as an `inbox` backoff line; the wait starts over after a send gets through, and the tries stop once nothing waits or the phone goes offline; a refused message is never tried again on its own (a file goes again on *Send again*, story 488)

---

### User Story 275:

- **Summary:** A share with *New chat* ticked starts its own thread with Larry
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: a new thread's title from the note, the text, the link's site or *Photo, <date>*; one `POST /chat` with the item's id), a share itself not yet made on any rung; sharing from Safari on the phone not yet. #587: a new thread is now the card's ticked *New chat* row rather than every share, in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); the tick is the card's own state, not yet seen on any rung, on the phone still for Igor; #673: the card's field is headed *Message*, in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3)
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who shares things worth talking about all day
- **I want to** have a share with *New chat* ticked become its own conversation
- **so that** Larry and I can talk about it on its own thread

#### Acceptance Criteria:
- **Scenario:** Sharing a link
- **Given:** I share a Safari link to *Grabber Native* with the message "worth a read"
- **When:** I tap *Start a chat*
- **Then:** the card closes at once, Chat lists a thread titled "worth a read" under *Not sent yet* until it reaches the Cockpit, and then as a thread whose first message is the link and the message

---

### User Story 277:

- **Summary:** What I shared before Chat is still there, under Earlier shares
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: an item sent before Chat, and a file from before Chat with no thread fields, read as an earlier share); on the phone with its real Inbox not yet
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438)
- **Spec:** [Chat with Larry in Grabber Native — What was in the Inbox](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with things already in the Inbox when Chat arrives
- **I want to** find them, and have the unsent ones go on as chats
- **so that** nothing shared before the change is lost

#### Acceptance Criteria:
- **Scenario:** The first launch with Chat
- **Given:** the Inbox held two items already sent to Larry's inbox and one not yet sent
- **When:** I open Chat
- **Then:** the unsent one goes out as a new thread, and the two sent ones are under *Earlier shares (2)* at the bottom, read-only, each removable with a swipe

---

### User Story 495:

- **Summary:** The share card offers my recent chats beside New chat
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); verified by `ShareThreadsTests` (host: five live chats, the pinned one first, Done and archived left out, read from the chat route) and `ShareCardUITests` (simulator: the fake's pinned chat is listed on a Safari link's card with *New chat* still the choice; [#1620](https://github.com/idvorkin/context-grabber/issues/1620)); the five-chat limit and order are not checked on screen, and a share from Safari on the phone is still for Igor
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing something that belongs to a conversation already going
- **I want to** see my recent chats on the share card
- **so that** I can pick the one it belongs to instead of opening another thread

#### Acceptance Criteria:
- **Scenario:** The card with the Cockpit in reach
- **Given:** I have eight live chats, the always-on one among them, plus a Done chat and an archived one
- **When:** I share a Safari link to *Grabber Native*
- **Then:** the card shows *New chat* ticked and five chats below it, the always-on one first and then newest activity, each with its title and age, and neither the Done nor the archived chat

---

### User Story 496:

- **Summary:** A share goes into the chat I pick, once
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); verified by `ShareThreadsTests` (host: a link and a picture go to that thread's path with the note and the item's id, and no title); the app and the extension build for the simulator; simctl cannot drive a share sheet, so picking a chat on the card and the message landing in the real Cockpit are still for Igor on the phone; #673: the card's field is headed *Message*, in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3)
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who picked a recent chat on the share card
- **I want to** have the shared thing land as that chat's next message
- **so that** Larry reads it in context and no extra thread appears

#### Acceptance Criteria:
- **Scenario:** Sending a link into a chat
- **Given:** the card lists my chat "Should the phone chat poll?" and I wrote the message "worth a read"
- **When:** I tap that chat, then *Send*
- **Then:** the card closes at once, and the app sends one message into that chat holding the link and the message, with no new thread; while it waits it reads *Not sent yet* in the thread, and resending after a lost answer still makes one message

---

### User Story 497:

- **Summary:** With the Cockpit out of reach, the card offers New chat alone and says why
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7), with Retry in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048) and immediate failure display in [bbc365d80](https://github.com/idvorkin/context-grabber/commit/bbc365d80). `ShareThreadsTests` covers failure responses and timeouts on the host. `ShareCardUITests` exercised Retry after a 502 for a Safari link on iPhone 17 and iPad Pro 11-inch simulators. Aeroplane mode, text, picture and file shares on screen, and devices remain unverified.
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587), [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing in aeroplane mode or off the tailnet
- **I want to** still share at once and know why my chats are not listed
- **so that** nothing I share waits on the network and a missing list is not a mystery

#### Acceptance Criteria:
- **Scenario:** The list cannot be read
- **Given:** the Cockpit does not answer, or answers with an error
- **When:** the card's chat list request fails
- **Then:** the card immediately offers *New chat* alone with a selectable reason and *Copy* beside *Retry*, even if the shared item is still loading. Once the item is ready, *Start a chat* closes the card at once and keeps the share on the phone.

---

### User Story 498:

- **Summary:** A share into a chat the Cockpit no longer has stays visible and says why
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); verified by `ShareThreadsTests` (host: a 404 is refused once and never resent, and the list keeps what no thread could show); `ChatNewThreadUITests` still pass on the simulator against the fake Cockpit with the list's wider rule; the row for a gone chat is not yet seen on any rung, on the phone still for Igor
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who shared into a chat that has since gone
- **I want to** see that the share was refused and why
- **so that** it does not disappear into a thread I can never open

#### Acceptance Criteria:
- **Scenario:** The chat has gone
- **Given:** a share waits on the phone for a chat the Cockpit no longer lists
- **When:** the app sends it and the Cockpit answers that it has no such chat
- **Then:** Chat's list shows it under *Not sent yet* with *Larry refused it* and the reason, copyable, it is not sent again, and a swipe deletes it

---

### User Story 499:

- **Summary:** The card never waits for the list, and the list never moves my choice
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7), with the *Message* label in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3) and the typing and selection behavior covered in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048). `ShareCardStateTests` covers Send independence and selection on the host. `ShareCardUITests` exercised typing and selection with a four-second list delay for a Safari link on iPhone 17 and iPad Pro 11-inch simulators. Text, picture and file shares on screen and devices remain unverified.
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*), [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing in a hurry
- **I want to** send as soon as I have the thing on the card, whatever the list is doing
- **so that** a slow Cockpit neither holds me up nor sends my share somewhere I did not choose

#### Acceptance Criteria:
- **Scenario:** The list arrives late
- **Given:** the card is open with *New chat* ticked and the Cockpit has not answered yet
- **When:** the recent chats arrive while I write my message
- **Then:** my words and cursor stay in *Message* and *New chat* stays ticked until I tap something else. Once the shared item is ready, tapping *Start a chat* starts a new chat even while the list is pending.

---

### User Story 543:

- **Summary:** The share card's field says Message
- **Status:** native app only: implemented in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3); verified by the iPhone 17 simulator build of the app and the extension (it compiled; nothing was run then) and since [#1620](https://github.com/idvorkin/context-grabber/issues/1620) by `ShareCardUITests` (simulator: a Safari link's card takes the words in the field named *Message*); the *Optional* placeholder, VoiceOver and a share from Safari on the phone are still for Igor
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673)
- **Spec:** [Chat with Larry in Grabber Native — Sharing in](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page to a chat
- **I want to** see the card's field called *Message*
- **so that** I know what I write lands as a chat message, not a note kept somewhere

#### Acceptance Criteria:
- **Scenario:** Opening the card
- **Given:** I am reading a page in Safari
- **When:** I share it to *Grabber Native*
- **Then:** the card's field is headed *Message* with *Optional* inside it, VoiceOver reads it as *Message*, and the word *note* is nowhere on the card

---

### User Story 544:

- **Summary:** A shared link reaches the message whole, down every path of the card
- **Status:** native app only: implemented before this issue, checked and instrumented in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3); verified by `ShareLinkTests` (host: new chat and a picked chat, with and without words, the whole request body, query and fragment kept, a long message cut only in the title, the log line holding neither link nor words); a share from Safari reaching Larry on the phone still for Igor, the `chat` line's link_in_message settling it
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673)
- **Spec:** [Chat with Larry in Grabber Native — The shared link on the message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sending a page to Larry
- **I want to** have the link to the page on the message every time
- **so that** Larry can go back to the page I meant, whatever else I wrote

#### Acceptance Criteria:
- **Scenario:** One link, each way out of the card
- **Given:** a page shared from Safari at an address with a query and a fragment
- **When:** I send it to *New chat* and then to a picked chat, each with and without a message
- **Then:** all four messages start with the whole address exactly as shared, my words after it when there are any, and the log's `chat` line says link_in_message: true and holds neither the address nor my words

---

### User Story 545:

- **Summary:** The card finds the link however the other app hands it over
- **Status:** native app only: implemented in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3); verified by `ShareLinkTests` (host, with real item providers; three of its tests failed against the card's old logic: a file before the link, a link as words or bytes, and a provider made from a URL answering with bytes on the Mac; also a link as plain words behind a picture or a text, and behind an email address; a link as marked-up text behind a picture, a text or an email address, also driven through the real card source on the Mac); what apps really hand over on the phone not yet seen, the `inbox` added line's share_types will show it
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673)
- **Spec:** [Chat with Larry in Grabber Native — The shared link on the message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing from an app that hands links over its own way
- **I want to** get the link all the same
- **so that** the card never says it can't read a share that had a link in it

#### Acceptance Criteria:
- **Scenario:** A file attachment ahead of the link
- **Given:** an app shares a file first and a web link after it
- **When:** the card opens
- **Then:** the card previews the web link, the message carries it, and the `inbox` added line's share_types names what the app offered

- **Scenario:** A link as words, behind something else
- **Given:** an app shares a picture or a line of text first, and after it a web link as plain words or as marked-up text whose words are the link
- **When:** the card opens
- **Then:** the card previews the web link and the message carries it

- **Scenario:** An address that is not a web link
- **Given:** an app shares an email address first and a web link after it
- **When:** the card opens
- **Then:** the card previews the web link and the message carries it; shared with no web link, the email address is the link as before

---

### User Story 546:

- **Summary:** Speaking a message on the share card
- **Status:** changed 2026-11-22 (#1135): the card's own mic button is gone, since iOS refused the share extension the microphone on every tap (the iPad, 2026-11-11 and twice on 2026-11-22, both permissions allowed), and the keyboard's dictation key speaks the message, in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); verified by the host rung (`just native-test`: format and lint, the card is not compiled there) and the simulator rung's Xcode build of the share extension; speaking with the keyboard's key on the phone not yet. Before: native app only: a mic button on the card's *Message* field, the problem report's dictation, implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet: Apple's guidance is that an app extension cannot use the microphone (an iMessage app excepted), so the first tap on the phone settles whether it can. Stopping, sending, cancelling and a refusal are stories 555–558
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673), [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135) (the card's mic: *Voice input could not start*, avfaudio error 2003329396, on every tap)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page with my hands full
- **I want to** say my message on the card instead of typing it
- **so that** what I think about the page goes with it without typing

#### Acceptance Criteria:
- **Scenario:** Saying the message
- **Given:** the share card is open on a page from Safari
- **When:** I tap the keyboard's dictation key in the *Message* field and speak
- **Then:** my words appear in the *Message* field after anything I typed, and nothing is sent until I tap *Start a chat* or *Send*; the field has no mic button of its own, and the card never asks for the microphone or speech recognition

---

### User Story 555:

- **Summary:** Stopping the share card's dictation
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** a tap on the stop button to end the recording
- **so that** I can read and fix the message before it goes

#### Acceptance Criteria:
- **Scenario:** Stopping
- **Given:** the card is listening
- **When:** I tap the stop button
- **Then:** the last words settle in the field, the mic button comes back, and the field takes typing again

---

### User Story 556:

- **Summary:** Sending from the share card while it listens
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** *Start a chat* or *Send* to work while the card is still listening
- **so that** I do not have to stop the recording first

#### Acceptance Criteria:
- **Scenario:** Sending while it listens
- **Given:** the card is listening and some words are in the field
- **When:** I tap *Start a chat* or *Send*
- **Then:** the share goes with the words heard so far, the recording stops, and the card closes

---

### User Story 557:

- **Summary:** Closing the share card while it listens
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** *Cancel*, or a swipe down, to stop the recording
- **so that** nothing keeps listening after the card has gone

#### Acceptance Criteria:
- **Scenario:** Cancelling while it listens
- **Given:** the card is listening
- **When:** I tap *Cancel* or swipe the card away
- **Then:** the recording stops, the card closes and nothing is kept

---

### User Story 558:

- **Summary:** The share card says why it cannot listen
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** a copyable line when the card cannot listen
- **so that** one paste shows what stopped it, and I can still type the message

#### Acceptance Criteria:
- **Scenario:** The phone will not let the card listen
- **Given:** a permission is off, or iOS refuses the card the microphone
- **When:** I tap the mic button
- **Then:** a line under the field says what stopped it, with a *Copy error* button whose copy names where it stopped, the build and both permissions' state, and I can still type the message and send it

---

### User Story 559:

- **Summary:** The share card recommends the chat this link started
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: a link sent as a new chat is remembered with the chat it started, that chat is recommended for the same link and listed first within the five, even from past the fifth place, and the `offered` log field names it); the card is not compiled on the host, and simctl cannot drive a share sheet, so the row on the card is not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page again with a second thought
- **I want to** have the chat my first share of that link started recommended on the card
- **so that** the follow-up lands where Larry already has the page instead of in a twin chat

#### Acceptance Criteria:
- **Scenario:** Sharing the same link again an hour later
- **Given:** an hour ago I shared a Safari link as a new chat, the app sent it, and that chat is still live
- **When:** I share the same link to *Grabber Native* again
- **Then:** that chat is the first row under *New chat*, above the always-on chat, with *Same link* under its title, *New chat* is still ticked, and one tap on the row then *Send* puts the share in that chat

---

### User Story 740:

- **Summary:** The same page is recognised however the other app dressed its address
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: `http` and `https`, capitals in the site, `www.`, a trailing slash, a `#` part, the order after the `?` and tracking tags all give one page; another path, port, site, `?v=` or `#/` route gives another, and `si` is a tag only on YouTube and Spotify); not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page from an app that tags its links
- **I want to** have the card recognise the page I already shared whatever was added to its address
- **so that** a tracking tag or a trailing slash does not hide the chat it belongs to

#### Acceptance Criteria:
- **Scenario:** The second share carries tracking tags
- **Given:** a live chat I started an hour ago from `https://idvork.in/eulogy`
- **When:** I share `http://www.idvork.in/eulogy/?utm_source=share#roles`
- **Then:** the card recommends that chat, where sharing `https://idvork.in/eulogy/roles` would recommend none

---

### User Story 741:

- **Summary:** A link's chat is recommended for eight hours, and only while it is live
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: a chat started eight hours ago is recommended and one a little older is not; a Done or gone chat is not; the phone's note of a start is not read past eight hours and is dropped the next time the app comes to the front; text, a picture and an unread list recommend nothing); not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a link I shared yesterday
- **I want to** be offered a fresh chat once the old one has gone cold or been closed
- **so that** a new look at a page is not steered into yesterday's conversation

#### Acceptance Criteria:
- **Scenario:** The chat is older than eight hours
- **Given:** a chat I started from a link nine hours ago, still live
- **When:** I share the same link again
- **Then:** the card shows *New chat* and my recent chats as usual, no row is marked *Same link*, and no line says why

---

### User Story 742:

- **Summary:** Of several chats one link started, the newest live one is recommended
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: of three chats from one link the most recently started live one is chosen, a newer Done one passed over); not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who started more than one chat from the same link today
- **I want to** have only the latest of them recommended
- **so that** the card points at the conversation I am most likely still in

#### Acceptance Criteria:
- **Scenario:** Two chats from one link
- **Given:** I started a chat from a link five hours ago and another from the same link two hours ago, both live
- **When:** I share that link again
- **Then:** the chat from two hours ago is the first row and the only one marked *Same link*

---

### User Story 1745:

- **Summary:** Share a file of any type to Grabber Native and it waits in my Inbox under its own name
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c); verified by `ChatFileTests` (host: copied in under its own name and sent with its name, a failed copy keeps no item) and `ShareLinkTests` (host: a text file is never read for a link), and the simulator build (rung 2 build); sharing from Files on the phone still for Igor
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who gets PDFs, voice memos, spreadsheets and zips from other people and apps
- **I want to** share one file of any type from the share sheet to Grabber Native, with a message
- **so that** Larry sees the file itself, not just my description of it

#### Acceptance Criteria:
- **Scenario:** Sharing a file from Files
- **Given:** a PDF, an audio file, a zip or a text file such as a CSV in Files
- **When:** I share it to *Grabber Native*, add a message and tap *Start a chat*
- **Then:** the card showed the file's name and size with a document icon, it closes at once, and the Inbox has one
  file item under that name with my message; a share that also offers a link, an image or text that is not a file keeps that instead

---

### User Story 1746:

- **Summary:** A shared file reaches Larry under its name, whatever its type
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c); verified by `ChatFileTests` (host: the upload carries `X-Attachment-Name`, any name percent-encoded); the Cockpit keeping unknown types is Larry's side of the contract
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who shared a file the Cockpit has no preview for
- **I want** the file to go to Larry with its original name
- **so that** he can keep it as a download and knows what it is

#### Acceptance Criteria:
- **Scenario:** Sending a file the Cockpit does not recognise
- **Given:** a shared `.m4a` or `.zip` waiting in the Inbox
- **When:** the app sends it
- **Then:** it is uploaded with its original name beside the bytes, and the chat message carries it

---

### User Story 1747:

- **Summary:** A file too big for the Cockpit is refused on the share card
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c); verified by `ChatFileTests` (host: too big, empty or unreadable judged before reading) and the simulator build (rung 2 build); the card on the phone still for Igor
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client sharing a big file
- **I want to** be told on the card that it is over the cap
- **so that** I don't wait for a file that can never arrive

#### Acceptance Criteria:
- **Scenario:** A file too big for the Cockpit
- **Given:** a file over 100 MB that is not a picture
- **When:** I share it to *Grabber Native*
- **Then:** the card says its size and the 100 MB cap, selectable with *Copy*, *Start a chat* stays disabled, and
  nothing is kept

---

### User Story 1748:

- **Summary:** A shared file the Cockpit refuses stays on the phone
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c), on the refusal of stories 487–488; verified by `ChatFileTests` (host: a refused document keeps its bytes and can go again)
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who shared a file of a type the Cockpit does not take
- **I want** the file kept with the reason
- **so that** I can send it again once the Cockpit takes it

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses the file's type
- **Given:** a shared file waiting in the Inbox and a Cockpit that does not take its type
- **When:** the app sends it
- **Then:** it reads *The Cockpit can't take …* with the reason, and the file stays on the phone with *Send again*

---

### User Story 1788:

- **Summary:** The share card opens ready to type
- **Status:** native app only: implemented in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048); verified by `ShareCardUITests` (iPhone 17 and iPad Pro 11-inch simulators: a Safari link; the keyboard is up with no tap). Text, picture and file shares use the same field and were not driven; not on a device yet
- **Issues:** [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing something with a thought about it
- **I want to** start typing the moment the card appears
- **so that** the thought goes down before I lose it

#### Acceptance Criteria:
- **Scenario:** The card appears
- **Given:** I share a link, some text, a picture or a file
- **When:** the card comes up, the chats still being read
- **Then:** the cursor is in *Message*, the first thing on the card, and the keyboard is up

### User Story 1789:

- **Summary:** A late list of chats leaves my typing alone
- **Status:** native app only: implemented in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048); verified by `ShareCardStateTests` (host) and `ShareCardUITests` (iPhone 17 and iPad Pro 11-inch simulators, the list held four seconds); not on a device yet
- **Issues:** [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client typing while the Cockpit is slow
- **I want to** keep typing as the chats arrive
- **so that** nothing is lost and no word goes elsewhere

#### Acceptance Criteria:
- **Scenario:** The list arrives while I type
- **Given:** the card is open, I am typing, and the Cockpit takes four seconds
- **When:** the chats appear
- **Then:** my words are all there, the next letter lands in *Message*, and *New chat* is still ticked

### User Story 1790:

- **Summary:** I can ask for the chats again
- **Status:** native app only: implemented in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048); verified by `ShareCardStateTests` (host) and `ShareCardUITests` (iPhone 17 and iPad Pro 11-inch simulators, after a 502); not on a device yet
- **Issues:** [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client whose chats could not be listed
- **I want to** retry from the card
- **so that** I don't have to share again to pick a chat

#### Acceptance Criteria:
- **Scenario:** Retry after a failure
- **Given:** the card says the chats could not be read, and the Cockpit is back
- **When:** I tap *Retry*
- **Then:** the chats are listed and my words are still in *Message*
