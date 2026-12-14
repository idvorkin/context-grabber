# Feeding Larry: decisions

Larry's asks: answering them from the chat or the card, searching them, and the alert that a new one waits.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 830:

- **Summary:** Answer Larry's decision from its chat
- **Status:** native app: implemented on branch `native/878-decision-cards` (6b5534a2: the answer is Igor's message in the chat the ask continues); verified on the host (`just native-test`: `ChatDecisionsTests`), the Mac build (`just native-build-mac`) and the simulator: `ChatDecisionUITests` passed three runs of three on the iPhone 17 simulator against the fake Cockpit (8f5d70ca: the thread screen's identifier had hidden the card's; 6b5534a2: the ask's `thread` and `post_to_chat`), the answer arriving as Igor's *Decided: Ramen* in the thread the ask was filed from; the real Cockpit's `post_to_chat` and the phone not yet; 41071987: a read that began before an answer is dropped, so the card can't come back, and offline a thread shows no card, verified on the host and the Mac build, the simulator not yet #1575 (7575731d: every option button, *Other…* included, one rounded-rectangle shape at any height instead of `.bordered`'s capsule): verified on the host (`just test`) and the iPhone 17 simulator (`ChatDecisionUITests.testALongOptionKeepsItsCornersClearOfItsWords`, with its kept screenshot of several-line options on *Decisions*); on the phone after the next install.
- **Issues:** [#878](https://github.com/idvorkin/context-grabber/issues/878), [#1575](https://github.com/idvorkin/context-grabber/issues/1575) (the long options' pill corners cut into their words); context-grabber-46no (the long-option UI test assumed the option wraps, which it doesn't at an iPad's width)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, reading a chat where Larry put a question to me
- **I want to** see the question's card at the top and answer it with one tap
- **so that** I decide where I'm already talking with Larry, without opening the Cockpit

#### Acceptance Criteria:
- **Scenario:** Tapping an option on the card in its thread
- **Given:** an open chat that an open ask continues (Larry filed it from that chat, or it is the chat's own bead), its card pinned at the top with the question, Larry's context, one button per option, the default (or else the recommended) option marked and, when it has one, its expiry; every option button, *Other…* included, has the same gently rounded corners whatever its height, so no several-line option's label, detail or mark runs into a corner (#1575: such an option was drawn as a pill whose round ends cut into its last line and its *Default* mark)
- **When:** I tap an option
- **Then:** the Cockpit records it exactly as an answer on its own card, and the card gives way to my answer as my own message in the thread, *Decided: \<label>*, there on the laptop too; when the Cockpit couldn't write that message (or is one from before it could), the card gives way to *You decided: \<label>* instead; a refused or failed answer leaves the card with its buttons live and a copyable problem; an ask answered elsewhere says *Already answered elsewhere* and leaves; one changed since it loaded says so and shows the new version; an expired ask is still answerable

---

### User Story 831:

- **Summary:** See on the list which chats have a decision waiting
- **Status:** native app: implemented on branch `native/878-decision-cards` (6b5534a2: marked by the ask's `thread`); verified on the host (`just native-test`: `ChatDecisionsTests`, which threads are marked, with the fallback for a Cockpit that sends none), the Mac build (`just native-build-mac`) and the simulator: `ChatDecisionUITests` passed three runs of three on the iPhone 17 simulator against the fake Cockpit (8f5d70ca: the thread screen's identifier had hidden the card's; 6b5534a2: the ask's `thread` and `post_to_chat`); the phone not yet; 41071987: offline the marks and the row go even after an earlier read, and a read from before an answer can't bring a mark back, verified on the host and the Mac build, the simulator not yet
- **Issues:** [#878](https://github.com/idvorkin/context-grabber/issues/878)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, looking down the Chat list
- **I want to** see which chats hold a decision Larry is waiting on
- **so that** I open those first instead of opening each chat to find out

#### Acceptance Criteria:
- **Scenario:** The list with an ask that continues one chat
- **Given:** a chat that an open ask continues, and others that none does
- **When:** the Chat list opens or I pull it
- **Then:** only that chat's row says *Decision waiting*; once the ask is answered, snoozed, closed or abandoned the mark goes, at once when I did it on this phone and on the next read of the list when it was done elsewhere; offline, no row is marked; a read that fails leaves the marks as they were and says nothing on the list, which is otherwise unchanged

---

### User Story 832:

- **Summary:** Open every waiting decision from one row
- **Status:** native app: implemented on branch `native/878-decision-cards` (6b5534a2: *Open chat* by the ask's `thread`); verified on the host (`just native-test`: `ChatDecisionsTests`, the order and the count), the Mac build (`just native-build-mac`) and the simulator: `ChatDecisionUITests` passed three runs of three on the iPhone 17 simulator against the fake Cockpit (8f5d70ca: the thread screen's identifier had hidden the card's; 6b5534a2: the ask's `thread` and `post_to_chat`); *Open chat* itself is not driven by a UI test; the phone not yet; 41071987: offline *Decisions* lists no asks, verified on the host and the Mac build, the simulator not yet; #1072: a card answered, closed or abandoned on *Decisions* gave way at once only in the model, its finished row taking over the card's view, in [5e547564](https://github.com/idvorkin/context-grabber/commit/5e547564); verified by `ChatDecisionUITests.testTheLastDecisionFinishedOnDecisionsLeavesItsLine` on the iPhone 17 simulator (red before, green after, the class green), the host and the Mac build; the Mac app itself not yet
- **Issues:** [#878](https://github.com/idvorkin/context-grabber/issues/878), [#1072](https://github.com/idvorkin/context-grabber/issues/1072)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, with a few minutes to clear what Larry is waiting on
- **I want to** open all the open decisions at once as cards
- **so that** I can answer them one after another, including the ones that have no chat

#### Acceptance Criteria:
- **Scenario:** Opening *Decisions*
- **Given:** open asks on the Cockpit, some continuing a chat and some on no chat
- **When:** I tap *Decisions (N)*, the row under Larry's pinned thread
- **Then:** every open ask shows as a card, soonest to expire first and those with no expiry after, each answerable as in its chat and each with *Open chat*, which opens the chat the ask continues (or else its own, empty) to talk it over; an answer given here leaves the line *You decided: \<label>*; an answered card leaves the list and the count drops; a card answered, closed or abandoned there gives way to its line at once, the last one too, never staying on screen answered and still tappable (#1072); with no open ask there is no row; a list that can't be read shows a copyable problem

---

### User Story 833:

- **Summary:** Snooze, close or abandon a decision from its card
- **Status:** native app: implemented on branch `native/878-decision-cards` (6b5534a2: a close or an abandon writes Igor's message into the ask's chat); verified on the host (`just native-test`: `ChatDecisionsTests`, the requests, `post_to_chat` and what each answer means) and the Mac build (`just native-build-mac`); the menu is not driven on the simulator, against the real Cockpit or on the phone; #1072: a card answered, closed or abandoned on *Decisions* gave way at once only in the model, its finished row taking over the card's view, in [5e547564](https://github.com/idvorkin/context-grabber/commit/5e547564); verified by `ChatDecisionUITests.testTheLastDecisionFinishedOnDecisionsLeavesItsLine` on the iPhone 17 simulator (red before, green after, the class green), the host and the Mac build; the Mac app itself not yet
- **Issues:** [#878](https://github.com/idvorkin/context-grabber/issues/878), [#1072](https://github.com/idvorkin/context-grabber/issues/1072)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, facing a decision I can't or won't make now
- **I want to** snooze it, close it with a reason, or abandon it from the card's menu
- **so that** it stops waiting on me in the right way, as on the Cockpit's own card

#### Acceptance Criteria:
- **Scenario:** The card's ⋯ menu
- **Given:** a decision card, in its chat or under *Decisions*
- **When:** I pick *Snooze* (*Later today*, *Tomorrow morning*, *Next week*), *Close…* with a one-line reason, or *Abandon* with one of the Cockpit's reasons or none
- **Then:** the Cockpit does what its own card does, leaving *Decisions* and its row's mark; in the ask's chat a close or an abandon becomes my message, *Closed: \<reason>* or *Abandoned[: \<reason>]*, and the card gives way to it; a snooze, a card on *Decisions*, or a message the Cockpit couldn't write gives way to *Snoozed until \<when>*, *Closed* or *Abandoned*; *Close* can't be sent without a reason; a refusal leaves the card with a copyable problem, and an ask already finished elsewhere says *Already answered elsewhere*

---

### User Story 1128:

- **Summary:** Answer a decision in my own words with *Other*
- **Status:** native app: implemented in [f779b0fb](https://github.com/idvorkin/context-grabber/commit/f779b0fb); verified on the host (`just native-test`: `ChatDecisionsTests`, which labels are Larry's *Other*, when the card adds its own, a tap on his opening the field and never answering, the words sent as *DECISION: \<words\>*), the Mac build (`just native-build-mac`) and the simulator (`just test-ladder --rung 2`, 2026-11-22): `ChatDecisionUITests.testOtherAnswersInIgorsOwnWords` and `testLarrysOwnOtherOpensTheFieldAndNeverSendsTheBareWord` on the iPhone 17 simulator against the fake Cockpit, the class green, and `WhiteboardQuestionUITests` on the iPad simulator (no *Other* in the popup); dictating into the field and the real Cockpit are the phone's to show
- **Issues:** bead context-grabber-sm4l (Igor, 2026-11-22, Cockpit thread igor2-88g.1620: *"When we have a decision card it always needs to have an other so I can add another option. In this case I didn't understand what finger draw was about."*); bead context-grabber-1zyc (the same request, closed as its duplicate)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Other*, *Answering in his own words*

#### Use Case:
- **As** Igor, looking at a decision card whose options don't fit, or that I don't understand
- **I want to** pick *Other* and type or dictate my own answer
- **so that** Larry gets what I actually think, not the nearest option, without leaving the card for the chat

#### Acceptance Criteria:
- **Scenario:** Answering with my own words
- **Given:** a decision card, in its chat or under *Decisions*, whose options include none labelled *Other*
- **When:** I tap *Other…* under the options, type or dictate my words in the field it opens, and tap *Send*
- **Then:** the Cockpit takes *DECISION: \<my words\>* as the Inbox's free-text answer, and the card gives way to *Decided: \<my words\>* as my message in the ask's chat (or *You decided: \<my words\>* where no message could be written); *Send* is off until there are words; a refusal leaves the card, my words still in the field, with a copyable problem

---

### User Story 1129:

- **Summary:** Larry's own *Other*, *Something else* or *Type your own answer* opens the field instead of answering
- **Status:** native app: implemented in [f779b0fb](https://github.com/idvorkin/context-grabber/commit/f779b0fb); verified on the host (`just native-test`: `ChatDecisionsTests`, which labels are Larry's *Other*, when the card adds its own, a tap on his opening the field and never answering, the words sent as *DECISION: \<words\>*), the Mac build (`just native-build-mac`) and the simulator (`just test-ladder --rung 2`, 2026-11-22): `ChatDecisionUITests.testOtherAnswersInIgorsOwnWords` and `testLarrysOwnOtherOpensTheFieldAndNeverSendsTheBareWord` on the iPhone 17 simulator against the fake Cockpit, the class green, and `WhiteboardQuestionUITests` on the iPad simulator (no *Other* in the popup); dictating into the field and the real Cockpit are the phone's to show; extended in [1948b3af](https://github.com/idvorkin/context-grabber/commit/1948b3af) (bead context-grabber-sm4l reopened: keyed *other* or labelled *Something else* and the like, the board's popup drawing Larry's option and putting the cursor in *Your own answer*, the wire refusing a bare label or no words); verified on the host (`just native-test`: `ChatDecisionsTests.testAnOwnAnswerOptionIsOtherByKeyOrByWhatItSays`, `testAnEmptyOrBareOwnAnswerIsNeverSent`, `testAnEmptyOwnAnswerNeverReachesTheCockpit`), the Mac build (`just native-build-mac`) and the simulator (2026-11-22, through the build lane and the wrapper against the fake Cockpit, its ask keyed *other* labelled *Something else*): `ChatDecisionUITests` 5/5 on the iPhone 17, `WhiteboardQuestionUITests` 2/2 on the iPad Pro 11-inch (M5), `testLarrysSomethingElseTakesTheCursorToTheOwnAnswer` new
- **Issues:** bead context-grabber-sm4l (Igor, 2026-11-22, Cockpit thread igor2-88g.1620: *"When we have a decision card it always needs to have an other so I can add another option. In this case I didn't understand what finger draw was about."*); bead context-grabber-1zyc (the same request, closed as its duplicate); bead context-grabber-sm4l reopened (Igor, 2026-11-22 14:14, Cockpit thread igor2-88g.1620: he picked Larry's *Something else / Type your own answer* (key *other*), the phone sent *DECISION: Something else* with no words, and no text box opened — *"when I type my own answer I [should get] a text box"*)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Other*, *Answering in his own words*

#### Use Case:
- **As** Igor, on a card where Larry already offered his own way to answer in my words
- **I want to** have his option open the field for my own words
- **so that** there is one *Other*, and Larry never gets the option's bare label, or an empty answer, as my answer

#### Acceptance Criteria:
- **Scenario:** Larry already offered *Other*
- **Given:** a card in Chat whose own options include an own-answer option: keyed *other*, or labelled *Other*, *Something else*, *Type your own answer*, *Your own answer*, *None of these* or *None of the above* (any case, any punctuation around it, alone or as half of a label like *Something else / Type your own answer*)
- **When:** I look at it and tap Larry's option
- **Then:** there is no second *Other…*; his option opens the same field instead of answering, *Send* is off until I have typed or dictated words, and the Cockpit never receives its bare label (*DECISION: Something else*) or an empty answer, only my words

---

### User Story 1130:

- **Summary:** On the board's question card, Larry's *Other* puts me in *Your own answer*
- **Status:** native app: implemented in [f779b0fb](https://github.com/idvorkin/context-grabber/commit/f779b0fb); verified on the host (`just native-test`: `ChatDecisionsTests`, which labels are Larry's *Other*, when the card adds its own, a tap on his opening the field and never answering, the words sent as *DECISION: \<words\>*), the Mac build (`just native-build-mac`) and the simulator (`just test-ladder --rung 2`, 2026-11-22): `ChatDecisionUITests.testOtherAnswersInIgorsOwnWords` and `testLarrysOwnOtherOpensTheFieldAndNeverSendsTheBareWord` on the iPhone 17 simulator against the fake Cockpit, the class green, and `WhiteboardQuestionUITests` on the iPad simulator (no *Other* in the popup); dictating into the field and the real Cockpit are the phone's to show; extended in [1948b3af](https://github.com/idvorkin/context-grabber/commit/1948b3af) (bead context-grabber-sm4l reopened: keyed *other* or labelled *Something else* and the like, the board's popup drawing Larry's option and putting the cursor in *Your own answer*, the wire refusing a bare label or no words); verified on the host (`just native-test`: `ChatDecisionsTests.testAnOwnAnswerOptionIsOtherByKeyOrByWhatItSays`, `testAnEmptyOrBareOwnAnswerIsNeverSent`, `testAnEmptyOwnAnswerNeverReachesTheCockpit`), the Mac build (`just native-build-mac`) and the simulator (2026-11-22, through the build lane and the wrapper against the fake Cockpit, its ask keyed *other* labelled *Something else*): `ChatDecisionUITests` 5/5 on the iPhone 17, `WhiteboardQuestionUITests` 2/2 on the iPad Pro 11-inch (M5), `testLarrysSomethingElseTakesTheCursorToTheOwnAnswer` new
- **Issues:** bead context-grabber-sm4l (Igor, 2026-11-22, Cockpit thread igor2-88g.1620: *"When we have a decision card it always needs to have an other so I can add another option. In this case I didn't understand what finger draw was about."*); bead context-grabber-1zyc (the same request, closed as its duplicate); bead context-grabber-sm4l reopened (Igor, 2026-11-22 14:14, Cockpit thread igor2-88g.1620: he picked Larry's *Something else / Type your own answer* (key *other*), the phone sent *DECISION: Something else* with no words, and no text box opened — *"when I type my own answer I [should get] a text box"*)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Other*, *Answering in his own words*, [Question cards on the board](../superpowers/specs/2026-11-16-whiteboard-question-cards-design.md)

#### Use Case:
- **As** Igor, answering a question card on a board
- **I want to** have Larry's *Other* (or *Something else*) take me to the popup's own *Your own answer* field
- **so that** picking it lets me type or dictate my answer, and the popup never offers two fields for the same thing

#### Acceptance Criteria:
- **Scenario:** The board's question card
- **Given:** a question card's popup on a board, which already has *Your own answer* under the card (story 882), for an ask whose options include Larry's own-answer option (keyed *other*, or labelled as in story 1129)
- **When:** I tap Larry's option
- **Then:** nothing is sent; the cursor is in *Your own answer* with the keyboard up, *Send* stays off until there are words, and *Send* answers with my words; the card in the popup has no *Other…* of its own

---

### User Story 1131:

- **Summary:** Fold a decision card to one line, and open it again
- **Status:** native app: implemented in '22a78654', fixed after review in '2a4b6fca' (rebased from 'a4613ba7'), 'a022023c' and '08db3051', on branch `native/decision-fold-fjh0`; verified on the host (`just native-test`: `ChatDecisionFoldsTests`, the fold per ask, its saved list, the cap), the Mac build (`just native-build-mac`), and on the iPhone 17 simulator (`just test-ladder`: `ChatDecisionUITests.testACardFoldsToItsLineStaysFoldedAndOpensAgain` folds a card on *Decisions*, finds it folded in its thread with the row's mark and the count unchanged, still folded after a relaunch, and opens it again; nothing posted to the Cockpit); after review round 1 ('a4613ba7') the simulator was re-run: `ChatDecisionUITests` 4/4 on the iPhone 17 simulator, and the smoke's *chat: the decision card folded and reopened from its line* passed; not yet on the phone or the iPad
- **Issues:** bead context-grabber-fjh0
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Folding a card*

#### Use Case:
- **As** Igor, with a decision I'm not ready to make sitting at the top of a thread or on *Decisions*
- **I want to** fold its card to one line and open it again when I'm ready
- **so that** it stops filling the screen without my answering, closing or snoozing it

#### Acceptance Criteria:
- **Scenario:** I put a decision card aside and return to it
- **Given:** a decision card, in its chat or under *Decisions*
- **When:** I tap the chevron beside its **⋯**, even while a request is on its way
- **Then:** it becomes one line with the question and a downward chevron. Folding sends nothing, and the row's *Decision waiting* and *Decisions (N)* stay the same. The fold survives leaving the screen, opening the ask in its other place, and restarting the app on this device. Outside the [typing layout](#user-story-1716), tapping the line brings back the whole card, including any context I expanded and any own answer I had begun under *Other…* on that screen, and keeps it open next time.

### User Story 1132:

- **Summary:** Search the asks on *Decisions* by title and content, the answered ones too
- **Status:** native app: implemented in '2158881f' and '6a963e19', with its docs and screenshot in '446b4547', on branch `native/inbox-search-4dme`; verified on the host (`just native-test`: `ChatAskSearchTests`, the answer with empty and missing matches, the counts and the count line, the 400 and the 502, the request's escaping, the highlights, a row's tap; `test-fake-cockpit-ops.py`, the fake's `/asks/search`), the Mac build (`just native-build-mac`), and on the iPad Pro 11-inch (M5) simulator (`ChatAskSearchUITests`: an option's word finds the ask with its *option* line and *1 open · 0 answered*, an answered-only match says *No asks match.* and *0 open · 1 answered (tick to show)* and shows once *Answered too* is ticked, a 502 is a copyable problem, a tap opens the chat with the ask's card, and its kept screenshot shows the words marked in the option and context lines; `ChatDecisionUITests` 6/6 there too); the box moved above the rows on the iPhone in [43929f0b](https://github.com/idvorkin/context-grabber/commit/43929f0b) (it was in iOS's bottom toolbar there); `ChatAskSearchUITests` not yet run on a device; Escape from a hardware keyboard is the system's search Cancel, not tested; verified on the iPhone 17 simulator too (context-grabber-du4s): `ChatAskSearchUITests.testSearchFindsAsksByTheirWordsAndAnsweredOnesBehindTheTick` passed against the fake Cockpit on main at cc313416f, 2026-12-08; a failed search's problem clears as soon as the words or the tick change in [487639cb](https://github.com/idvorkin/context-grabber/commit/487639cb) (story 2059), verified only by reading the code
- **Issues:** bead context-grabber-4dme
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Searching the asks*

#### Use Case:
- **As** Igor looking for a decision I remember a few words of
- **I want to** type them into the search box on *Decisions* and see the asks that say them, wherever they say them
- **so that** I can find an ask, open or long answered, on the phone as on the Cockpit's Inbox

#### Acceptance Criteria:
- **Scenario:** A word only in the ask's body
- **Given:** an open ask whose context, an option or its conversation says "ramen", and whose question does not
- **When:** I type "ramen" in the box on *Decisions*
- **Then:** once I pause, the list is that ask, with a line under its question saying where it matched (*option*) and
  the word marked, and the count line reads *1 open · 0 answered*

- **Scenario:** Several words, any order
- **Given:** an ask titled "Reconnect the Kindle Scribe Drive token?"
- **When:** I type "kindle reconnect"
- **Then:** it is found: every word must appear somewhere, case ignored, and characters like `.` and `<` are just characters

- **Scenario:** Only an answered ask matches
- **Given:** the only ask that matches was answered last month
- **When:** I search
- **Then:** the list says *No asks match.* and the count reads *0 open · 1 answered (tick to show)*; ticking *Answered
  too* shows it, after any open ones

- **Scenario:** Opening a found ask
- **Given:** a found row for an open ask Larry filed from a chat
- **When:** I tap it
- **Then:** that chat opens with the ask's card at the top; an answered ask opens its own chat, or its page on the Cockpit
  when Chat doesn't have it

- **Scenario:** The search fails
- **Given:** the Cockpit can't read its beads (a 502), or can't be reached
- **When:** I search
- **Then:** a copyable problem shows in place of the rows, carrying the words and the status; emptying the box brings the
  cards back as they were

---

### User Story 2055:

- **Summary:** The Chat list's search box finds Larry's asks too, answered ones included, so an ask can be found with none open
- **Status:** native app: implemented in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) and [0aa12df7](https://github.com/idvorkin/context-grabber/commit/0aa12df7); verified on the host (`just native-test`: `ChatListAsksTests`, open before answered in the Cockpit's order, asks for earlier words never shown, *No chats match.* only when neither matches and both have answered; `test-fake-cockpit-ops.py`, the fake's `/fake/answered-ask` and `/fake/ask-search-down`), the Mac build (`just native-build-mac`), and the iPhone 17 simulator against the fake Cockpit (`ChatAskSearchUITests.testTheChatListsBoxFindsAnAnsweredAskWithNoneOpenAndOpensIt`: no *Decisions* row, "downtown agency" shows the *Asks* group alone with the answered ask and *0 open · 1 answered*, no *No chats match.*, a 502 from the ask search is a copyable problem while the matching chat still shows, a tap lands on the ask's own chat; with `ChatAskSearchUITests` and `ChatThreadSearchUITests` 3/3); not yet on a device
- **Issues:** bead context-grabber-8o9y
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Asks in the Chat list's search*

#### Use Case:
- **As** Igor remembering a few words of a decision Larry asked me, when no ask is open and *Decisions* has no row
- **I want to** type them into the search box already on the Chat list and see the asks that say them under the chats
- **so that** an answered ask is one search away on the phone, as on the Cockpit's Inbox

#### Acceptance Criteria:
- **Scenario:** An answered ask with none open
- **Given:** no ask is open, and an answered ask's answer says "downtown agency", which no chat says
- **When:** I type "downtown agency" in the Chat list's box
- **Then:** once I pause, an *Asks* group shows with that ask marked *Answered*, its *answer* line with the words marked,
  and the count *0 open · 1 answered*, and no *No chats match.* line

---

### User Story 2056:

- **Summary:** Found chats come first, then the *Asks* group, open asks before answered ones, with no tick
- **Status:** native app: implemented in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) and [0aa12df7](https://github.com/idvorkin/context-grabber/commit/0aa12df7); verified on the host (`just native-test`: `ChatListAsksTests`, open before answered in the Cockpit's order); not yet on a device
- **Issues:** bead context-grabber-8o9y
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Asks in the Chat list's search*

#### Use Case:
- **As** Igor searching the Chat list's box for a decision Larry asked me ([story 2055](#user-story-2055))
- **I want to** see the chats first and then the asks, the open ones before the answered
- **so that** what still needs me sits above what is settled

#### Acceptance Criteria:
- **Scenario:** Chats and asks together, in order
- **Given:** words that a chat, an open ask and an answered ask all say
- **When:** I search them
- **Then:** the chats show first, then the *Asks* group: the open ask, then the answered one; no tick is needed

---

### User Story 2057:

- **Summary:** Tapping an ask found from the Chat list opens its chat, or its page on the Cockpit
- **Status:** native app: implemented in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) and [0aa12df7](https://github.com/idvorkin/context-grabber/commit/0aa12df7); verified on the iPhone 17 simulator against the fake Cockpit (`ChatAskSearchUITests.testTheChatListsBoxFindsAnAnsweredAskWithNoneOpenAndOpensIt`: a tap on the answered ask lands on its own chat); not yet on a device
- **Issues:** bead context-grabber-8o9y
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Asks in the Chat list's search*

#### Use Case:
- **As** Igor searching the Chat list's box for a decision Larry asked me ([story 2055](#user-story-2055))
- **I want to** tap a found ask and land where it was asked
- **so that** I can read or pick up the conversation behind it

#### Acceptance Criteria:
- **Scenario:** Opening a found ask
- **Given:** the found answered ask has its own chat in the app
- **When:** I tap its row
- **Then:** that chat opens; an open ask opens the chat with its card at the top, and an ask Chat doesn't have opens its
  page on the Cockpit

---

### User Story 2058:

- **Summary:** A failed ask search on the Chat list is a copyable problem while the found chats still show
- **Status:** native app: implemented in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) and [0aa12df7](https://github.com/idvorkin/context-grabber/commit/0aa12df7); verified on the host (`test-fake-cockpit-ops.py`, the fake's `/fake/ask-search-down`) and the iPhone 17 simulator against the fake Cockpit (`ChatAskSearchUITests.testTheChatListsBoxFindsAnAnsweredAskWithNoneOpenAndOpensIt`: a 502 from the ask search is a copyable problem while the matching chat still shows); not yet on a device
- **Issues:** bead context-grabber-8o9y
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Asks in the Chat list's search*

#### Use Case:
- **As** Igor searching the Chat list's box for a decision Larry asked me ([story 2055](#user-story-2055))
- **I want to** keep the chats the search found when the asks can't be searched, and see why
- **so that** one broken half of the search never hides the other

#### Acceptance Criteria:
- **Scenario:** The ask search fails
- **Given:** the Cockpit answers the ask search with a 502 while its chat search works
- **When:** I search words a chat's title says
- **Then:** that chat's row shows, and in the *Asks* group's place a copyable problem names the words and the 502

---

### User Story 2059:

- **Summary:** Asks or a failure found for earlier words never show under the new words in the Chat list's box
- **Status:** native app: implemented in [6135da6c](https://github.com/idvorkin/context-grabber/commit/6135da6c) and [0aa12df7](https://github.com/idvorkin/context-grabber/commit/0aa12df7); verified on the host (`just native-test`: `ChatListAsksTests`, asks for earlier words never shown, *No chats match.* only when neither matches); the old words' problem cleared as the words change in [487639cb](https://github.com/idvorkin/context-grabber/commit/487639cb), verified only by reading the code; not yet on a device
- **Issues:** bead context-grabber-8o9y
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Asks in the Chat list's search*

#### Use Case:
- **As** Igor searching the Chat list's box for a decision Larry asked me ([story 2055](#user-story-2055))
- **I want to** change the words and see only what the new words found
- **so that** the list never mixes answers to two different searches

#### Acceptance Criteria:
- **Scenario:** Changed words don't show the old words' asks
- **Given:** an ask search for some words came back, found asks or failed
- **When:** I change the words in the box
- **Then:** until the new words' ask search comes back, neither the asks nor the problem from the old words show under
  the new words' chats; one ask search goes once typing rests; nothing matching at all says *No chats match.*

---

### User Story 1603:

- **Summary:** A long decision card at the top of its thread scrolls inside itself instead of covering the chat
- **Status:** native app: implemented in [b4c4ed4f](https://github.com/idvorkin/context-grabber/commit/b4c4ed4f) and [1a248af4](https://github.com/idvorkin/context-grabber/commit/1a248af4); verified by host tests (`just native-test`, `ChatDecisionCapTests`), the Mac build, and the iPad simulator (rung 2: `ChatDecisionUITests` 7/7, `testALongCardInItsThreadScrollsInsideAndLeavesTheChatOnScreen`: the card stays at its cap, about 60% of the thread, the context opens inside it and scrolls to the last option, the message bar stays on screen); not yet seen on a device. No iPhone runs (whiteboard work, Igor 2026-11-22)
- **Issues:** bead context-grabber-o2i2, formerly 97s (Larry, 2026-11-22, Cockpit thread igor2-88g.1620: *"an expanded chat message/card grows to its full height instead of scrolling within a bounded height"*)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *A long card at the top of its thread*

#### Use Case:
- **As** Igor, in a chat whose decision card has a long context from Larry
- **I want to** open the whole context and still see the chat, the message bar and the card's own controls
- **so that** reading the whole question never pushes the conversation, the options or the fold off the screen

#### Acceptance Criteria:
- **Scenario:** Opening a context longer than the screen
- **Given:** a decision card at the top of its chat whose context runs past the screen
- **When:** I tap the context to see all of it
- **Then:** the card stops at about 60% of the chat's height; the question, the fold chevron and the **⋯** stay at its
  top; I scroll inside the card to read the rest and reach the last option; the conversation and the message bar stay
  on screen under it; tapping the context again closes it to its first lines and the card shrinks back; a card whose
  whole context and options fit is drawn at its own height, as before, with nothing to scroll

---

### User Story 1703:

- **Summary:** A link in a decision card's context opens when I tap it
- **Status:** native app: implemented in [66f07147](https://github.com/idvorkin/context-grabber/commit/66f07147), the card's context drawn with the chat bubble's link detection; verified by the lint and host rungs (`just test`) and the iPad Pro 11-inch (M5) simulator (rung 2, 2026-11-29: `ChatDecisionUITests` 8/8 against the fake Cockpit, `testALinkInTheContextOpensInSafari` new: the address is a link on *Decisions* and a tap opens Safari; the fold and long-card tests still open and close the context with a tap); the thread's card, the whiteboard popup and a device not yet seen
- **Issues:** bead context-grabber-7p7e (Igor via Larry, 2026-11-29 11:25: *"ask cards should make URLs in the context
  tappable"*; on ask igor2-88g.1897 the pick-page link in the card's context was plain text)
- **Spec:** [Decision cards in Chat](../superpowers/specs/2026-11-14-chat-decision-cards-design.md), *Links in the context*

#### Use Case:
- **As** Igor, reading a decision card whose context names a page to look at
- **I want to** tap the address in the context and have the page open
- **so that** I can see what Larry is asking about without copying the address by hand

#### Acceptance Criteria:
- **Scenario:** A context with a web address
- **Given:** a decision card, in its chat or on *Decisions*, whose context holds a web address
- **When:** I look at the card and tap the address
- **Then:** the address is drawn as a link in the accent colour and the rest of the context looks as before; the tap
  opens the page as a link in a chat message does (a Cockpit thread the app knows in the app, any other page in the
  browser); a tap elsewhere on the context still opens or closes it; a context with no address is unchanged

---

### User Story 1713:

- **Summary:** A new decision alerts me on my phone, with nothing private in the alert
- **Status:** implemented in [94459cf7](https://github.com/idvorkin/context-grabber/commit/94459cf7): Grabber's half, showing the alert as a banner unless that ask's card is on screen; the Cockpit's half is Larry's (live on cockpit e63a3b7e9ef4); reading the alert's payload host-verified by `AskPushTests`; phone verification is pending the lead's install
- **Spec:** [Ask notifications — Decision](../superpowers/specs/2026-12-01-ask-notifications-design.md)

#### Use Case:
- **As** Igor, away from the Cockpit
- **I want to** an alert when a new decision lands in my Inbox
- **so that** I answer it while it matters, without opening the app to look

#### Acceptance Criteria:
- **Scenario:** A new open ask
- **Given:** this phone is enrolled and approved, and alerts are allowed for Grabber
- **When:** Larry files a new open ask, or promotes one onto my Inbox
- **Then:** one alert shows, reading "New decision" and nothing more (not the ask's title, unless I have turned that on in the Cockpit), even when Grabber is closed; an answered, closed or snoozed ask, or an edit, sends nothing; with Grabber open the alert shows as a banner unless that ask's card is already on screen

### User Story 1714:

- **Summary:** Tapping the alert lands on that decision's card, directly
- **Status:** implemented in [94459cf7](https://github.com/idvorkin/context-grabber/commit/94459cf7); payload, link and routing host-verified by `AskPushTests`; the simulator checks are `AskAlertUITests` (rung 2); phone verification is pending the lead's install; the fix for words carried to another decision's card, bead context-grabber-rr2y, is in 1b4c18a62 and passed on the iPhone 17 simulator in the pipeline's review turn, not yet run by the lane
- **Spec:** [Ask notifications — Decision](../superpowers/specs/2026-12-01-ask-notifications-design.md)
- **Issues:** bead context-grabber-rr2y (words typed on one decision's card stayed when another's opened over it)

#### Use Case:
- **As** Igor, tapping a "New decision" alert
- **I want to** the app to open straight onto that decision's card
- **so that** I answer it in one step, not after the thread list or the Decisions list (never a multi-hop)

#### Acceptance Criteria:
- **Scenario:** Tapping the alert, or opening its link
- **Given:** an alert for an open ask, or the link `grabbernative://ask?id=<ask id>`
- **When:** I tap it, with Grabber closed or already open on any screen
- **Then:** the first screen I see is that ask's card, read fresh from the Cockpit, answerable there; no other screen shows first; an ask no longer open says so and offers *Decisions*; with the Cockpit unreachable a copyable error offers *Retry* for the same ask

### User Story 2015:

- **Summary:** An alert's decision opens without the last one's words
- **Status:** implemented in [2d73965d](https://github.com/idvorkin/context-grabber/commit/2d73965d) and [23bffb64](https://github.com/idvorkin/context-grabber/commit/23bffb64); simulator-verified on iPhone and iPad by `AskDraftUITests` (rung 2), which fails on the code before it; the alert's own tap and a phone are not verified
- **Issues:** context-grabber-rr2y
- **Spec:** [Decision cards](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, answering one of Larry's decisions
- **I want to** have the words I typed for one decision stay off the next
- **so that** Larry never records a decision I didn't make

#### Acceptance Criteria:
- **Scenario:** An alert's decision opens without the last one's words
- **Given:** a decision's card open from its alert, with words typed under *Other* and not sent
- **When:** I open another decision's alert or link
- **Then:** the new card shows none of those words, and nothing has been answered

### User Story 2016:

- **Summary:** Words typed for a decision are there when I go back
- **Status:** implemented in [2d73965d](https://github.com/idvorkin/context-grabber/commit/2d73965d), [23bffb64](https://github.com/idvorkin/context-grabber/commit/23bffb64) and [3ec272a7](https://github.com/idvorkin/context-grabber/commit/3ec272a7); simulator-verified on iPhone and iPad by `AskDraftUITests` (rung 2), including the thread card and Back on both; rules host-verified by `ChatDecisionDraftsTests`; phone not verified
- **Issues:** context-grabber-rr2y
- **Spec:** [Decision cards](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, answering one of Larry's decisions
- **I want to** find my unsent words where I typed them
- **so that** Larry never records a decision I didn't make

#### Acceptance Criteria:
- **Scenario:** Words typed for a decision are there when I go back
- **Given:** words typed under *Other* on one decision, and another decision opened in its place
- **When:** I open the first decision again while Grabber is running
- **Then:** its card still has those words, ready to send for it
- **And:** words typed on its thread's card, opened with *Open chat*, are on the card I go back to, and stay when I type on there
- **And:** they are kept when it is snoozed, or leaves the open list without being finished here, and are there if it comes back
- **And:** they are gone once I answer, close or abandon it here, or try to and it was already answered
- **And:** a whiteboard question popup keeps its own words

### User Story 2017:

- **Summary:** Words are sent only for the decision they were typed on
- **Status:** implemented in [2d73965d](https://github.com/idvorkin/context-grabber/commit/2d73965d), [23bffb64](https://github.com/idvorkin/context-grabber/commit/23bffb64) and [3ec272a7](https://github.com/idvorkin/context-grabber/commit/3ec272a7); the rule host-verified by `ChatDecisionDraftsTests`; the refusal is not reachable from the screens, so it is not simulator-verified
- **Issues:** context-grabber-rr2y
- **Spec:** [Decision cards](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, answering one of Larry's decisions
- **I want to** be refused rather than answer the wrong decision
- **so that** Larry never records a decision I didn't make

#### Acceptance Criteria:
- **Scenario:** Words are sent only for the decision they were typed on
- **Given:** words that belong to another decision than the card's
- **When:** they would be sent as this card's answer, or as its reason to close
- **Then:** nothing is sent, the words are kept, and the refusal is in the session log

### User Story 2018:

- **Summary:** A close reason stays with its decision
- **Status:** implemented in [2d73965d](https://github.com/idvorkin/context-grabber/commit/2d73965d), [23bffb64](https://github.com/idvorkin/context-grabber/commit/23bffb64) and [3ec272a7](https://github.com/idvorkin/context-grabber/commit/3ec272a7); host-verified by `ChatDecisionDraftsTests`; the close prompt was simulator-verified on iPhone and iPad by `AskDraftUITests.testACloseReasonStaysWithItsDecision` (rung 2)
- **Issues:** context-grabber-rr2y
- **Spec:** [Decision cards](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, answering one of Larry's decisions
- **I want to** have a half-typed reason to close stay with its decision
- **so that** Larry never records a decision I didn't make

#### Acceptance Criteria:
- **Scenario:** A close reason stays with its decision
- **Given:** a reason half typed in *Close this decision*, and another decision opened in its place
- **When:** I choose *Close…* on the new card, and later on the first one
- **Then:** the new card's reason is empty, and the first one's is as I left it, on each of its cards in Chat
- **And:** reopening *Close…* in a whiteboard question popup starts with a blank reason

### User Story 1763:

- **Summary:** A tap aimed at the last decision never answers the one that replaced it
- **Status:** implemented in [b50d7058](https://github.com/idvorkin/context-grabber/commit/b50d7058), [e5a62246](https://github.com/idvorkin/context-grabber/commit/e5a62246) , [60dcbc9a](https://github.com/idvorkin/context-grabber/commit/60dcbc9a) and [6a2da70a](https://github.com/idvorkin/context-grabber/commit/6a2da70a). Three `ChatDecisionTapGuardTests` passed on the host (rung 1), covering immediate, boundary and later taps plus the simulator override rules. The original `AskDraftUITests.testATapAsTheDecisionSwapsSendsNothing` ran on iPhone and iPad (rung 2) with the window stretched to 3 s. With the guard off, it sent an answer for the new decision on both tries. The exact request assertions, including the zero-window control in [abf5d495](https://github.com/idvorkin/context-grabber/commit/abf5d495), await a simulator run. No test checks the `decision_tap_too_soon` event. The dim and haptic on an ignored tap (Larry, 2026-12-03) add the swap test's check of the card's refused-tap count, which awaits a simulator run; keying the window to a new decision in a card's place is story 1764. The real alert tap and phone are pending
- **Issues:** context-grabber-rr2y, context-grabber-fg4h (ChatDecisionUITests tapped within the window and failed on main from #1630; its taps now wait it out)
- **Spec:** [Decision cards](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, about to tap one of a decision's options
- **I want to** a tap that lands just as another decision appears in its place to do nothing
- **so that** one tap never records a decision I didn't see (Larry, 2026-12-03)

#### Acceptance Criteria:
- **Scenario:** A tap lands as an alert or a link swaps the decision
- **Given:** a decision's card on screen, and another decision opening in its place
- **When:** a tap to answer, confirm Close, Snooze or Abandon reaches the new Chat card less than 0.6 seconds after it appears
- **Then:** nothing is sent for either decision, the card's buttons dim a moment (with a light haptic where the device has one), the session log says the tap came too soon, and a tap after that answers the new decision as usual
- **And:** opening *Other…*, opening a menu or prompt, folding, expanding context, and using the mic all work immediately, as do the board popup's buttons

### User Story 1764:

- **Summary:** The same decision's card coming back answers a tap at once
- **Status:** implemented in [6a2da70a](https://github.com/idvorkin/context-grabber/commit/6a2da70a). `ChatDecisionTapGuardTests`' `testTheSameDecisionAppearingAgainStartsNoWindow`, `testAnotherDecisionInThePlaceStartsAWindow` and `testANewPlaceStartsAWindowForADecisionShownElsewhere` passed on the host (rung 1). `AskDraftUITests.testAnOptionAnswersAtOnceAfterBackFromItsChat` awaits a simulator run; the phone is pending
- **Issues:** context-grabber-rr2y
- **Spec:** [Decision cards](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)

#### Use Case:
- **As** Igor, coming back to a decision I have already seen
- **I want to** its options to answer my first tap
- **so that** the guard against a swapped decision (story 1763) never drops a tap on one that didn't change (Larry, 2026-12-03)

#### Acceptance Criteria:
- **Scenario:** The same decision's card comes back
- **Given:** a decision's card that has been on screen for a while
- **When:** it shows again in the same place, after Back from its chat, a scroll on *Decisions* or an unfold, and Igor taps an option
- **Then:** the tap answers it at once: only a decision new to the card's place, or a screen opening on it, starts the wait

### User Story 1715:

- **Summary:** Each phone and iPad enrolls for alerts once, and I approve it
- **Status:** implemented in [94459cf7](https://github.com/idvorkin/context-grabber/commit/94459cf7) and [6979b408](https://github.com/idvorkin/context-grabber/commit/6979b408); enrollment, environment and the Cockpit's answer host-verified by `AskPushTests`; phone verification is pending the lead's install
- **Spec:** [Ask notifications — Decision](../superpowers/specs/2026-12-01-ask-notifications-design.md)

#### Use Case:
- **As** Igor, owning several devices
- **I want to** each install of Grabber to tell the Cockpit where to send alerts, and to approve a new one myself
- **so that** alerts reach only my devices, and a reinstall or a new push address doesn't silently stop them

#### Acceptance Criteria:
- **Scenario:** Launching Grabber
- **Given:** a phone or iPad running Grabber, the Cockpit reachable
- **When:** the app launches, or iOS gives it a new push address
- **Then:** the app tells the Cockpit its install, its push address and whether it is a development (sandbox) or store (production) build; a new install waits for my approval in the Inbox; a known, approved install keeps its approval with a new address; the Cockpit unreachable means it tries again next launch, with no error on screen; while the install waits, Decisions and an ask's card say "Waiting for you to approve this phone in the Inbox" (once approved, nothing shows); a revoked install stops enrolling until it is reinstalled

### User Story 1716:

- **Summary:** Typing in an ask's thread on the iPhone leaves the screen readable
- **Status:** implemented in [b2fe8cca](https://github.com/idvorkin/context-grabber/commit/b2fe8cca); verified on the iPhone 17 simulator by `ChatDecisionUITests.testTypingInAnAsksThreadFoldsTheCardAndHidesTheMicRow` (the chat UI suite otherwise green but for the known `ChatThreadPiecesUITests` failure, bead context-grabber-ad0w); on the phone after the next install
- **Spec:** [Chat decision cards — While he types in the thread](../superpowers/specs/2026-11-14-chat-decision-cards-design.md)
- **Issues:** [#1595](https://github.com/idvorkin/context-grabber/issues/1595)

#### Use Case:
- **As** Igor, replying in the chat of a decision Larry asked on my iPhone
- **I want to** see the thread's title once, the links clear of the conversation, and no settings row by the keyboard
- **so that** I can read what I'm answering while I type

#### Acceptance Criteria:
- **Scenario:** Tapping into the message field of an ask's thread
- **Given:** an open ask's card at the top of its thread, opened, with links under it, on an iPhone
- **When:** I tap into the message field and the keyboard comes up
- **Then:** the card shows as its one-line folded heading; the screen's title is drawn once, with nothing over it; the
  links strip has its own background, with no conversation text showing through; no *Microphone* row shows between the
  card and the keyboard while idle. A tap on the folded line puts the keyboard away even if I had already folded the
  card. When the keyboard goes away, the card returns to my saved fold with any expanded context and unsent
  *Other…* answer intact. Typing in *Other…* or using a hardware keyboard with the onscreen keyboard hidden leaves
  an open card open. If the pinned card goes away while I type, the microphone row returns.
