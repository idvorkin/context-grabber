# Feeding Larry: links and chips

A thread's links as chips: the strip under its title, chips in bubbles and on rows, what each site's chip reads, and a pull request's state.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 549:

- **Summary:** A thread's links wait as chips under its title
- **Status:** native app only: implemented in [771196ab](https://github.com/idvorkin/context-grabber/commit/771196ab); `ChatLinksTests` (host, real PR, gist and blog links) pass and the Mac build compiles; not yet seen on the simulator or the phone
- **Issues:** [#736](https://github.com/idvorkin/context-grabber/issues/736)
- **Spec:** [Chat with Larry in Grabber Native — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, back in a chat where Larry opened a PR an hour ago
- **I want to** see that thread's PRs, gists and blog links as chips at the top
- **so that** I open the one I want in one tap instead of scrolling back for it

#### Acceptance Criteria:
- **Scenario:** A thread with a PR, a gist and a blog post
- **Given:** a thread whose messages hold https://github.com/idvorkin/context-grabber/pull/734 (twice, once to its files), a gist and https://idvork.in/ai-journal.
- **When:** I open the thread
- **Then:** under its title I see *PR #734*, *gist* and *idvork.in/ai-journal*, newest first, each once, without the full stop after the link; tapping one opens it, and the links in the bubbles stay tappable

---

### User Story 550:

- **Summary:** Fold a thread's links away, and it stays folded
- **Status:** native app only: implemented in [771196ab](https://github.com/idvorkin/context-grabber/commit/771196ab); `ChatLinksTests` (host, real PR, gist and blog links) pass and the Mac build compiles; not yet seen on the simulator or the phone
- **Issues:** [#736](https://github.com/idvorkin/context-grabber/issues/736)
- **Spec:** [Chat with Larry in Grabber Native — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, in a long-running thread whose links I no longer need
- **I want to** fold its chips away
- **so that** the thread has its room back, and only that thread loses its chips

#### Acceptance Criteria:
- **Scenario:** Folding, leaving and coming back
- **Given:** an open thread with its links showing
- **When:** I tap *Links*, leave the thread, quit the app and open the thread again
- **Then:** it shows *Links (N)* alone, folded, and another thread's chips still show; tapping *Links (N)* unfolds them

---

### User Story 551:

- **Summary:** Past ten links, *All links* lists the rest
- **Status:** native app only: implemented in [771196ab](https://github.com/idvorkin/context-grabber/commit/771196ab); `ChatLinksTests` (host, real PR, gist and blog links) pass and the Mac build compiles; not yet seen on the simulator or the phone
- **Issues:** [#736](https://github.com/idvorkin/context-grabber/issues/736)
- **Spec:** [Chat with Larry in Grabber Native — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, in a thread with a day's worth of PRs
- **I want** the strip to stay short and still reach every link
- **so that** the chips don't become a wall and nothing is lost

#### Acceptance Criteria:
- **Scenario:** Thirteen links
- **Given:** a thread whose messages hold thirteen different links
- **When:** I tap *All links (13)* at the end of the strip
- **Then:** a list shows all thirteen, newest first, each with its chip's words and the link in full, and a tap opens one

---

### User Story 552:

- **Summary:** A thread without links has no strip
- **Status:** native app only: implemented in [771196ab](https://github.com/idvorkin/context-grabber/commit/771196ab); `ChatLinksTests` (host, real PR, gist and blog links) pass and the Mac build compiles; not yet seen on the simulator or the phone
- **Issues:** [#736](https://github.com/idvorkin/context-grabber/issues/736)
- **Spec:** [Chat with Larry in Grabber Native — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, chatting about the day with no links in it
- **I want** the thread to look as it always has
- **so that** the strip is there only when it has something to offer

#### Acceptance Criteria:
- **Scenario:** Words only, then a link
- **Given:** a thread whose messages mention *AGENTS.md* and *idvork.in/foo* but no link written with https://
- **When:** I open it, and Larry then replies with https://idvork.in/eulogy
- **Then:** at first there is no strip, and with Larry's reply the strip appears with *idvork.in/eulogy* alone

---

### User Story 553:

- **Summary:** On the Mac and a full-width iPad, the thread list shows each thread's newest links
- **Status:** native app only: implemented in [771196ab](https://github.com/idvorkin/context-grabber/commit/771196ab), a row's read cut short by scrolling tried again in [69f16f74](https://github.com/idvorkin/context-grabber/commit/69f16f74); `ChatLinksTests` (host, real PR, gist and blog links) pass and the Mac build compiles; not yet seen on the simulator or the phone. Whether a chip in a row takes its own tap, rather than opening the thread, is for the simulator (an iPad) or the Mac by hand
- **Issues:** [#736](https://github.com/idvorkin/context-grabber/issues/736)
- **Spec:** [Chat with Larry in Grabber Native — Links in the thread list on an iPad or a Mac](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor at the Mac with several chats going
- **I want** each row of the list to show its thread's newest links
- **so that** I can open the PR from a chat without opening the chat

#### Acceptance Criteria:
- **Scenario:** The list on the Mac
- **Given:** the Mac build, and live threads, one with four links and one with none
- **When:** I open Chat
- **Then:** the first row shows its three newest link chips under its last line, a chip opens its link and the rest of the row opens the thread; the other row looks as it does today, and on an iPhone no row shows chips

---

### User Story 554:

- **Summary:** A PR chip says whether the pull request is merged
- **Status:** native app only: implemented in [f406191c](https://github.com/idvorkin/context-grabber/commit/f406191c), from the Cockpit's PR states; `ChatPRStatesTests` (host, the answer as Larry's contract gives it) pass and the Mac build compiles; not yet seen on the simulator or the phone
- **Issues:** [#736](https://github.com/idvorkin/context-grabber/issues/736)
- **Spec:** [Chat with Larry in Grabber Native — A pull request's state](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, looking over a thread's PRs
- **I want** each PR chip to say open, draft, merged or closed
- **so that** I know which ones still need me without opening them

#### Acceptance Criteria:
- **Scenario:** One merged, one open
- **Given:** a thread with PR #734 (merged) and PR #736 (open), and a Cockpit that reports their state
- **When:** I open the thread
- **Then:** *PR #734* reads merged in purple and *PR #736* reads open in green (a draft reads draft in grey, a closed one closed in red); a PR whose state the Cockpit does not know yet reads as today

- **Scenario:** The Cockpit can't be reached
- **Given:** a thread with PR chips, offline or with the Cockpit down
- **When:** I open the thread
- **Then:** the chips show their numbers alone (or the words they last had) and no problem is shown; the session log has one `pr_states_failed` with the reason

---

### User Story 728:

- **Summary:** A PR chip flips to its new state while I'm looking, in the thread and the wide list
- **Status:** native app only: implemented in [f406191c](https://github.com/idvorkin/context-grabber/commit/f406191c), the Cockpit asked again every half minute while chips are on screen (sooner while a PR is still being looked up); `ChatPRStatesTests` (host) pass and the Mac build compiles; the flip itself is not yet seen on the simulator, the Mac or the phone
- **Issues:** [#736](https://github.com/idvorkin/context-grabber/issues/736)
- **Spec:** [Chat with Larry in Grabber Native — A pull request's state](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, with a chat open while Larry's PR goes through on the laptop
- **I want** its chip to change from open to merged by itself, and the Mac's thread list to show each row's PR states too
- **so that** I know it landed without opening GitHub, leaving the thread or pulling to refresh

#### Acceptance Criteria:
- **Scenario:** Merged while the thread is open
- **Given:** an open thread whose *PR #736* chip reads open
- **When:** the pull request is merged on GitHub and I stay on the thread
- **Then:** within about half a minute the chip reads merged in purple, with nothing tapped

- **Scenario:** The wide list
- **Given:** the Mac build, the thread list showing a row with *PR #734* and *PR #736* chips
- **When:** I look at the list
- **Then:** each PR chip carries its state's word and colour as in the thread, and changes there too while the list is on screen; an iPhone's list is unchanged

- **Scenario:** A PR named for the first time
- **Given:** Larry has just written a link to a PR the Cockpit was not tracking
- **When:** the chip appears
- **Then:** it shows its number alone, then its state within seconds

---

### User Story 743:

- **Summary:** A message's links are chips in its bubble: a PR reads *PR*, the blog *Preview*
- **Status:** native app only: implemented on branch `chat-short-link-labels` (first as short underlined words, then as chips after Igor's review); `ChatBubbleLinksTests` (host) written but not run (no Swift toolchain on the Linux box that built it, no Mac); not yet seen on the simulator or the phone
- **Spec:** [Chat with Larry in Grabber Native — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading Larry's reply that links the PR he opened and a blog preview
- **I want to** see a *PR* chip and a *Preview* chip where the long addresses were, like the chips above the thread
- **so that** the message reads as words, and the links are still one tap away

#### Acceptance Criteria:
- **Scenario:** One PR and one preview, then two PRs
- **Given:** a message "Opened https://github.com/idvorkin/context-grabber/pull/734, preview at http://c-5004.squeaker-teeth.ts.net:8445/ai-journal." and another linking PRs #734 and #736
- **When:** I open the thread
- **Then:** the first bubble reads "Opened [PR], preview at [Preview]." with the two as chips, the comma and full stop beside them, each opening its full address; the second has two *PR* chips, each with its state once known; the chips under the title are unchanged, and *Copy* on either bubble copies the full addresses

---

### User Story 744:

- **Summary:** An Inbox chip in Larry's reply, and on the strip above, opens that thread in the app
- **Status:** native app only: implemented on branch `chat-cockpit-thread-links`; `ChatCockpitLinkTests`, `ChatBubbleLinksTests` and `AppLinkTests` (host) written but not run (no Swift toolchain on the Linux box that built it, no Mac); the `larry` URL scheme is registered but not opened on a device; not yet seen on the simulator or the phone
- **Spec:** [Chat with Larry in Grabber Native — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading Larry's reply that says a decision is waiting in the Inbox
- **I want to** tap its *Inbox* chip, there or on the strip above the thread, and land on that question's thread in the app
- **so that** I answer it without Safari, the web Cockpit or the long tailnet address

#### Acceptance Criteria:
- **Scenario:** Both spellings, a known thread, then an unknown one
- **Given:** Larry's reply "It's in the Inbox: https://c-5004.squeaker-teeth.ts.net/#thread/igor2-88g.1411.2, same as larry://inbox/igor2-88g.1411.2", a thread the chat list shows
- **When:** I open the thread and tap either *Inbox* chip in the bubble, or the one *Inbox* chip on the strip
- **Then:** the bubble shows two *Inbox* chips and no address, the strip one; that thread opens in the app over this one and Back returns here; a thread the list does not show opens on the Cockpit page; *All links* lists it as larry://inbox/igor2-88g.1411.2; and larry://inbox/igor2-88g.1411.2 tapped in Notes opens the app on that thread

---

### User Story 1127:

- **Summary:** A link in the board's conversation is a chip a finger opens, and Lavish reads *Larry: Lavish*
- **Status:** native app only: implemented in [01698b61](https://github.com/idvorkin/context-grabber/commit/01698b61), with an Inbox chip opening its thread in the app and a selection in the panel kept across a redraw in [c1d2de98](https://github.com/idvorkin/context-grabber/commit/c1d2de98); `ChatBubbleLinksTests` and `WhiteboardNoteTests` (host) pass, the Mac build compiles, and on the simulator (iPad Pro 11-inch (M5), 2026-11-22) `WhiteboardLinkChipUITests` shows the *Larry: Lavish* chip in the open conversation with no tailnet address and a tap on it opens the page; not yet seen on the iPad by Igor, and the Pencil doing nothing on a chip is the iPad's check
- **Issues:** [#1138](https://github.com/idvorkin/context-grabber/issues/1138)
- **Spec:** [Whiteboard conversation — Links are chips](../superpowers/specs/2026-11-12-whiteboard-conversation-design.md), [Chat with Larry in Grabber Native — Lavish is Larry's](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, at the whiteboard on the iPad with the conversation open
- **I want to** tap the link Larry wrote in his reply, shown as a short chip
- **so that** I open the page he made without leaving for Chat or copying a long tailnet address

#### Acceptance Criteria:
- **Scenario:** Larry's reply with a Lavish page and a PR, on the board
- **Given:** an open board conversation whose newest reply is "All three trees are there, plus AI multiplier: https://c-5004.squeaker-teeth.ts.net:8444/session/7d7f837c3898ed37 and https://github.com/idvorkin/context-grabber/pull/734."
- **When:** I read it and tap a chip with a finger
- **Then:** the reply reads "… plus AI multiplier: [Larry: Lavish] and [PR]." with no address showing, and the closed line above reads "Larry: … plus AI multiplier: Larry: Lavish and PR."; the tapped chip opens its page; a Pencil touch on a chip does nothing; copying the reply copies both full addresses; and in Chat the same message shows the same two chips, the Lavish one reading *Larry: Lavish* (not *Preview*) on the strip too, while a blog preview on port 8445 still reads *Preview*

---

### User Story 1133:

- **Summary:** An install link from the Cockpit is an *Install* chip that offers the build
- **Status:** native app only: implemented on branch `native/install-chip-xwns`; `ChatLinksTests` (host: the Cockpit's link, an encoded manifest, another host, an `http` manifest, no or another `action`, and that no install link is tappable in a message's words) pass and the Mac build compiles; not yet seen on the simulator (no simulator run while the whiteboard work holds the iPhone simulators) or the phone, where iOS's install prompt is the check
- **Issues:** bead context-grabber-xwns
- **Spec:** [Chat with Larry in Grabber Native — An install link is an Install chip](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading Larry's message that a new build is ready to install over the air
- **I want to** tap an *Install* chip where the long `itms-services` link was
- **so that** iOS offers the build without my copying the link into Safari

#### Acceptance Criteria:
- **Scenario:** The Cockpit's install link, then ones from elsewhere
- **Given:** Larry's message "Build 412 is up: itms-services://?action=download-manifest&url=https://c-5004.squeaker-teeth.ts.net/builds/412/manifest.plist" and another holding the same link with an `http://` manifest, one with a manifest on another host, and one with no `action`
- **When:** I open the thread and tap the chip
- **Then:** the first bubble reads "Build 412 is up: [Install]", the strip has one *Install* chip, *All links* spells it with *Larry* and no tailnet address, and the tap hands the link to iOS, which asks to install the build; the other three links read as plain words with nothing to tap and no chip on the strip

---

### User Story 748:

- **Summary:** A pasted blog-review batch reads as one card of chips
- **Status:** native app: implemented in [e305103e](https://github.com/idvorkin/context-grabber/commit/e305103e), PR [#886](https://github.com/idvorkin/context-grabber/pull/886) (bead context-grabber-d23), numbered 765 there and renumbered 748 in [64c6708b](https://github.com/idvorkin/context-grabber/commit/64c6708b) (765 is the whiteboard's); verified on the Mac 2026-11-14: `just native-test` (`ChatReviewBatchTests` 7 cases among 1,484 host tests) and the Mac build (`just native-build-mac`); one simulator ladder passed with it in (the seven chat UI classes and the chat smoke), none of which shows a batch, so the card itself is not yet seen on the simulator or the phone; `GRABBER_CHAT_REVIEW` opens a note on the simulator, not yet run
- **Spec:** [Chat with Larry in Grabber Native — A blog-review batch in a message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, pasting the notes the blog's annotate tool exported for a post into a chat
- **I want to** see them as the page's title and one chip per note that I can open
- **so that** I can read what I flagged at a glance instead of a wall of JSON

#### Acceptance Criteria:
- **Scenario:** A batch of two notes
- **Given:** a message that is exactly the annotate tool's export for "An example post", with a *fix* note "Say it once." and a *question* note "Does this belong here?"
- **When:** I open the thread on the iPhone
- **Then:** the bubble shows a chip "An example post" that opens the post, beside "2 notes"; then the chips "fix · Say it once." and "question · Does this belong here?"; tapping the first shows the quoted passage with the words around it dimmed and the whole comment, and tapping it again folds it; *Copy* copies the message as pasted; a note with the quote "passion or addiction:" and an empty comment reads "note · “passion or addiction:”"; and the same JSON after the words "Here are my notes:", inside a code fence, broken, or other JSON reads exactly as written, with no card

---

### User Story 1135:

- **Summary:** A link's chip reads the site's short name the Cockpit gives, so a new name needs no app release
- **Status:** native app: implemented in 5b7af00c; verified by ContextCore's host tests and the chat UI test classes on the iPad simulator
- **Issues:** Larry, 2026-11-24, Cockpit thread igor2-88g.1620 (msg 1edde2605703): Igor said yes to server-sent link labels; background in thread igor2-88g.1571
- **Spec:** [Chat with Larry — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md), *Site names come from the Cockpit*

#### Use Case:
- **As** Igor, reading a Larry thread full of links to his explainer pages
- **I want to** see *ai-tools/p04.html* instead of *idvorkin-ai-tools.github.io/p04.html*, and have the next short name appear without an app update
- **so that** chips stay short and Larry can rename a site from the Cockpit alone

#### Acceptance Criteria:
- **Scenario:** The Cockpit names a site
- **Given:** the Cockpit's site names include *idvorkin-ai-tools.github.io* as *ai-tools* and *example.org* as *ex*
- **When:** I open a thread linking https://idvorkin-ai-tools.github.io/p04.html, https://example.org/a/b and https://example.org/
- **Then:** the chips read *ai-tools/p04.html*, *ex/b* and *ex*, on the strip, on the list's rows and in the bubbles, each opening its full address

---

### User Story 1609:

- **Summary:** Before the Cockpit has answered, a link's chip reads the site names the app ships with
- **Status:** native app: implemented in 5b7af00c; verified by ContextCore's host tests
- **Issues:** Larry, 2026-11-24, Cockpit thread igor2-88g.1620 (msg 1edde2605703)
- **Spec:** [Chat with Larry — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md), *Site names come from the Cockpit*

#### Use Case:
- **As** Igor, opening chat on a fresh install with the Cockpit out of reach
- **I want to** still see the short names I am used to
- **so that** a chip never reads the long host just because the list hasn't arrived

#### Acceptance Criteria:
- **Scenario:** No list from the Cockpit yet
- **Given:** a first launch with the Cockpit unreachable
- **When:** I open a thread linking https://idvorkin-ai-tools.github.io/p04.html
- **Then:** the chip reads *ai-tools/p04.html*, from the names the app ships with

---

### User Story 1610:

- **Summary:** A site name from the Cockpit never renames a PR, gist, Inbox, Install or Larry chip
- **Status:** native app: implemented in 5b7af00c; verified by ContextCore's host tests
- **Issues:** Larry, 2026-11-24, Cockpit thread igor2-88g.1620 (msg 1edde2605703)
- **Spec:** [Chat with Larry — Links in a thread](../superpowers/specs/2026-10-25-native-chat-design.md), *Site names come from the Cockpit*

#### Use Case:
- **As** Igor, reading a thread of PRs, gists and Cockpit links
- **I want to** have those chips keep their own words whatever the Cockpit's list says
- **so that** *PR #n* and *Inbox* always mean what they did

#### Acceptance Criteria:
- **Scenario:** A name never changes a special chip
- **Given:** a list that also names *github.com*, *gist.github.com* and the Cockpit's own host
- **When:** a thread links a PR, a gist, a Cockpit thread and a Lavish page
- **Then:** they still read *PR #n*, *gist*, *Inbox* and *Larry: Lavish*

---

### User Story 1705:

- **Summary:** A page chat wears a chip in the thread list, as the Cockpit describes it
- **Status:** implemented in [47e02b37](https://github.com/idvorkin/context-grabber/commit/47e02b37), the chip moved under the title in [97b8dd92](https://github.com/idvorkin/context-grabber/commit/97b8dd92); host-verified by `ChatThreadChipTests` and built on the Mac (rung 1.5); the Cockpit's half is Larry's (fields posted on igor2-88g.1620, cc-lane-1564-fields); phone verification is pending the lead's install
- **Issues:** [#1564](https://github.com/idvorkin/context-grabber/issues/1564)
- **Spec:** [Native chat — A thread's chip and link](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, who starts chats with Larry from blog pages
- **I want to** see at a glance which threads are page chats
- **so that** I can find the conversation about a page without opening each thread

#### Acceptance Criteria:
- **Scenario:** A thread started from a page
- **Given:** the Cockpit sends a thread with a chip *Page* and a page symbol
- **When:** I open the chat list
- **Then:** the row shows *Page* with the symbol under the title; the chip's label is never cut short (story 1710); a thread without a valid chip, or any thread from a Cockpit that doesn't send one, looks as before; a symbol the phone doesn't know shows the label alone, and a colour it doesn't know is grey

---

### User Story 1706:

- **Summary:** Holding a thread with a link offers to open or copy it
- **Status:** implemented in [47e02b37](https://github.com/idvorkin/context-grabber/commit/47e02b37); the link's rules were host-verified by `ChatThreadChipTests` and built on the Mac (rung 1.5); phone verification is pending the lead's install
- **Issues:** [#1564](https://github.com/idvorkin/context-grabber/issues/1564)
- **Spec:** [Native chat — A thread's chip and link](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, looking at a page chat in the list
- **I want to** reach the page itself from the row
- **so that** I can reread what we are talking about without hunting for the link

#### Acceptance Criteria:
- **Scenario:** Press and hold a page chat
- **Given:** the Cockpit sends a thread with a link to a page
- **When:** I press and hold its row
- **Then:** the menu offers *Open <the page's name>*, which opens it in the browser, and *Copy link*; a public web link without a name uses its host and full path, including an explicit root slash; a thread without a valid web link, or with an unnamed link on the private Cockpit host, offers neither action

---

### User Story 1707:

- **Summary:** A thread can wear several chips, in the Cockpit's order
- **Status:** implemented in [5ce92004](https://github.com/idvorkin/context-grabber/commit/5ce92004) and [9e0f5f56](https://github.com/idvorkin/context-grabber/commit/9e0f5f56), the chips moved under the title in [97b8dd92](https://github.com/idvorkin/context-grabber/commit/97b8dd92); host-verified by `ChatThreadPiecesTests` and built on the Mac (rung 1.5); on the simulator by `ChatThreadPiecesUITests` against the fake Cockpit (rung 2); checked against the live Cockpit (cockpit main 35c4c1f): the app's decoder read all 496 rows of GET /chat, and each answer of POST /chat/<key>/action was exercised on a test thread; phone verification is pending the lead's install
- **Issues:** [#1564](https://github.com/idvorkin/context-grabber/issues/1564); context-grabber-ad0w and context-grabber-8m55 (its UI test looked for the row before scrolling, and failed whenever earlier classes' threads had pushed it below the fold); context-grabber-46no (its UI test wanted the archived last row 100 points above the iPad's bottom; it now wants it clear of the floating buttons)
- **Spec:** [Native chat — A thread's chip and link](../superpowers/specs/2026-10-25-native-chat-design.md); [server-driven pieces plan, slice 1](../superpowers/plans/2026-11-30-server-driven-pieces-plan.md)

#### Use Case:
- **As** Igor, scanning the chat list
- **I want to** see every tag the Cockpit gives a thread (a page chat, the machine that posted)
- **so that** I can tell threads apart at a glance, and Larry can add a new tag without an app release

#### Acceptance Criteria:
- **Scenario:** A thread with two chips
- **Given:** the Cockpit sends a thread with the chips *Page* and *ig-mbp-home*
- **When:** I open the chat list
- **Then:** the row shows both, in that order, under the title (story 1710); at most three are drawn; a malformed chip is left out and the rest shown; a Cockpit that sends only the single chip of before still shows it; when both come, the list wins

---

### User Story 1798:

- **Summary:** An open chat shows the chips its row shows
- **Status:** native app only: implemented in [beeba2d7f](https://github.com/idvorkin/context-grabber/commit/beeba2d7f); verified by `ChatThreadHeaderChipsTests` (host, real thread answers from the live Cockpit: 2035 carries *MacBook Pro*, 2044 none; a later read without chips clears them; a 304 or failure keeps them; order kept, a malformed chip left out) and `ChatThreadHeaderChipsUITests` (simulator, fake Cockpit: the chips under the title in order, none on a chat without)
- **Issues:** context-grabber-p5s4
- **Spec:** [Native chat — A thread's chips in its header](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor reading a chat
- **I want** the chips I saw on its row, such as the machine behind it or *Page*, at the top of the open chat
- **so that** I still know what kind of chat it is once I'm inside it

#### Acceptance Criteria:
- **Scenario:** Opening a chat with chips
- **Given:** a chat whose row shows *MacBook Pro*, and a chat with no chips
- **When:** I open each
- **Then:** the first shows *MacBook Pro* under its title, with the row's symbol and colour, never cut short; the second
  shows no chip line; when the Cockpit later changes the chat's chips, the next read of the chat shows the new ones
