# Feeding Larry: chat threads and the list

Talking with Larry in threads: starting one by keyboard or voice, the list, reading, archiving, skills, and what a held message or thread offers.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 262:

- **Summary:** Start a new chat with the keyboard or dictation
- **Status:** native app only: implemented in [c5a4025](https://github.com/idvorkin/context-grabber/commit/c5a4025); verified by `InboxDraftTests` and the full `just test` (host); the sheet, dictation and pasting on the phone not yet; #424: the + is a floating button in the lower right in [066dae4](https://github.com/idvorkin/context-grabber/commit/066dae4); verified by `just test` (host) and the simulator build; on the phone not yet. #536: the + opens a new thread with the ordinary bar instead of a sheet in [ca6fe3d](https://github.com/idvorkin/context-grabber/commit/ca6fe3d); verified by `ChatNewThreadUITests` (simulator: the + opens an empty *New chat* thread with the bar, its mic and Paste image, and no sheet); sending from it on the phone not yet. #637: the + no longer floats, it sits in a bar below the list beside the voice button, in [dd6c94d](https://github.com/idvorkin/context-grabber/commit/dd6c94d); verified by `ChatArchiveUITests` (simulator); on the phone not yet. #685: the + floats over the list again, beside the voice button, in [dd5d9ef8](https://github.com/idvorkin/context-grabber/commit/dd5d9ef8); verified by `ChatArchiveUITests` (simulator: chat suite 34 passed; one swipe test failed on the suite's slow first launch, then passed 3 of 3 alone); on the phone not yet.; the + opening the ordinary bar with the keyboard up is now checked at the end of `ChatNewThreadUITests`' voice-button test, the focus rule in `ChatNewThreadScreenTests` (host), bead `context-grabber-t8i`; #1365: the + opening a new chat again is story 1607
- **Issues:** [#405](https://github.com/idvorkin/context-grabber/issues/405), [#424](https://github.com/idvorkin/context-grabber/issues/424), [#536](https://github.com/idvorkin/context-grabber/issues/536), [#637](https://github.com/idvorkin/context-grabber/issues/637), [#685](https://github.com/idvorkin/context-grabber/issues/685), [#1365](https://github.com/idvorkin/context-grabber/issues/1365)
- **Spec:** [Chat with Larry in Grabber Native — A new chat](../superpowers/specs/2026-10-25-native-chat-design.md); [Adding from inside the app](../superpowers/specs/2026-10-17-native-share-inbox-design.md#adding-from-inside-the-app)

#### Use Case:
- **As** Larry's client capturing something worth discussing
- **I want to** tap Chat's + and type, or use the keyboard's dictation or the chat mic, in a new thread
- **so that** I can start a conversation with Larry without leaving the app or learning a second screen

#### Acceptance Criteria:
- **Scenario:** Starting a new chat
- **Given:** Chat is open, empty or populated, with one large round + fixed at the lower right, and no toolbar +
- **When:** I tap the fixed +, enter text by typing or dictation, and tap Send
- **Then:** an empty thread titled *New chat* opened with the ordinary bar and the keyboard up; my message shows at once as *Not sent yet*, is kept on the phone and sent to Larry, the thread takes that message's first line as its title, and once the Cockpit has it this screen is the live thread

- **Scenario:** Leaving without sending
- **Given:** I tapped + and wrote nothing, or wrote and did not send
- **When:** I go back to the list
- **Then:** no thread was started
---

### User Story 263:

- **Summary:** Keep writing in the chat I just started
- **Status:** native app only: Add another implemented in [c5a4025](https://github.com/idvorkin/context-grabber/commit/c5a4025); #536: replaced by the new thread's own bar in [ca6fe3d](https://github.com/idvorkin/context-grabber/commit/ca6fe3d) (simulator: the bar is there; the hold-back until the first message lands on the phone not yet)
- **Issues:** [#405](https://github.com/idvorkin/context-grabber/issues/405), [#536](https://github.com/idvorkin/context-grabber/issues/536)
- **Spec:** [Chat with Larry in Grabber Native — A new chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client capturing something worth discussing
- **I want to** stay in the new chat after its first message and add the next thought
- **so that** I can capture several thoughts in a row

#### Acceptance Criteria:
- **Scenario:** The next message in a new chat
- **Given:** I sent the first message of a new chat
- **When:** I write the next one
- **Then:** the bar has emptied and stays up; once the first message has reached Larry the next one sends into the same thread; until then the bar says the next goes once the first reaches Larry, and nothing I wrote is lost
---

### User Story 265:

- **Summary:** An empty draft cannot be added
- **Status:** native app only: implemented in [c5a4025](https://github.com/idvorkin/context-grabber/commit/c5a4025); verified by `InboxDraftTests` (host); on the phone not yet
- **Issues:** [#405](https://github.com/idvorkin/context-grabber/issues/405)
- **Spec:** [Adding from inside the app](../superpowers/specs/2026-10-17-native-share-inbox-design.md#adding-from-inside-the-app)

#### Use Case:
- **As** Larry's client capturing something worth discussing
- **I want to** be stopped from adding a blank item
- **so that** nothing empty reaches Larry

#### Acceptance Criteria:
- **Scenario:** Adding only whitespace
- **Given:** a new chat is open (#536: the + opens a thread, not a sheet)
- **When:** I enter only spaces or new lines
- **Then:** Send stays disabled and nothing is saved

---

### User Story 266:

- **Summary:** Leaving a new chat unsent saves nothing
- **Status:** native app only: implemented in [c5a4025](https://github.com/idvorkin/context-grabber/commit/c5a4025); on the phone not yet
- **Issues:** [#405](https://github.com/idvorkin/context-grabber/issues/405)
- **Spec:** [Adding from inside the app](../superpowers/specs/2026-10-17-native-share-inbox-design.md#adding-from-inside-the-app)

#### Use Case:
- **As** Larry's client capturing something worth discussing
- **I want to** back out of a new chat
- **so that** a half-formed thought does not reach Larry

#### Acceptance Criteria:
- **Scenario:** Cancelling a draft
- **Given:** a new chat (#536) holds text or a pasted image, not sent
- **When:** I go back to the list
- **Then:** no thread is started and nothing is sent

---

### User Story 267:

- **Summary:** A failed save keeps the draft
- **Status:** native app only: implemented in [c5a4025](https://github.com/idvorkin/context-grabber/commit/c5a4025); verified by `InboxDraftTests` (host); on the phone not yet
- **Issues:** [#405](https://github.com/idvorkin/context-grabber/issues/405)
- **Spec:** [Adding from inside the app](../superpowers/specs/2026-10-17-native-share-inbox-design.md#adding-from-inside-the-app)

#### Use Case:
- **As** Larry's client capturing something worth discussing
- **I want to** keep what I wrote when the save fails
- **so that** I can try again without retyping

#### Acceptance Criteria:
- **Scenario:** Saving fails
- **Given:** a new chat's bar (#536) holds text or a pasted image
- **When:** I tap Send and the message cannot be written
- **Then:** the bar keeps the draft intact and a copyable error explains why

---

### User Story 272:

- **Summary:** My conversations with Larry are a list of threads, the ones he answered marked
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: the list as the Cockpit serves it, newest first, a failed answer read as no list), `sim-smoke.sh` against `scripts/native/fake-cockpit.py` and simulator screenshots (the list, the unread dot); against the real Cockpit once cockpit#64 is merged
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who talks to him about several things at once
- **I want to** open *Chat* and see each conversation, the ones with a reply I have not read marked
- **so that** I can pick up any of them without Telegram

#### Acceptance Criteria:
- **Scenario:** Opening Chat
- **Given:** the Cockpit has chat threads, one with a reply from Larry I have not read
- **When:** I tap the *Chat* tile
- **Then:** every thread is listed newest activity first, after the pinned one (story 316), with its title, who said the last thing and what, and when; the unread one is marked; finished ones fold under *Done (n)* by the Cockpit's own rule; and the tile counts unread threads plus my messages not yet sent

---

### User Story 273:

- **Summary:** A thread reads like a chat and keeps up by itself
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: messages with receipts and images, the seen request, an attachment address only for a ref the Cockpit mints), `sim-smoke.sh` (a link opens the thread, it is read and marked seen) and simulator screenshots (bubbles, links); on the phone not yet; the Cockpit's receipt ladder in [be0c46c](https://github.com/idvorkin/context-grabber/commit/be0c46c) (#630), verified by `ChatTests` (host: decoding and glyphs) and a simulator build; the glyphs not yet seen on a screen
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438), [#630](https://github.com/idvorkin/context-grabber/issues/630)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client in the middle of a conversation
- **I want to** see my messages and his as bubbles that update while I watch
- **so that** it feels like talking, not refreshing a page

#### Acceptance Criteria:
- **Scenario:** Reading a thread
- **Given:** a thread with my messages, Larry's replies and an image
- **When:** I open it
- **Then:** mine are on the right and his on the left, oldest at the top, opening at the newest; links are tappable and the image shows inline and full screen on a tap; under each of mine is *sent*, 👀 once the Cockpit has it, 🫡 once it is with Larry, or 🏆 with his note once it is done (a state this build doesn't know reads as 👀); and the thread reads as read here and on the laptop

---

### User Story 274:

- **Summary:** What I write in a thread waits on the phone and reaches Larry once
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: the message to its thread's path with its id and the app as source, an image uploaded first and named by its ref), `InboxTests` (oldest first), `sim-smoke.sh` (one `POST /chat/<key>`, the text never in the log); the phone's copy dropped once the thread shows it in the review round, not yet verified on any rung; a send over the tailnet from the phone once cockpit#64 is merged; the bar emptied after a send with the keyboard up for the next ([46ca1f7](https://github.com/idvorkin/context-grabber/commit/46ca1f7), #449) verified by a simulator UI test since gone (typed, sent, the field empty, focused and Send disabled, the next message typed straight on); simulator typing does not reproduce the phone's leftover text, so on the phone not yet, where its `bar_after_send` line will say; bead `context-grabber-t8i` folds that check into `ChatNewThreadUITests`' first-message test (the field empty, the keyboard up, the next words in with no tap), and Send disabled on an empty bar into `ChatNewThreadScreenTests` (host)
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438), [#449](https://github.com/idvorkin/context-grabber/issues/449)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client typing or dictating on a bad connection
- **I want to** send a message, with a pasted picture if I like, and trust it arrives exactly once
- **so that** nothing I say is lost or doubled

#### Acceptance Criteria:
- **Scenario:** Sending
- **Given:** a thread is open
- **When:** I type or dictate a message, optionally paste an image, and tap send
- **Then:** it appears at once marked *Not sent yet* and the field is empty with the keyboard still up for my next message, so the text is never left behind to be sent twice; it goes to the Cockpit, and then reads *sent* with Larry woken once; once the thread shows it from the Cockpit, the phone keeps no copy of it or its picture

---

### User Story 276:

- **Summary:** A reply from Larry notifies me while the app is closed
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: only a new unread reply from Larry is due, once); the background check, the notification and its tap only on the phone, not yet; a tapped notification no longer crashes the app ([aede196](https://github.com/idvorkin/context-grabber/commit/aede196), #610, the delegate's completion on the main thread): simulator build only, a notification tap to try on the phone
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438), [#609](https://github.com/idvorkin/context-grabber/issues/609), [#610](https://github.com/idvorkin/context-grabber/issues/610)
- **Spec:** [Chat with Larry in Grabber Native — Hearing back](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who leaves the app after writing to him
- **I want to** be told when he answers
- **so that** I do not need Telegram to know there is a reply

#### Acceptance Criteria:
- **Scenario:** Larry answers while the app is away
- **Given:** I allowed notifications when I first sent a message, and the app is in the background
- **When:** Larry replies and iOS next runs the app's background check (it decides when; minutes to hours)
- **Then:** one notification per thread, *Larry*, the thread's title and the reply's first line; tapping it opens that thread

---

### User Story 278:

- **Summary:** With the Cockpit out of reach, Chat says why and keeps what I wrote
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by simulator screenshots (*Not sent yet*, the copyable error with the Cockpit down); on the phone not yet
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client whose laptop is asleep or off the tailnet
- **I want to** see that Chat could not reach the Cockpit, and why
- **so that** I know my messages are safe and the problem is not on the phone

#### Acceptance Criteria:
- **Scenario:** The Cockpit out of reach
- **Given:** the phone is online but the Cockpit does not answer
- **When:** I open Chat
- **Then:** a copyable line says the chats could not be read and why, and what I wrote that has not gone yet is still listed under *Not sent yet*; with no network at all the quiet offline line shows instead

---

### User Story 279:

- **Summary:** Larry's reply appears in the open thread while I watch
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by a simulator screenshot (Larry's reply appearing without a refresh); a thread that cannot be read logs once per spell in the review round, not yet verified on any rung; on the phone not yet
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client waiting on his answer
- **I want to** see it arrive in the thread I have open
- **so that** it feels like talking, not refreshing a page

#### Acceptance Criteria:
- **Scenario:** Larry answers while I watch
- **Given:** the thread is open
- **When:** Larry replies
- **Then:** his reply appears within a few seconds with no pull or tap, and the thread stays read; if the thread cannot be read, a copyable line says why

---

### User Story 839:

- **Summary:** A Chat read I stopped or that was overtaken shows nothing
- **Status:** native app only: implemented in [f3190178](https://github.com/idvorkin/context-grabber/commit/f3190178); verified by `ChatReadOrderTests` (host) and the Mac build; on the phone not yet
- **Issues:** bead `context-grabber-exg6`
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client moving in and out of Chat while it reads
- **I want to** see only the newest answer, and no problem for a read I walked away from
- **so that** a red line means the Cockpit really failed, and the list and the thread never step back in time

#### Acceptance Criteria:
- **Scenario:** A read stopped or overtaken
- **Given:** the chat list or an open thread is being read, and the app coming to the front, a closed thread, a send, the poll or an answered card reads it again
- **When:** I leave the list or the thread before its read is answered, or an older read finishes after a newer one
- **Then:** no problem appears for the read that was stopped, and the list or the thread shows the newest read that finished; an older answer or problem never replaces it

---

### User Story 300:

- **Summary:** A message sent offline goes once when the network returns; a refused one says why
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: a refused upload refusing the message, an unreachable Cockpit stopping the run) and `InboxTests` (a failure kept for later, a deleted one never sent); never sent twice across a lost answer rests on the Cockpit's dedupe by id (cockpit#64, not merged) and is not verified on any rung; on the phone not yet; #565, *The Cockpit isn't answering* on the list, the thread and a waiting message in [5a76646](https://github.com/idvorkin/context-grabber/commit/5a76646), verified by `ChatTests` (host: a timeout is the Cockpit away, a 503 is not) and a simulator build; on the phone not yet; #633, a refused file kept to go again in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294), verified by `ChatFileTests` (host); #632, a refusal names the skill it came from in [50b4df2](https://github.com/idvorkin/context-grabber/commit/50b4df2), see story 517.
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438), [#565](https://github.com/idvorkin/context-grabber/issues/565), [#633](https://github.com/idvorkin/context-grabber/issues/633), [#632](https://github.com/idvorkin/context-grabber/issues/632)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client typing on a bad connection
- **I want to** have what I wrote go by itself once the network is back, and hear why if Larry refuses it
- **so that** nothing I say is lost, doubled or silently dropped

#### Acceptance Criteria:
- **Scenario:** Offline or refused
- **Given:** no network, or the Cockpit refuses the message (too big, an unreadable image)
- **When:** I send
- **Then:** offline it stays *Not sent yet* and goes by itself when the network returns, never twice even if an answer was lost; refused it says *Larry refused it* (on a skill's thread, the skill's name, story 517) with the reason, copyable, and is never sent again on its own (a file says it is kept and offers *Send again*, stories 487, 488); a long press deletes it

- **Scenario:** The Cockpit isn't answering (#565)
- **Given:** the phone is online but the Cockpit times out or cannot be reached
- **When:** I open Chat or a thread, or a message I wrote tries to go
- **Then:** the list and the thread say *The Cockpit isn't answering — your messages are kept and go when it does*, copyable, with the underlying reason; a waiting message reads *Not sent yet · the Cockpit isn't answering*; the *No network* line is only for the phone being offline, and a Cockpit that answers with an error keeps its plain reason

---

### User Story 301:

- **Summary:** The + starts a new thread with Larry
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `sim-smoke.sh` (a message written for a new thread, through the `GRABBER_CHAT_SEND` hook, goes up as one `POST /chat` with the app as source and its first line as the title, the text never in the log) and a simulator screenshot (a new thread written while the Cockpit was down went up when it came back); on the phone not yet. #536: the + opens a new thread with the ordinary bar instead of a sheet in [ca6fe3d](https://github.com/idvorkin/context-grabber/commit/ca6fe3d), each first-message attempt its own message in [8202fec](https://github.com/idvorkin/context-grabber/commit/8202fec); verified by `ChatNewThreadTests` (host) and `ChatNewThreadUITests` (simulator, against the fake Cockpit); on the phone not yet; bead `context-grabber-t8i`: where a Send goes, the hold-back line and the title are `ChatNewThreadScreenTests` (host); the typed first Send stays in `ChatNewThreadUITests`
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438), [#536](https://github.com/idvorkin/context-grabber/issues/536)
- **Spec:** [Chat with Larry in Grabber Native — A new chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with something new to talk about
- **I want to** start a conversation from Chat itself
- **so that** a new subject does not get buried in an old thread

#### Acceptance Criteria:
- **Scenario:** Starting one from the +
- **Given:** Chat is open
- **When:** I tap + and send a message from the new thread's bar
- **Then:** a new thread is started, titled with the message's first line, and the same screen becomes that thread once the Cockpit has it; the next message goes into it, and another new thread is another tap of +

---

### User Story 302:

- **Summary:** A reply I have already read, a Done thread, or what was waiting at install never notifies
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8), the Done thread and the first check in the review round; verified by `ChatTests` (host: one already read elsewhere is not due, a Done thread is not, the first check with nothing recorded raises none); the background check on the phone not yet
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438)
- **Spec:** [Chat with Larry in Grabber Native — Hearing back](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who reads Larry on the laptop too
- **I want to** be notified only of replies I have not seen
- **so that** a notification always means something new

#### Acceptance Criteria:
- **Scenario:** Already read
- **Given:** I read the reply on the laptop, the app showed it, the thread is Done, or it was waiting before the app's first background check
- **When:** the background check runs
- **Then:** nothing is notified for it

---

### User Story 303:

- **Summary:** I speak a message in a thread and read the words before I send them
- **Status:** native app only: implemented with Deepgram in [2015662](https://github.com/idvorkin/context-grabber/commit/2015662), moved to the problem report's Apple dictation with the five-minute cap in [f040853](https://github.com/idvorkin/context-grabber/commit/f040853), with the microphone picker; verified by `ChatVoiceTests`, `ChatVoiceClockTests` and `ChatVoiceWordsTests` (host: the five-minute limit and its line, the recording clock, a timer that dies with its recording, a thread's words taken by that thread only) and ChatVoiceUITests, a simulator test since gone (Settings asks for no Deepgram key because that section is gone from the code; on the simulator: the thread's mic and its microphone picker are there and ready); speaking on the phone not yet; #544: the microphone picker is a full-width row a finger tall, as the problem report's is, in [442e0a5](https://github.com/idvorkin/context-grabber/commit/442e0a5); host `just native-test`; the simulator's ChatVoiceUITests and the phone not yet; #546: a Send mid-recording stops it, so no words come back into the emptied bar, in [84e4f70](https://github.com/idvorkin/context-grabber/commit/84e4f70); no automated test (the decision lives in the app target); on the phone not yet; #625: the mic moved beside Send in [f52d9dd](https://github.com/idvorkin/context-grabber/commit/f52d9dd); verified by ChatVoiceUITests on the iPhone 17 simulator, where it measures the order, the gap and the 44-point targets; the iPad and a finger on it are still to try; #559: a chat recording holds the microphone against the problem report, in [080fbf7](https://github.com/idvorkin/context-grabber/commit/080fbf7); host `just native-test` and a simulator compile; dictating on the phone not yet.; since [1101e05d](https://github.com/idvorkin/context-grabber/commit/1101e05d) who has the microphone is one floor ([spec](../superpowers/specs/2026-11-10-microphone-floor-design.md)): a tap asks it, a call takes it from the recording, the report's dictation waits for it, verified on the Linux rung (host tests, `AudioFloorTests`); the train's simulator pass on native/larry-train-1110 (iPhone 17, 2026-11-10: the Mac build and the UI tests green); the phone pending; #822: words handed over twice are kept once, BugKit 0.3.13 in [a3b49f6](https://github.com/idvorkin/context-grabber/commit/a3b49f6); verified by BugKit's tests (bug-kit #113/#114) and the host rung here; the simulator and dictating on the phone not yet; since story 770 the thread bar's mic, its place beside Send, the 44-point targets and the picker opening are checked in `ChatNewThreadUITests.testTheVoiceButtonOpensANewChatWithItsMicTapped`, on the new chat's bar, which is the thread's, and ChatVoiceUITests is gone; #1165: each microphone change while it records is logged with why and what changed, and the stop line with the state it stopped in, in [3a9762d4](https://github.com/idvorkin/context-grabber/commit/3a9762d4); verified by the lint and host rungs (`just native-test`) and the Mac build; the route itself is the phone's to show (a recording on a headset, then the phone locked); #1165: the screen kept awake while it records (Igor's decision, 2026-11-22; a mitigation, the stop's cause still waits on the route_change line) in [8d683c38](https://github.com/idvorkin/context-grabber/commit/8d683c38); verified by `ChatVoiceAwakeTests` (host: on at the start, off at the stop, never on without a start, someone else's hold left alone) and the Mac build; the simulator rung owed (the simulator stack was wedged on 2026-11-22; the hold is not visible to a UI test); the screen staying lit and the recording outliving the auto-lock time are the phone's to show; #1398: a route change mid-recording no longer stops it (BugKit 0.3.18, idvorkin/bug-kit#143) in [cad21e04](https://github.com/idvorkin/context-grabber/commit/cad21e04); verified by BugKit's dictation tests (33 host tests, the new rule tests included), the host rung here (`just test`), the Mac build and the iPad Pro 11-inch (M5) simulator's chat UI tests (36 tests and the smoke, the voice button and call-holds-the-mic tests among them); a real route change on the phone or iPad is still to try; another app taking the microphone stops it with the copyable line and files no report (BugKit 0.3.22) in [f8b022de](https://github.com/idvorkin/context-grabber/commit/f8b022de) and its follow-up on branch `native/bugkit-0.3.22` (chat and the board); verified by the Mac build; a real interruption on the phone or iPad is still to try
- **Issues:** [#559](https://github.com/idvorkin/context-grabber/issues/559), [#448](https://github.com/idvorkin/context-grabber/issues/448), [#544](https://github.com/idvorkin/context-grabber/issues/544), [#546](https://github.com/idvorkin/context-grabber/issues/546), [#625](https://github.com/idvorkin/context-grabber/issues/625), [#822](https://github.com/idvorkin/context-grabber/issues/822) (on-device dictation handed over the words twice with no space; BugKit 0.3.13 keeps them once), [#1165](https://github.com/idvorkin/context-grabber/issues/1165) (a recording on a Bluetooth headset stopped with *The microphone changed* 85 s in, about 50 s after the phone locked; the log could not say what changed, so the route is now logged; the cause waits for the next one; idvorkin/bug-kit#133; then, by Igor's decision, the screen is kept awake while it records), [#1398](https://github.com/idvorkin/context-grabber/issues/1398), [#1411](https://github.com/idvorkin/context-grabber/issues/1411), [#1412](https://github.com/idvorkin/context-grabber/issues/1412) (dictation died about a second in when the route moved from AirPods to USB audio: BugKit rebuilt the engine only in the first second; idvorkin/bug-kit#142, fixed in BugKit 0.3.18), [#1592](https://github.com/idvorkin/context-grabber/issues/1592), [#1593](https://github.com/idvorkin/context-grabber/issues/1593), [#1606](https://github.com/idvorkin/context-grabber/issues/1606) (an app taking the microphone mid-recording filed a bug by itself)
- **Spec:** [Chat with Larry in Grabber Native — Speaking a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with my hands busy or more to say than I want to type
- **I want to** tap a mic in the thread, talk, and get my words in the message
- **so that** I can say it as fast as I think and still fix it before Larry reads it

#### Acceptance Criteria:
- **Scenario:** Speaking a message
- **Given:** no call is live
- **When:** I tap the mic in a thread, speak, and tap it again
- **Then:** it shows red with the seconds while it records, my words appear in the field as I speak, once each, after anything I typed, transcribed by the same Apple dictation the problem report uses; nothing is sent until I tap Send

- **Scenario:** A problem report during a recording (#559)
- **Given:** I'm recording a message in a thread
- **When:** I shake to report a problem
- **Then:** the recording keeps going with its words intact, and the report's mic is off, as it is during a call, until I stop recording; if the recording ends with the report still open, the mic comes back at my next keystroke

- **Scenario:** The audio route changes mid-recording (#1398)
- **Given:** I'm recording a message in a thread, or talking on the board's mic
- **When:** the audio route changes at any point (AirPods connect or drop, a USB microphone is plugged in, the input changes format)
- **Then:** the recording keeps going on the new input with the words so far kept; it stops, with a copyable line saying why, only if the microphone can't be restarted or the route keeps flapping (3 restarts within 10 s)

- **Scenario:** One microphone, one holder
- **Given:** I'm recording a message in a thread
- **When:** a call with Larry starts, or (on an iPad, once the board asks too, #821) I tap the board's mic beside the thread
- **Then:** the call takes the microphone: the recording stops with its words kept and a line saying the call took it; the board's mic does not start while the recording goes on, and says another recording has it

- **Scenario:** The mic sits by Send (#625)
- **Given:** a thread or a new chat is open, on iPhone or iPad
- **When:** I look at the bar
- **Then:** the mic is immediately beside Send, at the trailing edge after the field, each at least 44 points in both directions, and each tap does what it did

- **Scenario:** Choosing the microphone
- **Given:** a thread is open, nothing is recording, and the row is visible under the rules in [story 1716](02-larry-decisions.md#user-story-1716)
- **When:** I tap the *Microphone* row above the field (the whole row, a full finger tall, #544) and choose *Find microphones*, then a microphone
- **Then:** the row names it and my next recording uses it; *Automatic* follows the phone's route; the pick stays after a relaunch; during a recording or a live call the picker cannot be changed

- **Scenario:** Nothing to transcribe, or no way to
- **Given:** a recording where nothing was heard, speech recognition or the microphone declined, or a call with Larry live
- **When:** I tap the mic
- **Then:** the field stays as it was, and a line says why: which permission is off, or that the call has the mic; a call that starts mid-recording stops it, keeps the words already in the field, and its sound is never changed

- **Scenario:** Interrupted mid-recording
- **Given:** I am recording a message in a thread, or talking on the board's mic
- **When:** a phone call, Siri or another app taking the microphone interrupts
- **Then:** the recording stops, what I said so far in a thread stays in the field for me to read (never sent), a copyable line says the microphone was interrupted and to tap the mic to go on, and no problem report is filed

- **Scenario:** The screen stays awake while I speak (#1165)
- **Given:** I am recording a message and I put the phone down
- **When:** the auto-lock time passes, and later the recording ends (I tap stop, send, leave the thread, a call takes the mic, it is interrupted, or it reaches 5:00)
- **Then:** the screen does not auto-lock while it records, and auto-lock is back as soon as it ends; if the Gym Timer or breathing was already keeping the screen awake, it still is; the side button still locks the phone

- **Scenario:** Sending while it records (#546)
- **Given:** I am recording a message and its words are in the field
- **When:** I tap Send
- **Then:** what the field held is sent, the recording stops, the bar empties and stays empty — no words come back into it — and the session log has a `chat_voice` line with action `dropped`, why `sent`

- **Scenario:** Five minutes at most
- **Given:** I am recording a message
- **When:** the clock reaches 5:00
- **Then:** the recording stops on its own and my words settle into the field exactly as if I had tapped stop (never sent), a quiet line under the bar says *Stopped at 5 minutes.*, and the session log has a `chat_voice` line with action `capped`

- **Scenario:** The log
- **Given:** I record a message
- **When:** I read the session log
- **Then:** `chat_voice` lines say when it started and stopped (and why it stopped early), never my words; each microphone change while it records is a line saying why iOS changed it, the microphone before and after, and whether the phone was locked, and the stop line says the same of the moment it stopped (#1165); a `keep_awake` line says when auto-lock was held off at the start and given back at the stop

---

### User Story 305:

- **Summary:** While I speak a message in a thread, a meter shows how loud I am
- **Status:** native app only: BugKit's live input level under the microphone row, in [5e0cbda](https://github.com/idvorkin/context-grabber/commit/5e0cbda) on BugKit 0.3.11; verified by a simulator build; the meter moving with my voice on the phone not yet
- **Issues:** [#531](https://github.com/idvorkin/context-grabber/issues/531)
- **Spec:** [Chat with Larry in Grabber Native — Speaking a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message instead of typing it
- **I want to** see my voice move a level meter while I record, as the problem report shows it
- **so that** I know the microphone hears me, and not too loudly, before I find out from the words

#### Acceptance Criteria:
- **Scenario:** Seeing how loud I am
- **Given:** I am recording a message in a thread
- **When:** I speak, softly and then loudly
- **Then:** the thin bar under the microphone row fills with my voice, green, orange near the top where it would clip, the same meter the problem report shows. The track stays empty whenever it is visible and I am idle.

---

### User Story 307:

- **Summary:** Archive a chat with a swipe, and undo it
- **Status:** native app only: implemented in [61e7f30](https://github.com/idvorkin/context-grabber/commit/61e7f30), a list read racing an archive in [88a194c](https://github.com/idvorkin/context-grabber/commit/88a194c), reading a thread no longer un-archiving it in [efd55da](https://github.com/idvorkin/context-grabber/commit/efd55da); verified by host tests (`ChatTests`: the archived field, the request, the answers) and the simulator (`ChatArchiveUITests` against the fake Cockpit); the simulator re-run since the request gained its `Content-Type` in [9ff3ded](https://github.com/idvorkin/context-grabber/commit/9ff3ded) (the whole `ChatArchiveUITests` class, at [17633333](https://github.com/idvorkin/context-grabber/commit/17633333)); against the real Cockpit on the iPad not yet; bead `context-grabber-t8i`: the row moving at once, a refusal putting it back, Undo and the five seconds, and a list read racing a change are `ChatArchiverTests` (host, run on Linux), with the real swipe and Undo kept in `ChatArchiveUITests`; since [a1bc4765](https://github.com/idvorkin/context-grabber/commit/a1bc4765) the `ChatArchiverTests` host tests wait for each request and each five-second wait on a signal from their fakes, not a count of yields (bead context-grabber-lzhm), verified on the host: with every request held back 50 ms in order, the old waits failed 15 of 34 tests and the new ones passed all 34; since [17633333](https://github.com/idvorkin/context-grabber/commit/17633333) (bead context-grabber-q6ly): with rows above it (the outbox's *Not sent yet*) the row sat under the floating buttons and the test's swipe, starting right of the row's middle, pressed the voice button instead, so the test scrolls the row clear of them first, as he would; verified on the simulator with three unsent Inbox items seeded, failing before and passing after (the whole class, 7 of 7, twice).
- **Issues:** [#589](https://github.com/idvorkin/context-grabber/issues/589), [#591](https://github.com/idvorkin/context-grabber/issues/591), bead context-grabber-lzhm (the host tests counted yields and could race a loaded host), bead context-grabber-q6ly (the swipe under the floating buttons pressed the voice button, not the row)
- **Spec:** [Chat with Larry in Grabber Native — Archiving](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a long list of chats
- **I want to** archive a finished one with a swipe, and take it back if I slipped
- **so that** the list holds only what is still open, the same on the phone and the Cockpit

#### Acceptance Criteria:
- **Scenario:** Swipe to archive, and undo
- **Given:** an open thread in the list
- **When:** I swipe it left, tap *Archive*, then tap *Undo* within five seconds
- **Then:** it folds under *Done* with *Archived "title"* and *Undo* showing, and *Undo* puts it back in the live list

---

### User Story 308:

- **Summary:** Archive a chat from inside it
- **Status:** native app only: implemented in [61e7f30](https://github.com/idvorkin/context-grabber/commit/61e7f30); verified by the simulator (`ChatArchiveUITests` against the fake Cockpit); not re-run since the request gained its `Content-Type` in [9ff3ded](https://github.com/idvorkin/context-grabber/commit/9ff3ded); against the real Cockpit on the iPad not yet; bead `context-grabber-t8i`: the menu's rules are `ChatArchiverTests` (host), and the menu archiving and going back stays in `ChatArchiveUITests`; since the Inbox's All / New row put *Done* below the screen, the test scrolls down to it (bead context-grabber-zlfl), passing on the simulator 2026-11-21
- **Issues:** [#589](https://github.com/idvorkin/context-grabber/issues/589), [#591](https://github.com/idvorkin/context-grabber/issues/591), bead context-grabber-zlfl, bead context-grabber-eu7u (the menu-row tap racing the menu animation)
- **Spec:** [Chat with Larry in Grabber Native — Archiving](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a long list of chats
- **I want to** archive a thread from its ⋯ menu when I've finished reading it
- **so that** I am done with it without going back to find its row

#### Acceptance Criteria:
- **Scenario:** From inside the thread
- **Given:** I am reading a thread
- **When:** I open ⋯ and tap *Archive chat*
- **Then:** I am back on the list with the thread under *Done*

---

### User Story 309:

- **Summary:** Bring an archived chat back
- **Status:** native app only: implemented in [61e7f30](https://github.com/idvorkin/context-grabber/commit/61e7f30), and a thread the Cockpit still calls done going back under *Done* in the PR's review fix; verified by the simulator (`ChatArchiveUITests` against the fake Cockpit: the swipe and the menu); not re-run since the request gained its `Content-Type` in [9ff3ded](https://github.com/idvorkin/context-grabber/commit/9ff3ded); against the real Cockpit on the iPad not yet; bead `context-grabber-t8i`: the unarchive and its list read are `ChatArchiverTests` (host); the swipe under Done stays in `ChatArchiveUITests`, and Unarchive from the menu is no longer tapped on the simulator (the same call, host-tested)
- **Issues:** [#589](https://github.com/idvorkin/context-grabber/issues/589), [#591](https://github.com/idvorkin/context-grabber/issues/591)
- **Spec:** [Chat with Larry in Grabber Native — Archiving](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a long list of chats
- **I want to** unarchive a thread I archived
- **so that** a chat I still need returns to the live list

#### Acceptance Criteria:
- **Scenario:** Unarchive from the list or the thread
- **Given:** an archived thread under *Done*
- **When:** I swipe it left and tap *Unarchive*, or tap *Unarchive chat* in its ⋯ menu
- **Then:** it is back in the live list, unless the Cockpit still calls it done by its own rule, when it stays under *Done* and offers *Archive chat*

---

### User Story 310:

- **Summary:** A refused archive says why
- **Status:** native app only: implemented in [61e7f30](https://github.com/idvorkin/context-grabber/commit/61e7f30), and one change at a time per thread in the PR's review fix; the answers verified by host tests (`ChatTests`); the refusal on screen not yet verified: the fake Cockpit never refuses a thread it has
- **Issues:** [#589](https://github.com/idvorkin/context-grabber/issues/589), [#591](https://github.com/idvorkin/context-grabber/issues/591)
- **Spec:** [Chat with Larry in Grabber Native — Archiving](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a long list of chats
- **I want to** know when an archive or unarchive did not take
- **so that** the list never lies about where a thread is

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses
- **Given:** the Cockpit refuses or cannot be reached
- **When:** I archive or unarchive a thread, from the list or from inside it
- **Then:** it goes back where it was and a copyable problem says why, on the screen I am on, until my next archive or a pull to refresh


---

### User Story 311:

- **Summary:** Archive several chats at once
- **Status:** native app only: implemented in [9027855](https://github.com/idvorkin/context-grabber/commit/9027855); verified on the simulator by `ChatArchiveUITests` against the fake Cockpit; the real Cockpit not yet; #685: *Archive (N)* sits below the floating buttons, clear of them, on the #685 branch after review, with an assertion added to `ChatArchiveUITests` that has not run yet (the pipeline is host-only); bead `context-grabber-t8i`: the ticks, *Archive (N)*, Cancel and one Undo for the batch are `ChatArchiverTests` (host); real ticks, *Archive (2)* clear of the buttons and its Undo stay in `ChatArchiveUITests`
- **Issues:** [#599](https://github.com/idvorkin/context-grabber/issues/599), [#685](https://github.com/idvorkin/context-grabber/issues/685)
- **Spec:** [Native chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man with a list full of finished chats
- **I want to** tick several and archive them with one tap
- **so that** I can clear the list without swiping each one

#### Acceptance Criteria:
- **Scenario:** Several together
- **Given:** the chat list shows live threads
- **When:** I tap *Select*, tick two, and tap *Archive (2)*, below the floating buttons and clear of them
- **Then:** both fold under *Done*, the list says *Archived 2 chats* with *Undo* for five seconds, and *Undo* brings both back

---

### User Story 312:

- **Summary:** Larry proposes that a chat looks done
- **Status:** native app only: implemented in [9027855](https://github.com/idvorkin/context-grabber/commit/9027855); verified on the simulator by `ChatArchiveUITests` against the fake Cockpit; Larry's mark on the real Cockpit not yet (he agreed `looks_done` and is building it); bead `context-grabber-t8i`: what Review ticks and its line are `ChatArchiverTests` (host); the tap path is `sim-smoke.sh`'s `GRABBER_CHAT_SELECT` check
- **Issues:** [#599](https://github.com/idvorkin/context-grabber/issues/599)
- **Spec:** [Native chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man who forgets to close chats
- **I want to** see which ones Larry thinks are finished and approve them together
- **so that** the list stays clear, and nothing is closed behind my back

#### Acceptance Criteria:
- **Scenario:** Reviewing the proposals
- **Given:** Larry has marked a thread as looking done
- **When:** I open the chat list
- **Then:** the row says *Looks done*, the thread stays where it is, and a line at the top says *1 chat looks done* with *Review*

---

### User Story 313:

- **Summary:** Cancel leaves Select with nothing archived
- **Status:** native app only: implemented in [9027855](https://github.com/idvorkin/context-grabber/commit/9027855); verified on the simulator by `ChatArchiveUITests` against the fake Cockpit; the real Cockpit not yet; bead `context-grabber-t8i`: `ChatArchiverTests` (host)
- **Issues:** [#599](https://github.com/idvorkin/context-grabber/issues/599)
- **Spec:** [Native chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man who ticked more than he meant to
- **I want to** back out of Select
- **so that** nothing is archived until I say so

#### Acceptance Criteria:
- **Scenario:** Changing my mind
- **Given:** I have ticked threads
- **When:** I tap *Cancel*
- **Then:** nothing is archived, and the rows open their threads again

---

### User Story 314:

- **Summary:** Approve what Larry proposed, keeping any I choose
- **Status:** native app only: implemented in [9027855](https://github.com/idvorkin/context-grabber/commit/9027855); verified on the simulator by `ChatArchiveUITests` against the fake Cockpit; Larry's mark on the real Cockpit not yet (he agreed `looks_done` and is building it); bead `context-grabber-t8i`: what Review ticks and the one-tap archive are `ChatArchiverTests` (host); the taps are `sim-smoke.sh`'s `GRABBER_CHAT_SELECT` check; #1098: the unticked proposals are turned down on *Archive (N)*, implemented in [2abe843c](https://github.com/idvorkin/context-grabber/commit/2abe843c), verified on the host by `ChatLooksDoneDeclinedTests` and the Mac build, the phone not yet
- **Issues:** [#599](https://github.com/idvorkin/context-grabber/issues/599), [#1098](https://github.com/idvorkin/context-grabber/issues/1098)
- **Spec:** [Native chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man who forgets to close chats
- **I want to** untick any proposal I disagree with and archive the rest
- **so that** Larry's judgement stays a proposal I approve

#### Acceptance Criteria:
- **Scenario:** Approving
- **Given:** I tapped *Review*
- **When:** I untick any I want to keep and tap *Archive (N)*
- **Then:** the ticked ones fold under *Done* with *Undo*, and the rest stay live without *Looks done*, so the next *Review* doesn't offer them again (#1098); *Cancel* turns nothing down

---

### User Story 823:

- **Summary:** Review shows only the chats that look done
- **Status:** native app only: implemented in [b2867e90](https://github.com/idvorkin/context-grabber/commit/b2867e90) (bead context-grabber-szom); verified on the host by `ChatArchiverTests` (Review opens on Recommendations, only what looks done shows, *Nothing looks done* when none is left), the Mac build, and the simulator by `ChatArchiveUITests.testReviewShowsOnlyRecommendationsAndTicksSurviveTheSwitch` against the fake Cockpit; the phone and the real Cockpit not yet
- **Issues:** bead context-grabber-szom
- **Spec:** [Native chat — Reviewing only what looks done](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man approving Larry's proposals to close chats
- **I want to** see only the chats he thinks are finished while I review them
- **so that** the proposals aren't lost among every other live chat

#### Acceptance Criteria:
- **Scenario:** Reviewing the recommendations
- **Given:** two live chats look done and others don't
- **When:** I tap *Review*
- **Then:** the switch at the top reads *Recommendations*, only those two show, both ticked, and *Archive (2)* archives them

---

### User Story 1138:

- **Summary:** Open a chat while ticking, and come back to the same ticks
- **Status:** native app only: implemented in [4e573f98](https://github.com/idvorkin/context-grabber/commit/4e573f98); verified on the host (`just native-test`), the Mac build (`just native-build-mac`) and the iPad simulator (iPad Pro 11-inch (M5)) by `ChatArchiveUITests.testAChatOpenedWhileTickingComesBackToTheSameTicks` against the fake Cockpit, the class green; the iPhone simulator and the phone not yet (no iPhone runs during the whiteboard work)
- **Issues:** [#1258](https://github.com/idvorkin/context-grabber/issues/1258)
- **Spec:** [Native chat — Reading a chat before archiving it](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man reviewing which chats to archive
- **I want to** open one to see what it says, then come back to my ticks
- **so that** I archive only what I've checked, without starting the review again

#### Acceptance Criteria:
- **Scenario:** Peeking at a chat while ticking
- **Given:** I tapped *Review* or *Select* and ticked a chat
- **When:** I press and hold a row and tap *Open chat*, or tap the arrow at its end, then tap *Back*
- **Then:** the chat opened as it would from the list, and back on the list I am still ticking, on the same side of the switch, with the same ticks and the same *Archive (N)*; opening it ticked or unticked nothing

---

### User Story 824:

- **Summary:** Switch between the recommendations and every chat without losing a tick
- **Status:** native app only: implemented in [b2867e90](https://github.com/idvorkin/context-grabber/commit/b2867e90) (bead context-grabber-szom); verified on the host by `ChatArchiverTests` (Select opens on All, ticks survive the switch, *Archive (N)* takes the hidden tick), the Mac build, and the simulator by `ChatArchiveUITests.testReviewShowsOnlyRecommendationsAndTicksSurviveTheSwitch` against the fake Cockpit; the phone not yet
- **Issues:** bead context-grabber-szom
- **Spec:** [Native chat — Reviewing only what looks done](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man reviewing Larry's proposals who spots another chat to close
- **I want to** switch to every live chat, tick it too, and archive them all in one tap
- **so that** one review clears everything I'm done with

#### Acceptance Criteria:
- **Scenario:** Ticks survive the switch
- **Given:** I tapped *Review*, or *Select*, which opens on *All*
- **When:** I switch to *All*, tick another chat, and switch back to *Recommendations*
- **Then:** every tick I made is still there, *Archive (N)* counts the chat ticked under *All* though it isn't shown, and archiving takes all of them

---

### User Story 1120:

- **Summary:** Turn down a chat Larry thinks looks done
- **Status:** native app only: implemented in [2abe843c](https://github.com/idvorkin/context-grabber/commit/2abe843c) (#1098); verified on the host by `ChatLooksDoneDeclinedTests` and the Mac build; the simulator and the phone not yet
- **Issues:** [#1098](https://github.com/idvorkin/context-grabber/issues/1098)
- **Spec:** [Native chat — Turning a proposal down](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man who disagrees with Larry that a chat is finished
- **I want to** take his *Looks done* off it with a swipe
- **so that** the proposals I've already said no to stop asking for my attention

#### Acceptance Criteria:
- **Scenario:** Saying not done
- **Given:** a live chat says *Looks done* and the line at the top says *1 chat looks done*
- **When:** I swipe its row from the leading edge and tap *Not done*
- **Then:** the row loses *Looks done*, the line at the top goes, the chat stays live where it was, and the next *Review* doesn't offer it

---

### User Story 1121:

- **Summary:** A turned-down chat looks done again only when Larry proposes it again
- **Status:** native app only: implemented in [2abe843c](https://github.com/idvorkin/context-grabber/commit/2abe843c) (#1098); verified on the host by `ChatLooksDoneDeclinedTests` and the Mac build; the simulator and the phone not yet
- **Issues:** [#1098](https://github.com/idvorkin/context-grabber/issues/1098)
- **Spec:** [Native chat — Turning a proposal down](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man who turned down one of Larry's proposals
- **I want to** see it again only if Larry proposes it again later
- **so that** my no sticks, and his next judgement still reaches me

#### Acceptance Criteria:
- **Scenario:** A new proposal after the old one was cleared
- **Given:** I turned down a chat's *Looks done*, and it stays turned down across launches while the Cockpit still carries that proposal
- **When:** I write in it, which clears Larry's proposal, and Larry later marks it as looking done again
- **Then:** the row says *Looks done* again and the line at the top counts it

---

### User Story 1122:

- **Summary:** A board's thread has *Board* in its top bar, back to the board
- **Status:** native app only: implemented in [2833e9b0](https://github.com/idvorkin/context-grabber/commit/2833e9b0) (#1091); verified on the host by `ChatThreadBoardTests` (the newest board message names it, else this device's record; none for a thread with no board), the Mac build, and the simulator (rung 2, iPhone 17, 2026-11-21) by `ChatImageUITests.testABoardsThreadHasBoardInItsBarBackToTheBoard` against the fake Cockpit; the iPad and the phone not yet; a board drawn here opening at once in [4933b0ba](https://github.com/idvorkin/context-grabber/commit/4933b0ba) (#1137)
- **Issues:** [#1091](https://github.com/idvorkin/context-grabber/issues/1091), [#1137](https://github.com/idvorkin/context-grabber/issues/1137), bead context-grabber-dbku
- **Spec:** [Native chat — A board's thread opens its board](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man who left his board for its thread with *Open in Chat*
- **I want to** tap *Board* in the thread's top bar
- **so that** I am back on the board as it is now, and from its *Back* on every board, without hunting for a picture to zoom

#### Acceptance Criteria:
- **Scenario:** Back to the board from its thread
- **Given:** a thread holds a message sent from a board that iCloud or this device holds, or this device started the thread from one of its boards
- **When:** I open the thread and tap *Board*
- **Then:** a board drawn on this device opens at once, another device's after iCloud is asked, with what is on it now, sliding in over the thread with no home or boards list on the way, and its *Back* comes back to the thread (bead context-grabber-dbku)

---

### User Story 1124:

- **Summary:** A thread with no board has no *Board* in its top bar
- **Status:** native app only: implemented in [2833e9b0](https://github.com/idvorkin/context-grabber/commit/2833e9b0) (#1091); verified on the host by `ChatThreadBoardTests` (none for a thread with no board) and on the simulator (rung 2, iPhone 17, 2026-11-21) by `ChatImageUITests.testAThreadWithNoBoardHasNoBoardInItsBar` against the fake Cockpit; the iPad and the phone not yet
- **Issues:** [#1091](https://github.com/idvorkin/context-grabber/issues/1091)
- **Spec:** [Native chat — A board's thread opens its board](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man reading a thread that never came from a board
- **I want to** see no *Board* in its top bar
- **so that** the bar never offers a way to a board that isn't there

#### Acceptance Criteria:
- **Scenario:** A thread with no board
- **Given:** a thread with no message from a board, which no board of this device started
- **When:** I open it
- **Then:** its top bar has no *Board*

---

### User Story 1123:

- **Summary:** *Board* on a thread whose board can't be opened says why and keeps the thread
- **Status:** native app only: implemented in [2833e9b0](https://github.com/idvorkin/context-grabber/commit/2833e9b0) (#1091); verified on the simulator (rung 2, iPhone 17, 2026-11-21) by `ChatImageUITests.testBoardOnAThreadWhoseBoardIsMissingSaysSoAndTheThreadStays` against the fake Cockpit (a board no device has); a board deleted on another device, or a drawing that fails to come down, not yet; a missing board's problem within about five seconds however slowly iCloud answers in [ce9c111a](https://github.com/idvorkin/context-grabber/commit/ce9c111a) (context-grabber-4qel), verified on the host by `BoardFindTests` (the wait cut short while the sync runs on) and the Mac build; the simulator (rung 2: `ChatImageUITests` on the iPhone and iPad, `WhiteboardRowDeleteUITests`, and a session log with a forced `icloud: no_answer`) owed once the simulators work
- **Issues:** [#1091](https://github.com/idvorkin/context-grabber/issues/1091), bead context-grabber-4qel
- **Spec:** [Native chat — A board's thread opens its board](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man tapping *Board* on an old board's thread
- **I want to** be told when the board can't be opened
- **so that** I stay in the thread and never land on a blank or old board by mistake

#### Acceptance Criteria:
- **Scenario:** A board that can't be opened
- **Given:** the thread's board was deleted, isn't on this device even after asking iCloud, or its latest drawing didn't come down
- **When:** I tap *Board*
- **Then:** the button reads *Looking for the board…* while it asks, for no more than about five seconds however slowly iCloud answers, then a copyable problem at the top of the thread says so (and that iCloud hadn't answered, when it hadn't), and the thread stays open

---

### User Story 834:

- **Summary:** Show only the chats with a reply I haven't read
- **Status:** native app only: implemented in [f4889234](https://github.com/idvorkin/context-grabber/commit/f4889234), [81c5d6d4](https://github.com/idvorkin/context-grabber/commit/81c5d6d4) and [d7c83910](https://github.com/idvorkin/context-grabber/commit/d7c83910) (bead context-grabber-qp3m); verified on the host by `ChatArchiverTests` (an open chat stays in New while read, New shows only live chats with an unread reply, the pinned one only when unread, no *Done* fold, *No new messages*, Review's switch while ticking) and the Mac build; `ChatArchiveUITests.testNewHidesWhatIsReadAndIsRememberedAcrossALaunch` and `testAChatOpenedFromNewStaysOpenAndHasLeftNewOnceBack` (a chat opened from New stays open while read) pass on the simulator (rung 2, iPhone 17, 2026-11-21, main 0228020e); the phone not yet
- **Issues:** bead context-grabber-qp3m
- **Spec:** [Native chat — Only the new messages](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man with a long chat list and a few new replies in it
- **I want to** switch the list to only the chats with something new
- **so that** I read what's waiting without scanning every row for the unread mark

#### Acceptance Criteria:
- **Scenario:** Switching to New
- **Given:** two live chats have a reply I haven't read and others don't
- **When:** I switch the list to *New*
- **Then:** only those two show, in the list's order, with no *Done* fold; after I open one and come back only the other is left; with none left the list says *No new messages*, and *All* shows every chat again

---

### User Story 835:

- **Summary:** The list remembers New or All on each device
- **Status:** native app only: implemented in [f4889234](https://github.com/idvorkin/context-grabber/commit/f4889234) and [81c5d6d4](https://github.com/idvorkin/context-grabber/commit/81c5d6d4) (bead context-grabber-qp3m); what is remembered and that anything else restores as *All* verified on the host by `ChatArchiverTests`, and the Mac build; the relaunch is `ChatArchiveUITests.testNewHidesWhatIsReadAndIsRememberedAcrossALaunch`, passing on the simulator (rung 2, iPhone 17, 2026-11-21); the phone not yet
- **Issues:** bead context-grabber-qp3m
- **Spec:** [Native chat — Only the new messages](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man who prefers to see only what's new on his phone
- **I want to** find the list as I left it the next time I open the app
- **so that** I don't switch it back every time

#### Acceptance Criteria:
- **Scenario:** Coming back to the app
- **Given:** I switched the list to *New* on this device
- **When:** I quit the app and open Chat again
- **Then:** the list is still on *New*; another device keeps its own choice

---

### User Story 838:

- **Summary:** A chip names the machine that started or posts in a chat
- **Status:** native app only: implemented in [beeba2d7f](https://github.com/idvorkin/context-grabber/commit/beeba2d7f) (the header half; rows already showed the Cockpit's chip); verified by `ChatThreadHeaderChipsTests` (host) and on the simulator against the live Cockpit (thread igor2-88g.1711, a machine-started thread with no agent rows, shows the purple *MacBook Pro* chip under its title). Confirmed 2026-12-06 (Larry: option A): the machine chip is the Cockpit's (Cockpit story 360), which also gives it to a thread a machine started (`started_by_machine`, his change); rows show it (stories 1705, 1707) and the open chat's header shows it with story 1798
- **Issues:** bead context-grabber-p5s4, bead context-grabber-l0g1
- **Spec:** [Native chat — Which machine started a chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man whose computers start chats with Larry, and post in them, on their own
- **I want to** see which machine is behind a chat, on its row and inside it
- **so that** I can tell a machine's chat from one I started without opening it

#### Acceptance Criteria:
- **Scenario:** A chat a machine started or posts in
- **Given:** the Cockpit gives one chat the machine chip *MacBook Pro*, and another chat I started has no machine in it
- **When:** I open the chat list, and then the first chat
- **Then:** its row and its header show one chip reading *MacBook Pro*; the chat I started has no chip; no chat shows
  two chips for one machine

---

### User Story 315:

- **Summary:** A batch that partly fails says which and why
- **Status:** native app only: implemented for #599; the problem's text verified on the host by `ChatTests`; a refusal in a batch not yet driven on the simulator or the phone
- **Issues:** [#599](https://github.com/idvorkin/context-grabber/issues/599)
- **Spec:** [Native chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man archiving several chats at once
- **I want to** see every chat that didn't archive and why
- **so that** no refusal is hidden behind a later one

#### Acceptance Criteria:
- **Scenario:** Some refused
- **Given:** I tapped *Archive (N)* or *Undo* for several chats
- **When:** the Cockpit refuses or doesn't answer for two of them
- **Then:** those two go back where they were and one copyable problem names both with their reasons

---

### User Story 316:

- **Summary:** One always-on chat with Larry pinned at the top
- **Status:** native app only: implemented in [542ad39](https://github.com/idvorkin/context-grabber/commit/542ad39), on the Cockpit's pinned thread (cockpit `ace4083`); verified on the simulator by `ChatArchiveUITests` against the fake Cockpit; on the devices not yet; bead `context-grabber-t8i`: no swipe, no tick and no menu for the pinned thread are `ChatArchiverTests` (host); its place on top and its VoiceOver label stay in `ChatArchiveUITests`
- **Issues:** [#598](https://github.com/idvorkin/context-grabber/issues/598)
- **Spec:** [Native chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As a** man with something to tell Larry and no thread to put it in
- **I want to** find one chat always at the top of the list
- **so that** I can drop anything into it without starting a new thread

#### Acceptance Criteria:
- **Scenario:** The pinned thread
- **Given:** the Cockpit has a pinned thread, even one with no messages
- **When:** I open the chat list
- **Then:** it is first, with a pin and *Drop anything here* until it has a message; it opens and takes messages like any thread, has no swipe to archive and no tick in *Select*, never says *Looks done*, and its screen has no ⋯ menu; with only this thread live, *Select* is off

---

### User Story 317:

- **Summary:** A board picture in a thread jumps to that board as it is now
- **Status:** native app only: implemented in [f37d267](https://github.com/idvorkin/context-grabber/commit/f37d267), a board drawn here opening at once in [4933b0ba](https://github.com/idvorkin/context-grabber/commit/4933b0ba) (#1137, story 1137); verified on the simulator against the fake Cockpit (the jump); a board that comes down from iCloud on the jump, and sending `board` from the app (another branch), not yet
- **Issues:** [#603](https://github.com/idvorkin/context-grabber/issues/603), [#1137](https://github.com/idvorkin/context-grabber/issues/1137), bead context-grabber-dbku
- **Spec:** [Chat with Larry in Grabber Native — A thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client looking at an old picture of a whiteboard in a thread
- **I want to** zoom in on it and tap *Jump to board*
- **so that** I am on the board as it is now, not looking at a stale screenshot

#### Acceptance Criteria:
- **Scenario:** A picture from a board
- **Given:** a thread holds a picture sent from a whiteboard that iCloud or this device holds
- **When:** I tap the picture, then *Jump to board*
- **Then:** the full-size view goes down and the board slides in over the thread with what is on it now (at once for a board drawn on this device, after asking iCloud for another device's), with no home or boards list on the way; *Back* on the board comes back to the thread, and no full-size view is left in the way (bead context-grabber-dbku)

---

### User Story 318:

- **Summary:** A picture that didn't come from a board has no jump
- **Status:** native app only: implemented in [f37d267](https://github.com/idvorkin/context-grabber/commit/f37d267); verified on the simulator against the fake Cockpit
- **Issues:** [#603](https://github.com/idvorkin/context-grabber/issues/603)
- **Spec:** [Chat with Larry in Grabber Native — A thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client zooming in on any other picture in a thread
- **I want to** see only *Done*
- **so that** no button offers a board that doesn't exist

#### Acceptance Criteria:
- **Scenario:** A picture with no board
- **Given:** a thread holds a picture that didn't come from a board
- **When:** I tap it
- **Then:** it opens full size as ever, with *Done* and no *Jump to board*

---

### User Story 319:

- **Summary:** A jump to a board that can't be opened says why and keeps the picture
- **Status:** native app only: implemented in [f37d267](https://github.com/idvorkin/context-grabber/commit/f37d267); verified on the simulator against the fake Cockpit (a board no device has); a board deleted on another device, or a drawing that fails to come down, not yet; since story 770 why a board can't open is `BoardIndexTests.testABoardThatCantOpenSaysWhy` on the host, and a link to a board no device has is checked on the simulator by `WhiteboardRowDeleteUITests` (the chat suite's own copy of that check was removed); a missing board's problem within about five seconds however slowly iCloud answers in [ce9c111a](https://github.com/idvorkin/context-grabber/commit/ce9c111a) (context-grabber-4qel), verified on the host by `BoardFindTests` (the wait cut short while the sync runs on) and the Mac build; the simulator (rung 2: `ChatImageUITests` on the iPhone and iPad, `WhiteboardRowDeleteUITests`, and a session log with a forced `icloud: no_answer`) owed once the simulators work
- **Issues:** [#603](https://github.com/idvorkin/context-grabber/issues/603), bead context-grabber-4qel
- **Spec:** [Chat with Larry in Grabber Native — A thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client jumping to a board from an old picture
- **I want to** be told when the board can't be opened as it is now
- **so that** I keep the picture and never land on a blank or old board by mistake

#### Acceptance Criteria:
- **Scenario:** A board that can't be opened
- **Given:** the picture's board was deleted, isn't on this device even after asking iCloud, or its latest drawing didn't come down
- **When:** I tap *Jump to board*
- **Then:** within about five seconds however slowly iCloud answers, a copyable problem says so over the picture (and that iCloud hadn't answered, when it hadn't), which stays open until I close it

---

### User Story 1137:

- **Summary:** A jump to a board drawn on this device is quick
- **Status:** native app only: implemented in [4933b0ba](https://github.com/idvorkin/context-grabber/commit/4933b0ba) (#1137); verified on the host by `BoardFindTests` (this device's board here opens without asking, another device's or one not here asks, a jump asks once), the Mac build, and the simulator (rung 2, iPhone 17 and iPad Pro 11-inch (M5), 2026-11-22) by `ChatImageUITests.testAPictureFromABoardJumpsToIt`, whose session log shows `find` icloud: own_here in 1 ms, then just_asked as the boards came up, and the picture's cover down in 29 ms (577 ms on the iPad before); another device's board through a real iCloud, and the iPad, not yet; the board coming up as soon as the thread has gone, not after a fixed 0.7 s, in [336b13c4](https://github.com/idvorkin/context-grabber/commit/336b13c4) (bead context-grabber-mzdf): the jump's `open_url` to `open_whiteboard` was 703–722 ms, now 104–228 ms with `links` settled via gone in every run (host `HomeStackTests`, the Mac build, the simulator rung 2 on iPhone 17 and iPad Pro 11-inch (M5), 2026-11-22, three runs each of the jump and *Board* tests and the chat suite); the phone not yet
- **Issues:** [#1137](https://github.com/idvorkin/context-grabber/issues/1137), bead context-grabber-mzdf (the fixed 0.7 s pause after the thread closed was most of what was left)
- **Spec:** [Chat with Larry in Grabber Native — A thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** a man on the iPad who left his board for its thread and wants to get back to it
- **I want to** tap *Jump to board* on a picture, or *Board* in the thread's bar, and be on the board straight away
- **so that** going back to the board feels like a link, not a wait on iCloud (it took nearly three seconds, half of it asking iCloud twice)

#### Acceptance Criteria:
- **Scenario:** Jumping to a board
- **Given:** a thread holds a picture of a board, drawn on this device with its drawing here, or drawn on another device
- **When:** I tap the picture, then *Jump to board* (or *Board* in the thread's bar)
- **Then:** a board drawn here opens at once from what is here, with no *Looking for the board…* wait and no slide as the picture goes down, and iCloud isn't asked on the way (a delete made elsewhere that hasn't reached this device lands once the board is closed, unless I drew on it); another device's board opens after iCloud is asked once, so its newest ink is there, and never a second time as the board comes up; either way the board comes up as soon as the thread has finished going, not after a fixed pause

---

### User Story 500:

- **Summary:** A voice button beside the + opens a new chat already recording
- **Status:** native app only: implemented in [08e89d1](https://github.com/idvorkin/context-grabber/commit/08e89d1); verified by `ChatNewChatVoiceTests` (host: recording once per tap) and `ChatNewThreadUITests` (simulator: the button sits beside the +, opens *New chat* with no sheet, its mic tapped as it opens); the red seconds and the keyboard staying down on the phone not yet; [4fac40c](https://github.com/idvorkin/context-grabber/commit/4fac40c) (#961): the test takes the recognizer stopping as it starts, the simulator's answer with both permissions granted, as the mic's copyable line; read from the failing runs' session logs, rerun on the simulator not yet
- **Issues:** [#637](https://github.com/idvorkin/context-grabber/issues/637), [#961](https://github.com/idvorkin/context-grabber/issues/961)
- **Spec:** [Chat with Larry in Grabber Native — A new chat by voice](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with something to say and my hands busy
- **I want to** tap one button in Chat and start talking
- **so that** a new conversation starts with my voice, without a tap on + and another on the mic

#### Acceptance Criteria:
- **Scenario:** Starting a new chat by voice
- **Given:** Chat is open and no call is live
- **When:** I tap the voice button immediately left of the +
- **Then:** an empty thread titled *New chat* opens with the ordinary bar and no sheet or dialog, the bar's mic is already red with the seconds counting, the keyboard stays down, and the session log has a `ui` line with action `open_new_chat` and voice true, then `chat_voice` lines, never my words

---

### User Story 501:

- **Summary:** A spoken first message waits for my Send
- **Status:** native app only: implemented in [08e89d1](https://github.com/idvorkin/context-grabber/commit/08e89d1); verified by the first-Send path in `ChatNewThreadUITests` (simulator: nothing sent on opening); speaking, stopping and sending on the phone not yet
- **Issues:** [#637](https://github.com/idvorkin/context-grabber/issues/637)
- **Spec:** [Chat with Larry in Grabber Native — A new chat by voice](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who just spoke a first message
- **I want to** read my words before they go
- **so that** a misheard sentence never reaches Larry or starts a thread by itself

#### Acceptance Criteria:
- **Scenario:** Stopping and sending
- **Given:** a new chat opened by the voice button is recording
- **When:** I speak, tap the mic to stop, read the words in the field and tap Send
- **Then:** nothing left the phone until that Send, which starts the thread as any first Send does: the message shows as *Not sent yet*, and the thread takes its first line as the title

---

### User Story 502:

- **Summary:** Backing out of a voice chat leaves nothing
- **Status:** native app only: implemented in [08e89d1](https://github.com/idvorkin/context-grabber/commit/08e89d1); verified by `ChatNewThreadUITests` (simulator: back leaves no thread waiting); the recording stopping mid-sentence on the phone not yet
- **Issues:** [#637](https://github.com/idvorkin/context-grabber/issues/637)
- **Spec:** [Chat with Larry in Grabber Native — A new chat by voice](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who changed my mind mid-sentence
- **I want to** go back to the list
- **so that** no recording keeps going and no thread appears

#### Acceptance Criteria:
- **Scenario:** Going back while it records
- **Given:** a new chat opened by the voice button is recording
- **When:** I go back to the list
- **Then:** the recording stops, no thread was started, and the session log has a `chat_voice` line with action `dropped`, why `left_thread`

---

### User Story 503:

- **Summary:** A live call keeps the microphone from the voice button
- **Status:** native app only: implemented in [08e89d1](https://github.com/idvorkin/context-grabber/commit/08e89d1); verified by `ChatNewThreadUITests` against the fake bridge (simulator: a live call, the new chat opens with its mic idle, the line, the keyboard up); the line beside an older mic problem not run yet, and a real call's sound on the phone not yet
- **Issues:** [#637](https://github.com/idvorkin/context-grabber/issues/637), bead context-grabber-suf2
- **Spec:** [Chat with Larry in Grabber Native — A new chat by voice](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client on a call with Larry
- **I want to** see that the voice button can't take the microphone
- **so that** the call's sound is never disturbed and I'm told why nothing is recording

#### Acceptance Criteria:
- **Scenario:** Tapping it during a call
- **Given:** a call with Larry is live and the voice button beside the + is dimmed
- **When:** I tap it
- **Then:** the new chat opens with the keyboard up and nothing recording, the bar says *A call with Larry is using the microphone. End it to speak a message.*, even if an older mic problem shows beside it, the session log has a `chat_voice` line with action `refused`, why `call_live`, and the call carries on

---

### User Story 504:

- **Summary:** A voice chat that can't record still opens
- **Status:** native app only: implemented in [08e89d1](https://github.com/idvorkin/context-grabber/commit/08e89d1); verified by `ChatNewThreadUITests` (simulator: the mic's copyable line or a recording, whichever the simulator's permissions give, with nothing sent); declining on the phone not yet; [4fac40c](https://github.com/idvorkin/context-grabber/commit/4fac40c) (#961): the test takes the recognizer stopping as it starts, the simulator's answer with both permissions granted, as the mic's copyable line; read from the failing runs' session logs, rerun on the simulator not yet
- **Issues:** [#637](https://github.com/idvorkin/context-grabber/issues/637), [#961](https://github.com/idvorkin/context-grabber/issues/961)
- **Spec:** [Chat with Larry in Grabber Native — A new chat by voice](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client whose microphone or speech recognition is off
- **I want to** be told what is off and keep the new chat
- **so that** I can type instead, or fix it and try the mic again

#### Acceptance Criteria:
- **Scenario:** Recording can't start
- **Given:** speech recognition or the microphone is declined, or the recognizer won't start or stops as soon as it starts
- **When:** I tap the voice button
- **Then:** the new chat stays open with a copyable line in its bar saying what is off, the field is empty, and nothing was sent

---

### User Story 505:

- **Summary:** The + stays as it was beside the voice button
- **Status:** native app only: implemented in [08e89d1](https://github.com/idvorkin/context-grabber/commit/08e89d1); verified by `ChatNewChatVoiceTests` (host: the + never records) and `ChatNewThreadUITests` (simulator: the + after the voice button leaves the mic idle); the phone not yet
- **Issues:** [#637](https://github.com/idvorkin/context-grabber/issues/637)
- **Spec:** [Chat with Larry in Grabber Native — A new chat by voice](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who wants to type
- **I want to** have the + behave as it always did
- **so that** a new button beside it never turns on the microphone when I meant to write

#### Acceptance Criteria:
- **Scenario:** Tapping the +
- **Given:** Chat is open
- **When:** I tap the +
- **Then:** the same empty thread opens with the keyboard up and nothing recording

---

### User Story 506:

- **Summary:** The + and the voice button float over the list, which uses the whole screen
- **Status:** native app only: implemented in [dd6c94d](https://github.com/idvorkin/context-grabber/commit/dd6c94d); verified by `ChatArchiveUITests` (simulator: both buttons sit in a bar across the list's foot, a swipe on a row at the foot opens Unarchive, and the bar test fails on the list as it was); the bar's solid fill not yet seen on the simulator, and how the bar looks and a thumb's swipe on the phone not yet; #685 floats the buttons in [dd5d9ef8](https://github.com/idvorkin/context-grabber/commit/dd5d9ef8), verified by `ChatArchiveUITests` (simulator: chat suite 34 passed; one swipe test failed on the suite's slow first launch, then passed 3 of 3 alone)
- **Issues:** [#637](https://github.com/idvorkin/context-grabber/issues/637), [#685](https://github.com/idvorkin/context-grabber/issues/685)
- **Spec:** [Chat with Larry in Grabber Native — The list](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client tidying my chats
- **I want** the list to run to the bottom of the screen with the buttons floating over it
- **so that** I see as many chats as fit

#### Acceptance Criteria:
- **Scenario:** A long list
- **Given:** Chat lists more rows than fit
- **When:** I look at the bottom of the screen
- **Then:** rows run to the bottom, with the + and the voice button floating over them at the lower right, and no bar behind them

---

### User Story 512:

- **Summary:** A skill's thread is pinned under Larry's, there before its first message
- **Status:** native app only: implemented in [50b4df2](https://github.com/idvorkin/context-grabber/commit/50b4df2); verified on the host by `ChatTests` and `ChatArchiverTests` (a pinned row has no swipe, tick or menu) and on the simulator by `ChatSkillThreadUITests` against the fake Cockpit (pinned under Larry's); the real Cockpit (cockpit#90, unmerged) and the phone not yet
- **Issues:** [#632](https://github.com/idvorkin/context-grabber/issues/632); bead `context-grabber-rg6x` (the UI test asked for one named other row on screen, which on the iPad sat below the fold after the other chat classes had added threads: it now reads the order off every row showing)
- **Spec:** [Chat with Larry in Grabber Native — A skill's thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor with a skill answering its own thread
- **I want to** find it right under Larry's pinned thread, always on
- **so that** I can ask the skill anything without hunting for the thread or closing it by accident

#### Acceptance Criteria:
- **Scenario:** Two pinned threads
- **Given:** the Cockpit pins Larry's thread and an idvorkin skill thread with no messages, and other threads are newer
- **When:** I open Chat
- **Then:** Larry's comes first, then idvorkin reading *Ask idvorkin*, then the rest, and idvorkin has no *Archive* swipe, no tick in *Select* and no **⋯** menu, and its bar says *Message idvorkin*

---

### User Story 513:

- **Summary:** A skill's reply carries its name and a lettered avatar
- **Status:** native app only: implemented in [50b4df2](https://github.com/idvorkin/context-grabber/commit/50b4df2); verified on the simulator by `ChatSkillThreadUITests` against the fake Cockpit; the real Cockpit and the phone not yet
- **Issues:** [#632](https://github.com/idvorkin/context-grabber/issues/632)
- **Spec:** [Chat with Larry in Grabber Native — A skill's thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor reading a thread
- **I want to** see who is speaking when it isn't Larry
- **so that** I never mistake the skill's words for Larry's

#### Acceptance Criteria:
- **Scenario:** The skill answers
- **Given:** I sent a message on the idvorkin thread
- **When:** the reply lands
- **Then:** it appears by itself with *idvorkin* and a lettered avatar above the bubble, and Larry's replies elsewhere stay as they were

---

### User Story 514:

- **Summary:** A skill's failure is a copyable error, not an answer
- **Status:** native app only: implemented in [50b4df2](https://github.com/idvorkin/context-grabber/commit/50b4df2); verified on the host by `ChatTests` and on the simulator by `ChatSkillThreadUITests` against the fake Cockpit; the real Cockpit and the phone not yet
- **Issues:** [#632](https://github.com/idvorkin/context-grabber/issues/632)
- **Spec:** [Chat with Larry in Grabber Native — A skill's thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor whose question the skill could not answer
- **I want to** see the failure as a failure, and copy it
- **so that** I know to send again and never read 🏆 on something unanswered

#### Acceptance Criteria:
- **Scenario:** The skill fails, then answers
- **Given:** the Cockpit wrote a failure row after my message and marked my message done
- **When:** I look at the thread
- **Then:** the failure is a copyable problem under the skill's name, my message shows 👀 and not 🏆, and once a real reply follows my messages before it show 🏆

---

### User Story 515:

- **Summary:** The list row and the notification name the skill when it spoke last
- **Status:** native app only: implemented in [50b4df2](https://github.com/idvorkin/context-grabber/commit/50b4df2); the row verified on the simulator by `ChatSkillThreadUITests` against the fake Cockpit; the speaker's name on the host by `ChatTests`; the notification itself only the phone can show, not yet
- **Issues:** [#632](https://github.com/idvorkin/context-grabber/issues/632)
- **Spec:** [Chat with Larry in Grabber Native — A skill's thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor scanning the list or a notification
- **I want to** see *idvorkin*, not *Larry*, on what the skill said
- **so that** I know who has answered without opening the thread

#### Acceptance Criteria:
- **Scenario:** The skill spoke last
- **Given:** the last message on a thread is from the skill
- **When:** I read its row, or a notification comes for it
- **Then:** the row reads *idvorkin: …* and the notification's title is *idvorkin*; where I spoke last it still reads *You: …*

---

### User Story 516:

- **Summary:** A Cockpit without skill threads changes nothing
- **Status:** native app only: implemented in [50b4df2](https://github.com/idvorkin/context-grabber/commit/50b4df2); verified on the host by `ChatTests` and on the simulator by `ChatArchiveUITests`, whose fake Cockpit has no skill thread
- **Issues:** [#632](https://github.com/idvorkin/context-grabber/issues/632)
- **Spec:** [Chat with Larry in Grabber Native — A skill's thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor on a build newer than the Cockpit
- **I want to** see Chat as it was
- **so that** the app can ship before the Cockpit's half does

#### Acceptance Criteria:
- **Scenario:** The fields aren't there
- **Given:** the Cockpit's answers have no skill, author or error fields
- **When:** I open Chat and a thread
- **Then:** the list, the replies, the bar and the notifications read Larry as before, with one pinned thread

---

### User Story 517:

- **Summary:** A message refused on a skill's thread names the skill
- **Status:** native app only: implemented in [50b4df2](https://github.com/idvorkin/context-grabber/commit/50b4df2) and [1286e05](https://github.com/idvorkin/context-grabber/commit/1286e05); the words verified on the host by `ChatFileTests`; on screen, on the simulator or the phone, not yet
- **Issues:** [#632](https://github.com/idvorkin/context-grabber/issues/632)
- **Spec:** [Chat with Larry in Grabber Native — A skill's thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor writing on a skill's thread
- **I want to** see the skill named when my message is refused
- **so that** I never think Larry was the one I wrote to

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses a text
- **Given:** I am on the idvorkin thread
- **When:** the Cockpit refuses a text I send there
- **Then:** it reads *idvorkin refused it* with the reason, as a copyable problem

---

### User Story 518:

- **Summary:** Holding a message offers what I can do with it
- **Status:** native app only: implemented in [1d5008e](https://github.com/idvorkin/context-grabber/commit/1d5008e); verified by `ChatReactionTests` (host, `ChatHold.choices`: all four on Larry's words, only Quote and Copy on mine, only Yes and No on a picture alone; mine gained *Send to new chat* with story 820) and `ChatReactionUITests` (simulator, fake Cockpit: all four on Larry's message, Quote on mine); the feel of the hold on the phone and iPad, and links staying tappable, not yet
- **Issues:** [#629](https://github.com/idvorkin/context-grabber/issues/629)
- **Spec:** [Chat with Larry in Grabber Native — Press and hold a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client reading a thread on the phone or the iPad
- **I want to** press and hold a message and see *Yes*, *No*, *Quote in reply* and *Copy*
- **so that** answering takes one gesture, and I am only offered what makes sense for that message

#### Acceptance Criteria:
- **Scenario:** Holding each kind of message
- **Given:** a thread with a message from Larry and one of mine
- **When:** I press and hold each
- **Then:** Larry's offers *Yes*, *No*, *Quote in reply* and *Copy*; mine offers *Quote in reply*, *Copy* and *Send to new chat* (story 820) but no *Yes* or *No*; a message that is only a picture offers neither *Quote in reply* nor *Copy*

---

### User Story 519:

- **Summary:** Yes or No to Larry's newest message sends that one word
- **Status:** native app only: implemented in [1d5008e](https://github.com/idvorkin/context-grabber/commit/1d5008e); verified by `ChatReactionTests` (host) and `ChatReactionUITests` (simulator: the fake's Larry repeats *Yes*); `sim-smoke.sh` no longer relaunches the app to tap *Yes* through the hook, a copy of those two (test-ladder audit, 2026-11-10; [bbbeafd](https://github.com/idvorkin/context-grabber/commit/bbbeafd)); half-typed words staying in the bar and a *Yes* with no network follow from the code, not exercised on any rung; a real Larry waking on the phone not yet
- **Issues:** [#629](https://github.com/idvorkin/context-grabber/issues/629), [#809](https://github.com/idvorkin/context-grabber/issues/809) (a sent message its thread never returns made *Yes* go out quoted for good; since [1586a17](https://github.com/idvorkin/context-grabber/commit/1586a17) it stops counting as waiting five minutes after the send and leaves the phone after seven days, verified on the Linux rung (host tests: `ChatOutboxLookTests`, `InboxOutboxTests`, `InboxTests`); the train's simulator pass on native/larry-train-1110 (iPhone 17, 2026-11-10: the Mac build and the UI tests green); the phone pending)
- **Spec:** [Chat with Larry in Grabber Native — Press and hold a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client asked a yes-or-no question
- **I want to** hold his message and tap *Yes* or *No*
- **so that** he has my answer without my typing it, even with no network

#### Acceptance Criteria:
- **Scenario:** Answering the newest message
- **Given:** Larry's message is the newest in the thread and I have words half typed in the bar
- **When:** I hold it and tap *Yes*
- **Then:** a message reading *Yes* appears at once as **Not sent yet**, reaches the Cockpit once and wakes Larry like any message, my half-typed words stay in the bar, and the log's `chat` reaction line names the reaction and the message but never the text

- **Scenario:** A sent message the thread never shows (#809)
- **Given:** a message I sent on this thread more than five minutes ago, which the Cockpit took but its thread does not list
- **When:** I hold Larry's newest message and tap *Yes*
- **Then:** my old message shows no pending bubble, *Yes* goes as the bare word, not quoted, and the old message is gone from the phone seven days after I sent it, whether or not I open the thread again

---

### User Story 540:

- **Summary:** Yes or No to an older message says which message it answers
- **Status:** native app only: implemented in [1d5008e](https://github.com/idvorkin/context-grabber/commit/1d5008e); verified by `ChatReactionTests` (host: the quote, its lines, the 280-character cut, a picture alone) and `ChatReactionUITests` (simulator: *No* on an older message reaches the fake under its quote); older because something newer still waits on the phone not exercised on any rung
- **Issues:** [#629](https://github.com/idvorkin/context-grabber/issues/629), [#809](https://github.com/idvorkin/context-grabber/issues/809) (a sent message could count as still waiting for good, so every answer was older than it; since [1586a17](https://github.com/idvorkin/context-grabber/commit/1586a17) a sent message stops counting five minutes after the send, see story 519)
- **Spec:** [Chat with Larry in Grabber Native — Press and hold a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client answering something further up the thread
- **I want to** have my *Yes* or *No* carry a quote of what it answers
- **so that** Larry never takes it as an answer to whatever was said last

#### Acceptance Criteria:
- **Scenario:** Answering further up
- **Given:** a message of Larry's with newer messages after it, sent or still waiting on the phone
- **When:** I hold it and tap *No*
- **Then:** the message sent is that message's words, each line marked `> ` and at most 280 characters, then a blank line, then *No*; a message that was only a picture is quoted as *A picture*

---

### User Story 541:

- **Summary:** Quote in reply puts the message in the bar for me to answer
- **Status:** native app only: implemented in [1d5008e](https://github.com/idvorkin/context-grabber/commit/1d5008e); verified by `ChatReactionTests` (host: after what the bar held, two quotes kept) and `ChatReactionUITests` (simulator: the bar filled, the keyboard up; nothing sent was a 3 s look for an answer, dropped, as a quote only fills the bar and never reaches the outbox); a quote during a recording needs the phone's microphone, not yet
- **Issues:** [#629](https://github.com/idvorkin/context-grabber/issues/629)
- **Spec:** [Chat with Larry in Grabber Native — Press and hold a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client replying to one point in a long thread
- **I want to** quote a message into the bar and write under it
- **so that** my reply is plainly about that message, on the phone and on the laptop alike

#### Acceptance Criteria:
- **Scenario:** Quoting into the bar
- **Given:** a message in the thread, and maybe words already in the bar or a recording going on
- **When:** I hold it and tap *Quote in reply*
- **Then:** nothing is sent; the bar holds what it held, then the message's words with each line marked `> ` and at most 280 characters, then a blank line, with the keyboard up; a recording stops with its words so far kept

---

### User Story 542:

- **Summary:** A Yes or No that can't be kept says why
- **Status:** native app only: implemented in [1d5008e](https://github.com/idvorkin/context-grabber/commit/1d5008e); not verified on any rung: no hook makes the phone's store fail
- **Issues:** [#629](https://github.com/idvorkin/context-grabber/issues/629)
- **Spec:** [Chat with Larry in Grabber Native — Press and hold a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who tapped *Yes* and looked away
- **I want to** be told if the phone could not keep it
- **so that** I never believe I answered when nothing was sent

#### Acceptance Criteria:
- **Scenario:** The phone can't keep the message
- **Given:** the phone cannot store a message
- **When:** I hold a message of Larry's and tap *Yes*
- **Then:** a copyable problem at the top of the thread says so, naming the thread and the message it answered, no message appears, and the log's `error` line with where: chat_react names them but never the text

---

### User Story 547:

- **Summary:** The last chat scrolls clear of the floating buttons
- **Status:** native app only: implemented in [dd5d9ef8](https://github.com/idvorkin/context-grabber/commit/dd5d9ef8); `ChatArchiveUITests` scrolls a row clear of the buttons before tapping and swiping it (simulator: chat suite 34 passed; one swipe test failed on the suite's slow first launch, then passed 3 of 3 alone); the very last row of a list longer than the screen not measured, and on the phone not yet
- **Issues:** [#685](https://github.com/idvorkin/context-grabber/issues/685)
- **Spec:** [Chat with Larry in Grabber Native — The list](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client tidying my chats
- **I want** the end of the list to scroll up clear of the buttons
- **so that** no row is stuck beneath them

#### Acceptance Criteria:
- **Scenario:** The last row
- **Given:** Chat lists more rows than fit
- **When:** I scroll to the end of the list
- **Then:** the last row sits clear above the buttons, where I can tap it and swipe it from anywhere along it

---

### User Story 729:

- **Summary:** Bigger and smaller chat text on the Mac
- **Status:** implemented in [97914da4](https://github.com/idvorkin/context-grabber/commit/97914da4); `ChatTextSizeTests` (host) pass and the Mac build compiles; not yet pressed on the Mac
- **Issues:** [#781](https://github.com/idvorkin/context-grabber/issues/781)
- **Spec:** [Chat with Larry in Grabber Native — Bigger and smaller text on a Mac](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading Larry's replies in the Mac's chat window from across the desk
- **I want** Command+= and Command+Minus to make chat's text bigger and smaller, and Command+0 to put it back
- **so that** a long reply is comfortable to read at whatever distance I'm sitting, and stays that way next time

#### Acceptance Criteria:
- **Scenario:** Bigger, then remembered
- **Given:** the Mac build with a chat thread open
- **When:** I press Command+= twice, quit and reopen the app, and open the thread again
- **Then:** its messages, the bar and the thread list are two sizes bigger, the rest of the app is unchanged, and View >
  Actual Size (Command+0) puts chat back to the system's size; at the largest size Bigger Text is dimmed

---

### User Story 747:

- **Summary:** A table in Larry's message reads as a table
- **Status:** native app: implemented in [fdb12f0](https://github.com/idvorkin/context-grabber/commit/fdb12f0), [56a557c](https://github.com/idvorkin/context-grabber/commit/56a557c) (VoiceOver reads it row by row) and [161e3ef](https://github.com/idvorkin/context-grabber/commit/161e3ef) (a table with only a heading still speaks), issue [#817](https://github.com/idvorkin/context-grabber/issues/817); verified by `ChatTablesTests` (host, 10 cases), the Mac build, and on the simulator (iPhone 17, 2026-11-10: ChatTableUITests, since gone, reads the grid row by row in the bubble's label, the screenshot shows the bold heading, row lines and right-aligned Battery; the other 16 chat UI tests pass with the new fake thread); on the phone since f668bc4 (2026-11-10), not yet seen there by Igor; since story 770 what VoiceOver reads is `ChatTablesTests.testTheTableReadsRowByRow` on the host (seen to fail with the headings dropped), and ChatTableUITests is gone: the table's label being part of the bubble's one label and the screenshot of the grid are no longer taken by a test
- **Spec:** [Chat with Larry in Grabber Native — A table in a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading Larry's comparison of three laptops on the phone
- **I want to** see his Markdown table as a grid of rows and columns
- **so that** I can compare the options at a glance instead of decoding pipes and dashes

#### Acceptance Criteria:
- **Scenario:** A three-row, four-column comparison
- **Given:** Larry's message "Here's how they compare:", then a table with the heading `| | Weight | Battery | Price |`, its dashes row, and three rows, then "Want the cheapest?"
- **When:** I open the thread on the iPhone
- **Then:** the bubble reads the first line, then a grid with the heading in bold and one row per laptop, then the last line; the grid scrolls sideways inside the bubble if it is wider than it, and *Copy* copies the message with its pipes

---

### User Story 749:

- **Summary:** One Return at the end of a message sends it, the new line taken off
- **Status:** native app only: implemented as two quick Returns in [e4f9de0d](https://github.com/idvorkin/context-grabber/commit/e4f9de0d) (PR [#885](https://github.com/idvorkin/context-grabber/pull/885), bead context-grabber-94m), a deletion never counting as a Return since [9b744756](https://github.com/idvorkin/context-grabber/commit/9b744756); one Return sends since [f09fc24b2](https://github.com/idvorkin/context-grabber/commit/f09fc24b2) (bead context-grabber-lmao, 2026-11-29), and dictated words with their new line send after a bar that already ended in one (a quote, a modified Return's new line) since [5ee1b7ab](https://github.com/idvorkin/context-grabber/commit/5ee1b7ab); verified on the Mac 2026-11-29: `just native-test` (swift-format, SwiftLint, `ChatEnterTests`: what counts as a Return, a deletion, a paste, a quote, dictation after a new line) and the Mac build (`just native-build-mac`); on the iPad simulator (iPad Pro 11-inch (M5), the chat suite against the fake Cockpit): `ChatEnterUITests` sends a new chat's first message and the next by a Return typed at the end, with no new line after it on the Cockpit and the bar empty, and the rest of the chat suite passes but `ChatCallLiveHeartRateUITests`' switch-on test (bead context-grabber-pn6k, a call screen, not the bar). Not yet seen: the phone's own keyboard and Wispr Flow's new line on a device
- **Issues:** bead context-grabber-lmao (Igor, 2026-11-29: "Let's have a single Enter send data on the chat, so I don't think we need to do double Enter here")
- **Spec:** [Chat with Larry in Grabber Native — One Return sends](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, dictating into a chat thread by voice with the phone out of reach
- **I want to** end what I said with one Return and have it sent
- **so that** I send hands-free, without a new line at the end of the message

#### Acceptance Criteria:
- **Scenario:** Dictated, then one Return
- **Given:** an open thread whose bar reads "see you at noon"
- **When:** I press Return at the end, on the on-screen keyboard or a hardware one, or the dictation tool writes its new line
- **Then:** "see you at noon" is sent as Send would send it, with nothing after "noon", and the bar is empty; dictated words and their new line written in one go send too, even after a bar that already ended in a new line; a Return between two lines or in an empty bar sends nothing, a paste with new lines inside it that doesn't end in one sends nothing, deleting the last paragraph so a blank line ends the bar sends nothing, and *Quote in reply* still sends nothing

---

### User Story 1704:

- **Summary:** Shift-, Option- or Command-Return on a hardware keyboard is a new line in a chat message, never a send
- **Status:** native app only: implemented in [f09fc24b2](https://github.com/idvorkin/context-grabber/commit/f09fc24b2) (bead context-grabber-lmao, 2026-11-29); verified on the Mac 2026-11-29: `just native-test` (`ChatEnterTests`: where a modified Return's new line goes, at the cursor or over the selection, and that the bar's own new line sends nothing) and the Mac build compiles (`just native-build-mac`). Not yet seen on a device: XCUITest's synthesized Return reaches nothing in the bar on the iPad simulator, with or without a modifier; on an iPad with a keyboard, a Shift-Return should log `chat` new_line_key and no enter_sent
- **Issues:** bead context-grabber-lmao (Igor, 2026-11-29: "And then Alt+Enter or Command+Enter if I want to add an insertion")
- **Spec:** [Chat with Larry in Grabber Native — One Return sends](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, typing a longer chat message on an iPad, a phone with a keyboard, or the Mac
- **I want to** break the message into lines with a modified Return
- **so that** a longer message keeps its lines while a plain Return still sends

#### Acceptance Criteria:
- **Scenario:** A new line from a hardware keyboard
- **Given:** an open thread whose bar reads "one", on an iPad, a phone with a keyboard, or the Mac
- **When:** I press Shift-Return, Option-Return or Command-Return, then type "two"
- **Then:** the bar reads "one", a new line, "two", where the cursor stood, and nothing is sent; a plain Return at the end then sends both lines. The on-screen keyboard has no such key, so there a Return at the end always sends

---

### User Story 820:

- **Summary:** Send one of my messages to a new chat
- **Status:** native app: implemented in [248fb1ce](https://github.com/idvorkin/context-grabber/commit/248fb1ce) and [5f97b1cd](https://github.com/idvorkin/context-grabber/commit/5f97b1cd), PR [#890](https://github.com/idvorkin/context-grabber/pull/890) (bead context-grabber-9yo), the moved row read as the Cockpit ships it in [e7dcb40](https://github.com/idvorkin/context-grabber/commit/e7dcb40); verified on the host (`just native-test`: `ChatMoveTests`, `ChatReactionTests.testOnlyMyMessagesSendToANewChatAndTheMovedLineHasNoMenu` and the rest of `ChatReactionTests`) and the Mac build (`just native-build-mac`). The Cockpit's `POST /chat/move` is on its main (cockpit-x3s, 5af4fc8); the app has not yet been tried against it. `GRABBER_CHAT_HOLD=new-chat` taps it on the simulator against the fake Cockpit, which now moves messages (docs/TESTING.md). Seen on the iPad simulator (rung 2, iPad Pro 11-inch (M5)) by `ChatMoveUITests` in [b7b3b978](https://github.com/idvorkin/context-grabber/commit/b7b3b978) (bead context-grabber-9yo, 2026-11-22): not offered on Larry's message, mine moved to a new chat that opens and Larry answers, the old chat keeping Larry's reply and a *Moved to a new chat* line that opens the new one, against the fake Cockpit; the iPhone simulator not run (Igor's standing no-iPhone rule during the whiteboard work), and the real Cockpit's move and a device not yet
- **Spec:** [Chat with Larry in Grabber Native — Press and hold a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, who started something new in the middle of an unrelated chat
- **I want to** send that message to a chat of its own and carry on there
- **so that** each chat stays about one thing and Larry answers the new topic in its own place

#### Acceptance Criteria:
- **Scenario:** Moving my message out
- **Given:** an open chat holding one of my messages that the Cockpit already has
- **When:** I hold it (or right-click it on the Mac) and tap *Send to new chat*
- **Then:** a new chat titled by the message's first line opens, holding that message with its pictures, and Larry answers there; going back, the old chat shows *Moved to a new chat* where the message was, which opens the new chat when tapped; Larry's messages and messages still on their way offer no such choice; the moved line arriving doesn't by itself mark the old chat read; a Cockpit that refuses or can't move it leaves the message where it was, with a copyable problem saying why

---

### User Story 1134:

- **Summary:** Every message I send Larry says which build of the app sent it
- **Status:** native app: implemented in e4cf17ab; verified on the host (`just native-test`: `AppBuildTests`, the stamp read from a stamped Info.plist and not from the test runner's, a new chat and a reply, a board picture beside its own build line, every decision verb, a board's events, and an unstamped build sending neither) and the Mac build (`just native-build-mac`); a wire change with nothing on screen, so no simulator run; the real build number and sha on a live post are the phone's and the iPad's to show once deployed, and Larry seeing them waits on the Cockpit keeping them with the message
- **Issues:** bead context-grabber-esw3 (Larry, 2026-11-22, Cockpit thread igor2-88g.1620: Igor asked *"confirm I'm running it"* and Larry couldn't tell; only board posts carried a build)
- **Spec:** [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md), *Every post says which build sent it*

#### Use Case:
- **As** Igor, checking that a new build reached my phone or iPad
- **I want to** have every message I send Larry say which build sent it
- **so that** I can ask him *"am I running it?"* and he answers from the message, without my opening Settings

#### Acceptance Criteria:
- **Scenario:** A message goes to Larry
- **Given:** a build stamped with its build number and short commit
- **When:** I send a chat message (a new chat or a reply), reply from the Inbox, share something from another app, send a board's picture, or answer, close, abandon or snooze a decision
- **Then:** what reaches the Cockpit carries the build number and the short commit, under the same two names on every kind of message; a board picture also keeps the build line it already sent; and a build that knows neither fact sends the message as before, with neither name rather than an empty one

---

### User Story 1614:

- **Summary:** In a group chat every reply says who wrote it; Larry's own replies are never a skill
- **Status:** native app only: implemented in [ec2bb8e3](https://github.com/idvorkin/context-grabber/commit/ec2bb8e3) and [05c75dca](https://github.com/idvorkin/context-grabber/commit/05c75dca) (Tony always wears his byline, the whiteboard panel names speakers); verified by `just test` (host: `ChatSpeakerTests`: Larry's own name is Larry, *tony* is Tony, openers never make a group) and the iPad Pro 11-inch (M5) simulator (the chat UI classes, `ChatSkillThreadUITests` included); a group thread on the real Cockpit not yet
- **Spec:** [Chat with Larry in Grabber Native — Three voices, and a group chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor reading a thread that Larry, Tony or a skill all write in
- **I want to** see each reply's speaker by name and avatar, and Larry's own replies as Larry's
- **so that** I never mistake Tony's or a skill's words for Larry's, nor see Larry labelled as a skill

#### Acceptance Criteria:
- **Scenario:** Two speakers besides me make a group
- **Given:** a thread with a reply written under Larry's own name and another under *tony*, and a page or call opener at the top
- **When:** I open it
- **Then:** every reply carries its speaker's name and lettered avatar, Larry's in purple and Tony's as *Tony*; the opener alone never makes a thread a group, so a thread with Larry and the opener reads as before, and a reply under Larry's name there has no skill byline; a reply under *tony* always wears *Tony*, even when Tony is the only one answering

---

### User Story 1615:

- **Summary:** A call's thread rows are news, never an answer to me
- **Status:** native app only: implemented in [ec2bb8e3](https://github.com/idvorkin/context-grabber/commit/ec2bb8e3); verified by `just test` (host: `ChatSpeakerTests.testAFailureThenOnlyCallRowsStillFails`); a call's thread on the real Cockpit not yet
- **Spec:** [Chat with Larry in Grabber Native — A call's thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor writing on a voice call's own thread
- **I want to** have the call's own rows (a consult's answer, a note, the summary) not count as Larry answering me
- **so that** a message of mine that only a failure followed still shows it was not answered

#### Acceptance Criteria:
- **Scenario:** A failure, then only the call's rows
- **Given:** my message on a call's thread, a failure after it, and then rows the call's bridge wrote
- **When:** I read the thread
- **Then:** my message still shows 👀, not 🏆, until a real reply of Larry's follows

---

### User Story 1607:

- **Summary:** The + opens a new chat again after the last one landed
- **Issues:** [#1365](https://github.com/idvorkin/context-grabber/issues/1365); bead context-grabber-6d1b (on the iPhone, two quick Backs to Home left the list's bottom search toolbar over the Chat tile)
- **Status:** the + logs what it found, and new_chat_shown, new_chat_gone or new_chat_not_shown, in [3b090f81](https://github.com/idvorkin/context-grabber/commit/3b090f81); verified by `ChatNewChatAgainUITests` on the iPad simulator against the fake Cockpit (the + opened a new chat again after each of four ways out) and that run's session log (new_chat_shown after every +, no new_chat_not_shown); the Mac's dead + is not reproduced yet; step E's dead Chat tile on the iPhone (bead context-grabber-6d1b: the chat list's bottom search toolbar left over Home) fixed in [43929f0b](https://github.com/idvorkin/context-grabber/commit/43929f0b), the search box above the rows, and verified by `ChatNewChatAgainUITests` 3/3 on the iPhone 17 simulator (3/3 failed at step E before)
- **Spec:** [Chat with Larry in Grabber Native — A new chat](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client starting one chat after another
- **I want to** have the + open a new chat every time I tap it
- **so that** I never sit in front of a dead + wondering whether my next thought went anywhere

#### Acceptance Criteria:
- **Scenario:** The + opens a new chat again
- **Given:** the Cockpit is up, my last new chat landed in its thread, and I left it by Back, by going Home and coming back to Chat, or by opening another thread from the list
- **When:** I tap the + again
- **Then:** an empty *New chat* opens each time

---

### User Story 1616:

- **Summary:** Search the chat list for a thread by its words
- **Issues:** [#1443](https://github.com/idvorkin/context-grabber/issues/1443)
- **Status:** implemented in [01c9badc](https://github.com/idvorkin/context-grabber/commit/01c9badc); verified by the host rung (`ChatThreadSearchTests`, `test-fake-cockpit-ops.py`'s `/chat?q` checks), the Mac build (`just native-build-mac`) and the iPad Pro 11-inch (M5) simulator (`ChatThreadSearchUITests` against the fake Cockpit's `GET /chat?q`, with the other chat classes, 37/37); the box sits above the rows on the iPhone too in [43929f0b](https://github.com/idvorkin/context-grabber/commit/43929f0b), verified by `ChatThreadSearchUITests` 3/3 on the iPhone 17 simulator; the empty line waits for the asks too in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) (story 2055), `ChatThreadSearchUITests` passing on the iPhone 17 simulator; not yet on a device
- **Spec:** [Chat with Larry — Searching the threads](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor looking for a chat I remember a few words of
- **I want to** type them into a search box on the chat list and see only the threads that say them
- **so that** I can find a thread on the phone as I do on the Cockpit's Stream, without scrolling the whole list

#### Acceptance Criteria:
- **Scenario:** Words in a thread's title or newest message
- **Given:** a chat titled "Ramen in Ashland" and others that never say ramen
- **When:** I type "ashland ramen" in the list's search box and pause
- **Then:** the list is that chat's row with the words marked, and a tap opens the thread

### User Story 1617:

- **Summary:** A chat list search reaches words deep in a thread's older messages
- **Issues:** [#1443](https://github.com/idvorkin/context-grabber/issues/1443)
- **Status:** implemented in [01c9badc](https://github.com/idvorkin/context-grabber/commit/01c9badc); verified by the host rung (`ChatThreadSearchTests`, `test-fake-cockpit-ops.py`'s `/chat?q` checks), the Mac build (`just native-build-mac`) and the iPad Pro 11-inch (M5) simulator (`ChatThreadSearchUITests` against the fake Cockpit's `GET /chat?q`, with the other chat classes, 37/37); the box sits above the rows on the iPhone too in [43929f0b](https://github.com/idvorkin/context-grabber/commit/43929f0b), verified by `ChatThreadSearchUITests` 3/3 on the iPhone 17 simulator; the empty line waits for the asks too in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) (story 2055), `ChatThreadSearchUITests` passing on the iPhone 17 simulator; not yet on a device
- **Spec:** [Chat with Larry — Searching the threads](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor who remembers words from somewhere in a conversation, not from its title or newest message
- **I want to** the search to find that chat anyway, as the Cockpit's own chat search does
- **so that** the phone and the laptop find the same threads

#### Acceptance Criteria:
- **Scenario:** A word only in an older message
- **Given:** a chat whose first message says "passport" and whose title and newest message do not
- **When:** I search "passport"
- **Then:** once the Cockpit answers, that chat's row shows; a done or archived chat that matches shows after the live ones

### User Story 1618:

- **Summary:** The chat list search survives the Cockpit being down and leaves the list as it was
- **Issues:** [#1443](https://github.com/idvorkin/context-grabber/issues/1443)
- **Status:** implemented in [01c9badc](https://github.com/idvorkin/context-grabber/commit/01c9badc); verified by the host rung (`ChatThreadSearchTests`, `test-fake-cockpit-ops.py`'s `/chat?q` checks), the Mac build (`just native-build-mac`) and the iPad Pro 11-inch (M5) simulator (`ChatThreadSearchUITests` against the fake Cockpit's `GET /chat?q`, with the other chat classes, 37/37); the box sits above the rows on the iPhone too in [43929f0b](https://github.com/idvorkin/context-grabber/commit/43929f0b), verified by `ChatThreadSearchUITests` 3/3 on the iPhone 17 simulator; the empty line waits for the asks too in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) (story 2055), `ChatThreadSearchUITests` passing on the iPhone 17 simulator; not yet on a device
- **Spec:** [Chat with Larry — Searching the threads](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor searching while the Cockpit is unreachable
- **I want to** still see the chats the phone itself can match, with a plain note of what is missing
- **so that** a down Cockpit never leaves me with nothing, and clearing the box puts my list back

#### Acceptance Criteria:
- **Scenario:** The Cockpit's search fails
- **Given:** the Cockpit answers the search with a 502
- **When:** I search words a chat's title says
- **Then:** that chat's row shows under a copyable problem naming the search and the 502; with no chat and no ask matching at all the list says *No chats match.* ([story 2055](02-larry-decisions.md#user-story-2055)); emptying the box brings back the list, its *All*/*New* choice and *Decisions* as they were

### User Story 1700:

- **Summary:** A chat opened before shows at once from the phone's copy, then catches up
- **Issues:** Igor, 2026-11-25: *"Chats load slow."* (cockpit story 346)
- **Status:** implemented in [a5f8e5f2](https://github.com/idvorkin/context-grabber/commit/a5f8e5f2) and [24fde6c0](https://github.com/idvorkin/context-grabber/commit/24fde6c0); verified by the host rung (`ChatThreadPollTests`), the Mac build (`just native-build-mac`), and the chat UI tests against the fake Cockpit on the iPhone 17 and iPad Pro 11-inch (M5) simulators; not yet on a device
- **Spec:** [Chat with Larry — Chats open at once and stay fresh without the wait](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor opening a chat I have read before
- **I want to** see its messages the moment it opens
- **so that** I never wait on the Cockpit to send the whole thread again before I can read it

#### Acceptance Criteria:
- **Scenario:** Opening a chat this phone read before
- **Given:** this phone read a chat earlier, even in an earlier launch
- **When:** I open it again
- **Then:** its messages show at once from the phone's copy, and the chat then catches up with anything new or changed, exactly as a full read would show it

### User Story 1701:

- **Summary:** An open chat with nothing new costs nothing to keep fresh, and brings only what changed
- **Issues:** Igor, 2026-11-25: *"Chats load slow."* (cockpit story 346)
- **Status:** implemented in [a5f8e5f2](https://github.com/idvorkin/context-grabber/commit/a5f8e5f2) and [24fde6c0](https://github.com/idvorkin/context-grabber/commit/24fde6c0); verified by the host rung (`ChatThreadPollTests`: a 304, a delta merged by id, `full: true`, an older Cockpit, a failed read starting over), the fake Cockpit's delta and ETag answers, and the chat UI tests on the iPhone 17 and iPad Pro 11-inch (M5) simulators; not yet on a device
- **Spec:** [Chat with Larry — Chats open at once and stay fresh without the wait](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor with a chat or the chat list open
- **I want to** have it update itself without fetching everything again
- **so that** new replies arrive quickly, even on a slow connection, and nothing on screen moves when nothing changed

#### Acceptance Criteria:
- **Scenario:** Polling an open chat
- **Given:** a chat open on the phone
- **When:** it checks the Cockpit again and nothing has changed
- **Then:** the Cockpit answers *no change* with no body, nothing on screen moves, and the session log counts it; when a reply arrives or a receipt moves on, only that comes, a new message lands at the bottom and a changed one changes in place; when the Cockpit says the thread was rewritten, or any read fails, the next read is a whole one and what is on screen stays until then

### User Story 1708:

- **Summary:** Holding a thread offers the actions the Cockpit describes for it
- **Status:** implemented in [5ce92004](https://github.com/idvorkin/context-grabber/commit/5ce92004) and [9e0f5f56](https://github.com/idvorkin/context-grabber/commit/9e0f5f56); host-verified by `ChatThreadPiecesTests`; on the simulator by `ChatThreadPiecesUITests` (the menu, then Archive and Unarchive taking effect on the fake Cockpit, rung 2); checked against the live Cockpit (cockpit main 35c4c1f): the app's decoder read all 496 rows of GET /chat, and each answer of POST /chat/<key>/action was exercised on a test thread; phone verification is pending the lead's install
- **Issues:** [#1564](https://github.com/idvorkin/context-grabber/issues/1564)
- **Spec:** [Native chat — A thread's chip and link](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, holding a thread in the list
- **I want to** reach what the Cockpit knows I can do with it (open its PR, archive it: the done gesture)
- **so that** I act on a thread without opening it, and Larry can offer a new action without an app release

#### Acceptance Criteria:
- **Scenario:** Press and hold a thread with described actions
- **Given:** the Cockpit sends a thread with *Open PR #1567* and *Archive* (and *Unarchive* in Archive's place on an archived thread)
- **When:** I press and hold its row
- **Then:** the menu offers each after the row's own items; *Open …* opens the page in the browser, a copy action copies its link, and an action sent to the Cockpit takes effect there; a destructive one is shown as such; an action of a kind this build doesn't know, or a malformed one, is not offered and the rest are; there is no *Mark done*, since Archive is the done gesture

---

### User Story 1709:

- **Summary:** An action tapped while the Cockpit can't be reached waits on the phone until it is sent
- **Status:** implemented in [5ce92004](https://github.com/idvorkin/context-grabber/commit/5ce92004) and [9e0f5f56](https://github.com/idvorkin/context-grabber/commit/9e0f5f56); the note's wording in [d5d7668e](https://github.com/idvorkin/context-grabber/commit/d5d7668e), a 400 refused and another 4xx waiting alone in [5b6699c7](https://github.com/idvorkin/context-grabber/commit/5b6699c7); host-verified by `ChatActionQueueTests` (waiting, order, once per id, 200 changed:false quiet, newer message a note, 400, 404 and 409 refusals with their reasons, another 4xx waiting alone, a 5xx or no answer stopping the pass); checked against the live Cockpit (cockpit main 35c4c1f): the app's decoder read all 496 rows of GET /chat, and each answer of POST /chat/<key>/action was exercised on a test thread; phone verification is pending the lead's install
- **Issues:** [#1564](https://github.com/idvorkin/context-grabber/issues/1564)
- **Spec:** [Server-driven Grabber, offline mode](../superpowers/specs/2026-11-30-server-driven-native-design.md)

#### Use Case:
- **As** Igor, offline or with the Cockpit down
- **I want to** still archive a thread (the done gesture)
- **so that** I don't have to remember to do it again later

#### Acceptance Criteria:
- **Scenario:** Archive while offline
- **Given:** the phone can't reach the Cockpit
- **When:** I choose *Archive* from a thread's menu
- **Then:** the row says *Not sent yet: Archive*; the action is kept across a relaunch and has no expiry; once the Cockpit can be reached it is sent before the list is read, in the order tapped, once per thread and action, with the newest message the row showed; a second tap while it waits adds nothing; if the thread is already archived nothing is said; if a newer reply came meanwhile the thread stays live and its row says *Not archived: a newer message came*; if the Cockpit says the request is wrong, doesn't know the action or says it doesn't apply, it is dropped and shown as a copyable error with the Cockpit's reason; if the Cockpit can't be reached or is down, it and everything after it keep waiting; if the Cockpit answers anything else, that action keeps waiting and the ones after it are still sent

---

### User Story 1710:

- **Summary:** On an iPhone the chat list gives its width to the rows, and a thread's chips show whole
- **Status:** implemented in [97b8dd92](https://github.com/idvorkin/context-grabber/commit/97b8dd92) and [0c4d64cf](https://github.com/idvorkin/context-grabber/commit/0c4d64cf); host lint and tests, and on the simulator by `ChatThreadPiecesUITests.testOnAnIPhoneTheRowsTakeTheWidth` (rung 2); phone verification is pending the lead's install
- **Issues:** [#1576](https://github.com/idvorkin/context-grabber/issues/1576)
- **Spec:** [Native chat — Dense on the iPhone; A thread's chip and link](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, scanning the chat list on my iPhone
- **I want to** have the rows use the screen's width and every chip read in full
- **so that** I can read more of each title and tell which machine posted (*"I can't see that Mac label"*)

#### Acceptance Criteria:
- **Scenario:** A thread with a long title, a page chip and a machine chip, on an iPhone
- **Given:** the Cockpit sends a thread whose title fills two lines, with the chips *Page* and *ig-mbp-home*
- **When:** I open the chat list
- **Then:** the card around the rows sits close to the screen's edges and the row's text starts near the card's edge; the chips sit on their own line under the title, each label whole, wrapping to a next line when they don't fit; the title and the time keep the first line; on an iPad or the Mac the margins are as before

---

### User Story 1711:

- **Summary:** On an iPhone a chat row's time is compact and *Review* is one small button by the picker
- **Status:** implemented in [9e25af90](https://github.com/idvorkin/context-grabber/commit/9e25af90); host-verified by `ChatListTimeTests`; on the simulator by `ChatThreadPiecesUITests.testOnAnIPhoneTimesAreCompactAndReviewSitsByThePicker` (rung 2); phone verification is pending the lead's install
- **Issues:** [#1577](https://github.com/idvorkin/context-grabber/issues/1577)
- **Spec:** [Native chat — Dense on the iPhone](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, scanning the chat list on my iPhone
- **I want to** see how long ago in a few characters and the *Review* control take no row of its own
- **so that** more of each thread and more threads fit on the screen

#### Acceptance Criteria:
- **Scenario:** The list on an iPhone with chats that look done
- **Given:** a thread whose last message came 4 minutes ago, and 16 live chats Larry judges done
- **When:** I open the chat list on my iPhone
- **Then:** the row's time reads *4m* (*now* under a minute, *20h*, *3d*, then the date from a week on, the year added when it isn't this year); a small *Review* button showing 16 sits on the *All* / *New* picker's line, and a tap on it starts Review as before; there is no separate *16 chats look done* line, except above the results while I search, where the picker isn't shown; on an iPad or the Mac the time reads *4 min. ago* and the Review line is as before

---

### User Story 1712:

- **Summary:** A chat row has no chevron
- **Status:** implemented in [d72df777](https://github.com/idvorkin/context-grabber/commit/d72df777); checked on the simulator by the list's screenshot from `ChatThreadPiecesUITests` (rung 2: the chevron is not an accessibility element, so no assertion can see it); phone verification is pending the lead's install
- **Issues:** [#1579](https://github.com/idvorkin/context-grabber/issues/1579)
- **Spec:** [Native chat — Dense on the iPhone](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, scanning the chat list
- **I want to** rows without the chevron at their end
- **so that** the width goes to the title and the message instead of telling me what a tap does

#### Acceptance Criteria:
- **Scenario:** The chat list
- **Given:** a list of threads
- **When:** I open the chat list, on an iPhone, an iPad or the Mac
- **Then:** no row ends in a chevron; a tap on a row still opens its thread, and a long press and the swipes work as before; while ticking in *Select*, a row's arrow that opens the chat without ticking it is still there

### User Story 2038:

- **Summary:** A thread my Macs post in never notifies me, Larry's replies there included
- **Status:** native app only: implemented in [a039600b2](https://github.com/idvorkin/context-grabber/commit/a039600b2); verified by `ChatNotifyQuietTests` (host, real rows captured from the live Cockpit: Larry's reply in the Mac builder thread igor2-88g.2035 is quiet, his reply in igor2-88g.2044, which Igor started, notifies; the Mac-thread case fails with the rule off; a thread that can't be read still notifies; the log line names thread, speaker and why); a background check on the phone still for Igor
- **Issues:** context-grabber-jqfr
- **Spec:** [Chat with Larry in Grabber Native — Mac threads stay quiet](../superpowers/specs/2026-10-25-native-chat-design.md)

Igor, 2026-12-04: *"Slow down what the Mac is building... no notifications for Mac threads."* and *"I want messages
from larry to give notifications only larry to Igor, not larry to the mac threads."*

#### Use Case:
- **As** Igor, whose Macs post a running stream of build updates into chat, and Larry answers them there
- **I want** nothing in those threads to buzz my phone or my watch
- **so that** a notification means Larry has something for me

#### Acceptance Criteria:
- **Scenario:** Larry replies in a Mac thread, and in a thread I started
- **Given:** a thread one of my Macs has posted in, and a thread I started with no Mac in it, each with a new reply
  from Larry
- **When:** the phone's background check runs
- **Then:** the Mac thread raises no notification on the phone or the watch but still counts as unread, the thread I
  started raises one, and the log names each reply's thread, speaker and why

---

### User Story 2050:

- **Summary:** Opening a chat marks it read only up to what the phone showed me
- **Status:** native app only: implemented in [35f36740](https://github.com/idvorkin/context-grabber/commit/35f36740); verified by `ChatSeenTests` (host, rows captured from the live Cockpit: the mark names the newest message shown, never a later one; nothing shown marks the thread as before; same_second and failures leave it unmarked) and the chat smoke (a reply's thread is read and marked seen)
- **Issues:** context-grabber-gwnt
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor reading a chat while Larry is still answering
- **I want** a reply that arrives just after the phone read the chat to stay unread
- **so that** I never miss a reply the phone never showed me

#### Acceptance Criteria:
- **Scenario:** A reply lands between the read and the mark
- **Given:** a chat I open, whose newest message on the phone is Larry's reply A
- **When:** reply B reaches the Cockpit after the phone read the chat but before it marks it read
- **Then:** the chat is marked read through A only, B still counts as unread here and on the laptop, and the next read
  shows B and marks it

---

### User Story 1765:

- **Summary:** On the iPad, a chat opened in one Chat window opens in the other too
- **Status:** built in 130118598 with bead context-grabber-ght3's fix, accepted by Larry for Igor on 2026-12-03 so a widget tap can close what Chat has open; not verified yet, since no test opens Chat in two windows at once; each window keeping its own chat is bead context-grabber-b2fk
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-b2fk

#### Use Case:
- **As** Igor, with Chat on the home screen and in a window of its own on my iPad
- **I want** to know what a chat opened in one window does to the other
- **so that** it isn't a surprise

#### Acceptance Criteria:
- **Scenario:** A chat opened from a row
- **Given:** Chat up in two windows on my iPad, both on the list
- **When:** I tap a chat in one of them
- **Then:** that chat opens in both, and Back in either closes it in both, as a link's chat already did
