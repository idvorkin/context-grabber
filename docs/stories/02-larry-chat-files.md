# Feeding Larry: files and pictures in chat

Pictures and documents in a chat: pasting and attaching them, sending them up, what a refusal leaves, and opening what Larry delivers.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 264:

- **Summary:** Paste a picture into a new chat
- **Status:** native app only: implemented in [c5a4025](https://github.com/idvorkin/context-grabber/commit/c5a4025), the picture kept as copied (its format and orientation) in the #405 review fix; verified by `InboxDraftTests` and the full `just test` (host). #422: the note and its pasted picture share one box in [bfcd805](https://github.com/idvorkin/context-grabber/commit/bfcd805). #536: the new thread's bar pastes it, as every thread's does, in [ca6fe3d](https://github.com/idvorkin/context-grabber/commit/ca6fe3d); verified by `ChatNewThreadUITests` (simulator: Paste image is on the new thread's bar); pasting on the phone not yet.
- **Issues:** [#405](https://github.com/idvorkin/context-grabber/issues/405), [#422](https://github.com/idvorkin/context-grabber/issues/422), [#536](https://github.com/idvorkin/context-grabber/issues/536)
- **Spec:** [Chat with Larry in Grabber Native — A new chat](../superpowers/specs/2026-10-25-native-chat-design.md); [Adding from inside the app](../superpowers/specs/2026-10-17-native-share-inbox-design.md#adding-from-inside-the-app)

#### Use Case:
- **As** Larry's client capturing something worth discussing
- **I want to** paste a clipboard image and see a small preview
- **so that** I can send Larry a picture directly from the app

#### Acceptance Criteria:
- **Scenario:** Starting a chat with a clipboard image
- **Given:** the clipboard holds an image and a new chat is open
- **When:** I tap Paste image, optionally enter text, and tap Send
- **Then:** the picture's preview and Remove image appear above the bar before sending, and the picture is sent as copied and the right way up, with the text as its note, as the new thread's first message
---

### User Story 268:

- **Summary:** Remove a pasted picture before adding
- **Status:** native app only: implemented in [c5a4025](https://github.com/idvorkin/context-grabber/commit/c5a4025); on the phone not yet
- **Issues:** [#405](https://github.com/idvorkin/context-grabber/issues/405)
- **Spec:** [Adding from inside the app](../superpowers/specs/2026-10-17-native-share-inbox-design.md#adding-from-inside-the-app)

#### Use Case:
- **As** Larry's client capturing something worth discussing
- **I want to** take back a picture I pasted by mistake
- **so that** only what I meant reaches Larry

#### Acceptance Criteria:
- **Scenario:** Removing the pasted image
- **Given:** a new chat's bar (#536) shows a pasted image's preview
- **When:** I tap Remove image
- **Then:** the preview goes and the text I wrote stays

---

### User Story 306:

- **Summary:** A picture opened full size in a thread always has a way back
- **Status:** native app only: implemented in [8625876](https://github.com/idvorkin/context-grabber/commit/8625876); verified by the simulator build, `ChatImageCloseTests` (host: only a swipe down past 80 points closes) and `ChatImageUITests` (simulator: Done and a swipe down close it); tapping Done and swiping down over a white picture on the iPad not yet; since story 770 one launch does both (`testDoneShowsOverAWhitePictureAndASwipeOrDoneCloses`: a swipe down closes it, a tap on the picture opens it again, Done closes it); the iPad (`context-grabber-ootp`): [ffd468b4](https://github.com/idvorkin/context-grabber/commit/ffd468b4), the test zooms the tall picture until the white lies under *Done* where fitted leaves it on the margin, verified on the simulator on the iPad Pro 11-inch (M5), where the zoom ran and the white showed under the dark badge, and on the iPhone 17, plus `just native-test` and the Mac build; a real iPad not yet
- **Issues:** [#592](https://github.com/idvorkin/context-grabber/issues/592); bead `context-grabber-ootp` (the simulator check failed on the iPad, where the fitted picture left *Done* over the black margin, not over the picture)
- **Spec:** [Chat with Larry in Grabber Native — A thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client reading a picture he sent back, such as my whiteboard with his marks on it
- **I want to** see it full size and get back to the thread
- **so that** a white picture never leaves me stuck on a screen with no visible way out

#### Acceptance Criteria:
- **Scenario:** Back from a white picture
- **Given:** a thread holds a picture that is mostly white, like a whiteboard
- **When:** I tap it, then tap *Done* or swipe down
- **Then:** the picture fills the screen as far as its shape allows (a tall picture on the iPad leaves dark margins at its sides), *Done* is on a dark badge I can see over the picture wherever the picture lies under it, fitted or zoomed, and either one brings me back to the thread

---

### User Story 821:

- **Summary:** Zoom into a picture in a thread
- **Status:** native app only: implemented in [01dc660](https://github.com/idvorkin/context-grabber/commit/01dc660) and [6d1003e](https://github.com/idvorkin/context-grabber/commit/6d1003e); verified by the host tests (`ChatImageZoomTests`: the scale clamp and settle, the double-tap toggle, a drag's travel since its last change, the pan step and its clamp, the fitted size, and the swipe closing only a fitted picture that was not pinched) and the Mac build; `ChatImageUITests.testShareShowsAndADoubleTapZoomsSoASwipePans` (simulator: a double tap zooms so a swipe pans, a second one lets the swipe close) compiles but has not run; the simulator and the phone (the pinch's feel, a pinch that drifts down not closing, a pan after a pinch not jumping, and a drag at fitted joined by a second finger's pinch leaving the next plain swipe down still closing) not yet
- **Issues:** [#907](https://github.com/idvorkin/context-grabber/issues/907)
- **Spec:** [Chat with Larry in Grabber Native — A thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client reading a picture in a thread, such as a whiteboard he marked up or a screenshot
- **I want to** zoom into it and move around it
- **so that** I can read the small writing he marked rather than squint at it

#### Acceptance Criteria:
- **Scenario:** Zoom in and move around
- **Given:** a picture is open full size, at its fitted size
- **When:** I pinch it open or double tap it, then drag it with one finger
- **Then:** it zooms around my fingers, up to five times for a pinch and to two and a half times for a double tap, and pans without its edge coming inside the screen's; while it is zoomed a swipe down pans rather than closes, a pinch never closes it, a second double tap or a pinch let go smaller than fitted brings it back to fitted, where a swipe down closes it again, and the next time I open it, it is fitted

---

### User Story 822:

- **Summary:** Share or save a picture from a thread
- **Status:** native app only: implemented in [01dc660](https://github.com/idvorkin/context-grabber/commit/01dc660) and [6d1003e](https://github.com/idvorkin/context-grabber/commit/6d1003e); verified by the Mac build; `ChatImageUITests.testShareShowsAndADoubleTapZoomsSoASwipePans` (simulator: Share shows, and is live once the picture has loaded) compiles but has not run; the simulator and the phone (the share sheet holding the picture, Save Image asking for Photos access once, a picture that can't be fetched showing its problem with Share dimmed) not yet
- **Issues:** [#907](https://github.com/idvorkin/context-grabber/issues/907)
- **Spec:** [Chat with Larry in Grabber Native — A thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client reading a picture in a thread, such as a whiteboard he marked up
- **I want to** share or save the picture itself
- **so that** I keep it, or hand it to someone, rather than lose it in the thread

#### Acceptance Criteria:
- **Scenario:** Share the picture
- **Given:** a picture is open full size
- **When:** I tap *Share*, at the top leading corner on the same dark badge as *Done*
- **Then:** the share sheet offers the picture itself, so *Save Image* puts it in Photos and AirDrop sends the picture, not a link only my tailnet can open; a picture that could not be fetched shows a copyable problem in its place, with *Share* dimmed

---

### User Story 1125:

- **Summary:** A file delivered to a chat shows as a row that opens it
- **Status:** native app only: implemented in [28ae5154](https://github.com/idvorkin/context-grabber/commit/28ae5154) (#633); the row's kind and name verified on the host by `ChatTests`; `ChatFileUITests` (rung 2, iPhone 17 against the fake Cockpit, 2026-11-21) sees the row read *Lease.pdf, PDF* and the tap open the system preview; against the real Cockpit on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — A delivered file in the thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who sent him a PDF
- **I want to** see it in the thread and open it again from there
- **so that** the conversation shows what Larry was given, and I can read it beside his answer

#### Acceptance Criteria:
- **Scenario:** Opening a delivered PDF
- **Given:** a thread holding a message that carries a PDF the Cockpit took, its words starting with *Lease.pdf*
- **When:** I tap the row reading *Lease.pdf* and *PDF* above the message's words
- **Then:** the PDF opens in the system's preview, where I can read, share or save it

---

### User Story 1126:

- **Summary:** A delivered file that can't be fetched says why
- **Status:** native app only: implemented in [28ae5154](https://github.com/idvorkin/context-grabber/commit/28ae5154) (#633); the problem's words verified on the host by `ChatTests`; on screen, on the simulator or the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — A delivered file in the thread](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client opening a file while the Cockpit is away or no longer has it
- **I want to** be told what went wrong, and try again
- **so that** a tap that opens nothing never leaves me guessing

#### Acceptance Criteria:
- **Scenario:** The file can't be fetched
- **Given:** a thread's file row, and the Cockpit away or without that file
- **When:** I tap the row
- **Then:** a copyable problem under the row gives the reason and the file's address, and tapping the row again tries once more

---

### User Story 480:

- **Summary:** A paperclip attaches a PDF or any document to a message
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); reading and classifying a pick verified on the host by `ChatFileTests`; the paperclip seen on the simulator; the document picker and the file on the bar only on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a PDF on my phone
- **I want to** pick it from the chat bar and send it with or without words
- **so that** Larry can read it without my leaving the conversation

#### Acceptance Criteria:
- **Scenario:** Picking a file
- **Given:** I am in a thread or a new chat
- **When:** I tap the paperclip and choose a PDF
- **Then:** it sits above the field by name and size with *Remove file*, and Send is on with no words typed

---

### User Story 481:

- **Summary:** A picked file comes off the bar before it is sent
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); needs the document picker, on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who picked the wrong file
- **I want to** take it off the bar
- **so that** the wrong file never reaches Larry

#### Acceptance Criteria:
- **Scenario:** Removing it
- **Given:** a file is on the bar
- **When:** I tap *Remove file*
- **Then:** the bar holds only what I typed, and nothing is sent

---

### User Story 482:

- **Summary:** A message carries one attachment, the newer
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); needs the document picker, on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client changing my mind about what to attach
- **I want to** have the newer attachment replace the older
- **so that** I always know what the message carries

#### Acceptance Criteria:
- **Scenario:** One attachment to a message
- **Given:** a pasted image or a picked file is on the bar
- **When:** I add the other
- **Then:** the newer one replaces it

---

### User Story 483:

- **Summary:** A picture from the file picker goes as a picture
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); telling a picture from a document verified on the host by `ChatFileTests`; the preview needs the document picker, on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a photo in Files
- **I want to** have it treated as the picture it is
- **so that** Larry sees it as he sees any picture

#### Acceptance Criteria:
- **Scenario:** A picture from the picker
- **Given:** I am on the bar
- **When:** I pick a photo from Files
- **Then:** it previews and goes as a pasted picture would

---

### User Story 484:

- **Summary:** A file sent with no network waits on the phone
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); staying in the waiting state verified on the host by `ChatFileTests`; waiting out no network on the phone not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client on a patchy connection
- **I want to** send a file as I would any message
- **so that** it is never lost and never lands twice

#### Acceptance Criteria:
- **Scenario:** Sending with no network
- **Given:** I have no connection
- **When:** I send a file
- **Then:** the message shows *Not sent yet* with the file's name, and goes when the network returns

---

### User Story 485:

- **Summary:** A new chat from a file alone is titled with its name
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); verified on the host by `ChatFileTests`
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client starting a chat with only a file
- **I want to** see the chat named after it
- **so that** I can find it in the list

#### Acceptance Criteria:
- **Scenario:** A new chat from a file
- **Given:** a new chat with only a file on the bar
- **When:** I tap Send
- **Then:** the chat is titled with the file's name

---

### User Story 486:

- **Summary:** A file's name reaches Larry in the message's words
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); verified on the host by `ChatFileTests`, against a stand-in for a Cockpit that takes files; the real Cockpit takes pictures only today, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sending a named document
- **I want to** have Larry told what it is called
- **so that** he knows which document we are talking about

#### Acceptance Criteria:
- **Scenario:** Its name reaches Larry
- **Given:** the Cockpit takes the file
- **When:** the message lands
- **Then:** its words start with the file's name, then what I typed

---

### User Story 487:

- **Summary:** A file the Cockpit won't take says why and stays on the phone
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); the refusal and the kept file verified on the host by `ChatFileTests`; the problem seen on the simulator against the fake Cockpit, and the refusal checked by the smoke until context-grabber-gp7; since then the refusal with no message after it is `InboxOutboxTests` (host) and the smoke no longer relaunches for it; #633, the refusal now for a kind of file the Cockpit doesn't take (since Cockpit story 167 it takes PDFs, plain text and Office files) in [28ae5154](https://github.com/idvorkin/context-grabber/commit/28ae5154)
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a kind of file the Cockpit doesn't take
- **I want to** be told the file did not go, and keep it
- **so that** I never believe Larry has a file he doesn't

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses a file
- **Given:** a kind of file the Cockpit doesn't take
- **When:** I send it
- **Then:** a copyable problem names the file and gives the Cockpit's reason, the file stays on the phone, and no message goes without it

---

### User Story 488:

- **Summary:** A refused file goes with one tap once the Cockpit takes files
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); a resend under the same id, landing once in its thread, verified on the host by `ChatFileTests`, against a stand-in for a Cockpit that takes files; the real Cockpit taking a file not yet; since context-grabber-gp7, *Send again* through the outbox, refused then taken, is `InboxOutboxTests` (host)
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with a file the Cockpit refused
- **I want to** send it again without picking it again
- **so that** the day the Cockpit takes files, nothing needs redoing

#### Acceptance Criteria:
- **Scenario:** Sending it again
- **Given:** a refused file
- **When:** I tap *Send again* once the Cockpit takes files
- **Then:** the same message goes, once, and lands in its thread

---

### User Story 489:

- **Summary:** Sending a file again too soon changes nothing
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); the store and the second refusal verified on the host by `ChatFileTests`; `GRABBER_CHAT_SEND_AGAIN` and its smoke check written, not yet run on the simulator; the tap itself on the phone, not yet; since context-grabber-gp7 the kept file uploading again, refused again with no message, is `InboxOutboxTests` (host) and the smoke check is gone; #633, the criteria now for a kind of file the Cockpit still doesn't take in [28ae5154](https://github.com/idvorkin/context-grabber/commit/28ae5154)
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client trying again while the Cockpit still doesn't take the file
- **I want to** hear the same answer and keep the file
- **so that** trying costs me nothing

#### Acceptance Criteria:
- **Scenario:** Sending again too soon
- **Given:** a refused file, and the Cockpit still doesn't take its kind
- **When:** I tap *Send again*
- **Then:** it is refused again with the same problem, and still kept

---

### User Story 490:

- **Summary:** Deleting a refused file takes it off the phone
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); the store verified on the host by `ChatFileTests`; the swipe and the menu on a refused file on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who no longer needs a refused file
- **I want to** let it go
- **so that** it doesn't sit on my phone for good

#### Acceptance Criteria:
- **Scenario:** Letting it go
- **Given:** a refused file
- **When:** I delete it
- **Then:** it is gone from the phone

---

### User Story 491:

- **Summary:** A new chat says where its refused file stays and what the next message does
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); the line's words verified on the host by `ChatFileTests`; on screen, on the simulator or the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client whose new chat began with a refused file
- **I want to** know what happens if I keep typing
- **so that** I don't think the file went with my next message, or lost it

#### Acceptance Criteria:
- **Scenario:** Writing on after a refused file
- **Given:** a new chat whose first message is a refused file
- **When:** I look at the bar
- **Then:** a line says the file stays under *Not sent yet* and that a new message starts a separate chat without it

---

### User Story 492:

- **Summary:** A file the phone can no longer read says so and offers no Send again
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); verified on the host by `ChatFileTests`; on screen on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client whose kept file went missing from the phone
- **I want to** be told plainly
- **so that** I don't blame the Cockpit, or tap a button that can only fail

#### Acceptance Criteria:
- **Scenario:** The file is gone
- **Given:** a waiting file whose bytes are no longer on the phone
- **When:** it comes up to send
- **Then:** a copyable problem says the phone could not read it and to pick it again, with no *Send again*

---

### User Story 493:

- **Summary:** A file over 100 MB says so when it is picked
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); the limit raised from 10 MB to 100 MB to match the Cockpit (2026-11-24) in [f94efbcc](https://github.com/idvorkin/context-grabber/commit/f94efbcc); verified on the host by `ChatFileTests`; the problem on screen needs the document picker, on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633), [#1426](https://github.com/idvorkin/context-grabber/issues/1426)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client picking a large file
- **I want to** hear about it at once
- **so that** I don't wait on a send that can never work

#### Acceptance Criteria:
- **Scenario:** Too big
- **Given:** a file over 100 MB
- **When:** I pick it
- **Then:** a copyable problem gives its name and size and the limit, and the draft stays as it was

---

### User Story 494:

- **Summary:** An empty or unreadable file says so when it is picked
- **Status:** native app only: implemented in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294); verified on the host by `ChatFileTests`; the problem on screen needs the document picker, on the phone, not yet
- **Issues:** [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Chat with Larry in Grabber Native — Attaching a file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client picking a broken file
- **I want to** hear about it at once
- **so that** I don't wait on a send that can never work

#### Acceptance Criteria:
- **Scenario:** Empty or unreadable
- **Given:** a file with nothing in it or that the phone can't read
- **When:** I pick it
- **Then:** a copyable problem says which, and the draft stays as it was

---

### User Story 548:

- **Summary:** Paste a copied photo into a Mac chat with Command+V
- **Status:** native app only: implemented in [3fdb7c3](https://github.com/idvorkin/context-grabber/commit/3fdb7c3); the Mac build compiles and `just test` passes (host). Not yet verified on a Mac by pressing the key (the unsigned test runner refuses Mac UI tests; Igor checks by hand). A phone and an iPad are unchanged
- **Issues:** [#730](https://github.com/idvorkin/context-grabber/issues/730)
- **Spec:** [Chat with Larry in Grabber Native — Pasting a picture on a Mac](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, writing to Larry on the Mac
- **I want to** paste a photo I copied in another app straight into the chat bar
- **so that** I can show Larry a picture without saving it to a file and picking it

#### Acceptance Criteria:
- **Scenario:** A photo copied elsewhere
- **Given:** the Mac build, a thread open, and a photo copied in Photos, Preview or a browser
- **When:** I come back to the window, click in the bar and press Command+V (or choose Edit > Paste)
- **Then:** the photo sits above the field with its preview and *Remove image*, the words I typed stay, and *Paste image* is live; words on the clipboard still paste as words

---

### User Story 1772:

- **Summary:** Sending a big file to Larry doesn't need the phone's memory for the whole file
- **Status:** native app only: implemented in [347260fd](https://github.com/idvorkin/context-grabber/commit/347260fd); host coverage in `InboxUploadLiveTests` (real server and URLSession: bytes, filename, message attachment and memory bound) and `ChatFileTests` (the file body comes from disk); a big share on the phone still for Igor
- **Issues:** context-grabber-vdhu
- **Spec:** [Share into Grabber Native, and Larry's inbox — Phase 2: to Larry](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who shares videos and long recordings up to the Cockpit's 100 MB
- **I want** the app to send a big file without loading all of it at once
- **so that** sending it doesn't push out what else the phone is doing, or get the app stopped for using too much memory

#### Acceptance Criteria:
- **Scenario:** A 100 MB file goes to Larry
- **Given:** a 100 MB file waiting in the Inbox
- **When:** the app sends it
- **Then:** the Cockpit gets the whole file under its name, the message carries it, and the app's memory rises by
  only a small part of the file's size

---

### User Story 1773:

- **Summary:** An upload the Cockpit's address points elsewhere is never sent there
- **Status:** native app only: implemented in [347260fd](https://github.com/idvorkin/context-grabber/commit/347260fd) and extended to whiteboard handoffs in [4bd4c8a5](https://github.com/idvorkin/context-grabber/commit/4bd4c8a5); upload tracing kept in [0466a92f](https://github.com/idvorkin/context-grabber/commit/0466a92f); host coverage in `InboxUploadLiveTests` (the file and whiteboard picture uploads stop at the 307) and `ChatFileTests`, `ChatTests` (a redirected Inbox file or picture waits with nothing lost and no message posted); the whiteboard hand-off driven against a redirect in [dced1424f](https://github.com/idvorkin/context-grabber/commit/dced1424f) by `BoardHandOffSendTests` (host: a 307 sends no message and waits) and `InboxUploadLiveTests` (a real redirecting server through the app's upload: nothing lands, no message)
- **Issues:** context-grabber-vdhu
- **Spec:** [Share into Grabber Native, and Larry's inbox — Phase 2: to Larry](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client sending private files
- **I want** a file to go only to the Cockpit I set
- **so that** a misconfigured or hijacked address can't carry it somewhere else

#### Acceptance Criteria:
- **Scenario:** The upload is redirected
- **Given:** an Inbox file or picture waiting to send, or a whiteboard picture being handed to Larry
- **When:** the Cockpit's address answers its upload by pointing to another address
- **Then:** nothing is sent to that address and no message is posted. An Inbox item stays **Not sent yet** with
  nothing lost, and the log names the answer.

---

### User Story 1774:

- **Summary:** A file that disappears while it uploads is refused as unreadable, and no message goes
- **Status:** native app only: implemented in [347260fd](https://github.com/idvorkin/context-grabber/commit/347260fd) and corrected in [4bd4c8a5](https://github.com/idvorkin/context-grabber/commit/4bd4c8a5) (a vanished file is refused) and [175b0032](https://github.com/idvorkin/context-grabber/commit/175b0032) (an item deleted mid-send gets no outcome); host coverage in `InboxUploadLiveTests` (a missing file makes no request) and `ChatFileTests` (an upload reply arrives after its file disappears or its item is deleted)
- **Issues:** context-grabber-vdhu
- **Spec:** [Share into Grabber Native, and Larry's inbox — Phase 2: to Larry](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client whose file went from the phone while it was going up
- **I want** the app to treat it as gone, whatever the Cockpit answers, rather than post a message about it
- **so that** Larry never gets a message naming a file I no longer have, and the items behind it still go

#### Acceptance Criteria:
- **Scenario:** The file disappears during its upload
- **Given:** an Inbox file whose upload has started (a file already missing before it starts is story 492)
- **When:** its file disappears before the Cockpit's answer arrives, and the answer is a ref, a refusal or nothing
- **Then:** it is refused as *could not be read from this phone*, no message goes, and the items behind it still go;
  if the item itself was deleted meanwhile, nothing is recorded for it

---

### User Story 2034:

- **Summary:** A file or picture whose upload answer was lost goes up once
- **Status:** native app only: implemented in [d1a95886](https://github.com/idvorkin/context-grabber/commit/d1a95886); verified by `InboxUploadKeyTests` (host: each upload carries its item's key and a message none, a retry after a lost answer keeps the key and a replay is sent and logged without the key, Send again starts a fresh key that survives a reread, an older item reads as its first try); the Cockpit's replay is its side of the contract (cockpit idempotency.py)
- **Issues:** context-grabber-vdhu
- **Spec:** [Share into Grabber Native, and Larry's inbox — Phase 2: to Larry](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client sending files over a patchy connection
- **I want** an upload that went through, but whose answer I never got, not to be stored again when the app retries
- **so that** Larry's Cockpit keeps one copy of each thing I send

#### Acceptance Criteria:
- **Scenario:** The upload's answer is lost
- **Given:** a waiting file or picture whose upload reached the Cockpit but whose answer never came back
- **When:** the app sends it again within a day
- **Then:** the Cockpit recognises the same upload and answers as it did the first time, keeps one copy, and the
  message carries it; after a refusal, *Send again* uploads afresh

---

### User Story 2035:

- **Summary:** An upload the Cockpit is still taking waits instead of failing
- **Status:** native app only: implemented in [d1a95886](https://github.com/idvorkin/context-grabber/commit/d1a95886); verified by `InboxUploadKeyTests` (host: the Cockpit's in_flight 409 waits and holds the items behind it, any other or unmarked 409 refuses and keeps the file)
- **Issues:** context-grabber-vdhu
- **Spec:** [Share into Grabber Native, and Larry's inbox — Phase 2: to Larry](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client sending a big file that the Cockpit is still writing from an earlier try
- **I want** the app to wait and try again rather than call the file refused
- **so that** nothing I send is lost or reads as wrong when the Cockpit is only slow

#### Acceptance Criteria:
- **Scenario:** The Cockpit says the same upload is still going in
- **Given:** a waiting file or picture whose earlier upload the Cockpit is still taking
- **When:** the app sends it and the Cockpit answers that it is still running
- **Then:** it stays **Not sent yet**, the items behind it wait, and it goes again after the usual wait; any other
  conflict reads as refused with the Cockpit's reason

---

### User Story 2036:

- **Summary:** A picture the Cockpit refuses stays on the phone with Send again
- **Status:** native app only: implemented in [d1a95886](https://github.com/idvorkin/context-grabber/commit/d1a95886); verified by `InboxUploadKeyTests` (host: a refused picture keeps its bytes, says so, and goes again as the same message under a fresh key; a picture the phone can't read has no Send again)
- **Issues:** context-grabber-vdhu
- **Spec:** [Chat with Larry in Grabber Native — A file the Cockpit won't take](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing photos
- **I want** a picture the Cockpit refused to stay on my phone with *Send again*, as a file does
- **so that** a refusal never loses a picture I can't easily share again

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses a picture
- **Given:** a picture waiting in a chat
- **When:** the Cockpit refuses its upload
- **Then:** the problem gives the Cockpit's reason and says the picture is still on this phone, *Send again* is
  beside it and sends the same message once more; a picture the phone itself can't read has no *Send again*

---

### User Story 2037:

- **Summary:** A waiting file that has become empty says so instead of reading as unreadable
- **Status:** native app only: implemented in [fa025923](https://github.com/idvorkin/context-grabber/commit/fa025923); verified by `InboxUploadKeyTests` (host: an empty waiting file sends nothing, says it is empty with no Send again, and the items behind it still go)
- **Issues:** context-grabber-ue7e
- **Spec:** [Share into Grabber Native, and Larry's inbox — Phase 2: to Larry](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client whose waiting file was emptied by the app that made it
- **I want** the problem to say the file is empty, not that the phone can't read it
- **so that** I know to share it again once it has something in it

#### Acceptance Criteria:
- **Scenario:** The waiting file is empty
- **Given:** a file waiting in the Inbox that is still on the phone but holds 0 bytes
- **When:** the app sends
- **Then:** nothing is uploaded, it reads *the file is empty, so there is nothing to send* with no *Send again*, and
  the items behind it still go

---

### User Story 1762:

- **Summary:** A named download shows its name, kind and size in chat
- **Status:** native app only. Implemented in [96869a9b9](https://github.com/idvorkin/context-grabber/commit/96869a9b9). Verified by `ChatTests` on the host and by `ChatFileUITests` on the iPhone 17 simulator (rung 2, *Trip.zip, ZIP file · 2.4 MB* on [e0689d6bb](https://github.com/idvorkin/context-grabber/commit/e0689d6bb)). Larry built and tested wasm on `96869a9b9`.
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Native chat — Any other file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading a thread where a zip, an audio file or a Pages document was shared
- **I want** it shown as a file with its name and size
- **so that** a file the Cockpit can't preview still reaches me and never draws as a broken picture

#### Acceptance Criteria:
- **Scenario:** A file the Cockpit kept as a download
- **Given:** a message whose attachment is a kind the Cockpit doesn't preview, and the Cockpit names it *Trip.zip*, 2.4 MB
- **When:** the thread shows it
- **Then:** a file row reads *Trip.zip* and *ZIP file · 2.4 MB*

### User Story 1767:

- **Summary:** Only a picture's own kind draws as a picture
- **Status:** native app only. Implemented in [96869a9b9](https://github.com/idvorkin/context-grabber/commit/96869a9b9). Classification and reference validation are covered by `ChatTests` and `FoundationLiteTests` on the host. `ChatFileUITests` on the iPhone 17 simulator (rung 2, [e0689d6bb](https://github.com/idvorkin/context-grabber/commit/e0689d6bb)) captured the mixed message and checked its two file rows.
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Native chat — Any other file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading a message that mixes pictures and other files
- **I want** only the pictures drawn as pictures
- **so that** no other file shows as a broken picture

#### Acceptance Criteria:
- **Scenario:** Only pictures draw as pictures
- **Given:** a message with a PNG, a PDF and a zip
- **When:** the thread shows it
- **Then:** the PNG is a picture, the PDF a document row and the zip a download row

### User Story 1768:

- **Summary:** A download the Cockpit doesn't name still shows as a row
- **Status:** native app only: implemented in [96869a9b9](https://github.com/idvorkin/context-grabber/commit/96869a9b9); verified by `ChatTests` (host)
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Native chat — Any other file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading a thread with a file whose name didn't come with it
- **I want** a row for it all the same
- **so that** a missing name never hides the file

#### Acceptance Criteria:
- **Scenario:** The Cockpit doesn't name the file
- **Given:** a message whose zip has no name from the Cockpit
- **When:** the thread shows it
- **Then:** the row reads *File* and *ZIP file*, with no size

### User Story 1769:

- **Summary:** Tapping a download opens it in the system's preview
- **Status:** native app only. Implemented in [96869a9b9](https://github.com/idvorkin/context-grabber/commit/96869a9b9) with local storage updated in [ba2f19da5](https://github.com/idvorkin/context-grabber/commit/ba2f19da5). Story 1125 covers opening a PDF in the system preview. Opening and sharing or saving a download on the phone remain unverified.
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Native chat — Any other file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, reading a thread with a download row
- **I want** to open the file from its row
- **so that** I can read, share or save it

#### Acceptance Criteria:
- **Scenario:** A download is tapped
- **Given:** a download row for *Trip.zip*, which the Cockpit still has
- **When:** I tap the row
- **Then:** the file is fetched and the preview opens it as *Trip.zip*, to share or save

### User Story 1770:

- **Summary:** A download whose name can't be a file name still opens
- **Status:** native app only. Implemented in [ba2f19da5](https://github.com/idvorkin/context-grabber/commit/ba2f19da5). `ChatTests` on the host covers slashes, colons, dot paths, control characters, long names and missing names. The resulting copy in the phone's preview remains unverified.
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Native chat — Any other file](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor, opening a download with an odd name, or none
- **I want** its copy on the phone to take a name that works
- **so that** the file opens, and a share or save keeps its type

#### Acceptance Criteria:
- **Scenario:** The name holds a slash
- **Given:** a download row for *Q3/Q4 notes.zip*
- **When:** I tap the row
- **Then:** the preview opens it as *Q3-Q4 notes.zip*
