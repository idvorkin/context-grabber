# Feeding Larry: when the Cockpit is away

Chat's line to the Cockpit: the down banner, which failures file a report, redirects, and where a simulator sends.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 507:

- **Summary:** A simulator with no address leaves the real Cockpit alone
- **Status:** native app only: implemented in [87bb116](https://github.com/idvorkin/context-grabber/commit/87bb116); the decision and the share card asking nothing are `ChatCockpitTests` on the host; the simulator smoke's log shows no send tried; a board's turn failing on the address that cannot resolve was not run
- **Issues:** [#525](https://github.com/idvorkin/context-grabber/issues/525)
- **Spec:** [Chat with Larry in Grabber Native — On a simulator](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the person running test builds on the Mac
- **I want to** launch a simulator build without naming a Cockpit
- **so that** a test run never lands in Larry's chats or marks them read

#### Acceptance Criteria:
- **Scenario:** A plain launch on the simulator
- **Given:** a simulator build launched with no chat address, on a Mac that can reach the tailnet
- **When:** chat, the Inbox, a board's turn or the share card would ask the Cockpit for anything
- **Then:** no request goes to the real Cockpit

---

### User Story 508:

- **Summary:** The simulator's outbox stays put with no address
- **Status:** native app only: implemented in [87bb116](https://github.com/idvorkin/context-grabber/commit/87bb116); `ChatCockpitTests` on the host (real store, counted requests); the simulator smoke's chat section held a message back until context-grabber-gp7; since then the held message, with no retry, is `InboxOutboxTests` (host) instead
- **Issues:** [#525](https://github.com/idvorkin/context-grabber/issues/525)
- **Spec:** [Chat with Larry in Grabber Native — On a simulator](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the person running test builds on the Mac
- **I want to** leave messages behind from an earlier test run
- **so that** the next launch without an address cannot deliver them to Larry

#### Acceptance Criteria:
- **Scenario:** Leftover test messages
- **Given:** a simulator whose outbox holds waiting messages from an earlier run
- **When:** the app launches with no chat address, as a test that has nothing to do with chat does
- **Then:** every message is still waiting afterwards, unsent and not refused, and nothing is retried on a timer

---

### User Story 509:

- **Summary:** A simulator sends only where it is pointed
- **Status:** native app only: implemented in [87bb116](https://github.com/idvorkin/context-grabber/commit/87bb116); `ChatCockpitTests` on the host; the simulator smoke's chat section saw the held message reach the fake Cockpit once until context-grabber-gp7; since then a relaunch over the same outbox delivering it once is `InboxOutboxTests` (host) instead
- **Issues:** [#525](https://github.com/idvorkin/context-grabber/issues/525)
- **Spec:** [Chat with Larry in Grabber Native — On a simulator](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the person testing chat
- **I want to** name an address when I launch
- **so that** what the simulator holds goes to that stand-in, or to the real Cockpit only because I asked

#### Acceptance Criteria:
- **Scenario:** An address named at launch
- **Given:** a simulator with a message waiting from a launch that had no address
- **When:** a later launch names an address
- **Then:** the message goes to that address, once

---

### User Story 510:

- **Summary:** A simulator with no address says why
- **Status:** native app only: implemented in [87bb116](https://github.com/idvorkin/context-grabber/commit/87bb116); the launch line, the held count and the refresh's reason are read from the log in the simulator smoke's chat section; the problem as drawn on the list and in a thread was not looked at; since context-grabber-gp7 the held count is host-only (`ChatCockpitTests`, `InboxOutboxTests`) and the smoke reads the launch line and the list's reason in one launch with nothing waiting
- **Issues:** [#525](https://github.com/idvorkin/context-grabber/issues/525)
- **Spec:** [Chat with Larry in Grabber Native — On a simulator](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the person reading a test run's log
- **I want to** see at once why chat is doing nothing
- **so that** I don't mistake a missing address for a hang or a Cockpit that is away

#### Acceptance Criteria:
- **Scenario:** No address, chat opened
- **Given:** a simulator launched with no chat address
- **When:** chat opens, or a message is written
- **Then:** the log says there is no address and how many messages it held back, and the list and an open thread show a copyable problem saying so

---

### User Story 511:

- **Summary:** A phone or an iPad is unchanged
- **Status:** native app only: implemented in [87bb116](https://github.com/idvorkin/context-grabber/commit/87bb116); the decision for a device is `ChatCockpitTests` on the host; no device was built or run, so the phone itself is for Igor
- **Issues:** [#525](https://github.com/idvorkin/context-grabber/issues/525)
- **Spec:** [Chat with Larry in Grabber Native — On a simulator](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client on the phone
- **I want to** have nothing change about how chat reaches the Cockpit
- **so that** a rule for test builds never holds up a real message

#### Acceptance Criteria:
- **Scenario:** A device with no address
- **Given:** a build on a phone or an iPad, launched as always
- **When:** a message is written
- **Then:** it goes to the Cockpit as it did before this rule

---

### User Story 1136:

- **Summary:** A Cockpit that blinks files no report
- **Issues:** [#1245](https://github.com/idvorkin/context-grabber/issues/1245), [#1246](https://github.com/idvorkin/context-grabber/issues/1246), [#1247](https://github.com/idvorkin/context-grabber/issues/1247), [#1248](https://github.com/idvorkin/context-grabber/issues/1248), [#1249](https://github.com/idvorkin/context-grabber/issues/1249), [#1250](https://github.com/idvorkin/context-grabber/issues/1250), [#1251](https://github.com/idvorkin/context-grabber/issues/1251), [#1252](https://github.com/idvorkin/context-grabber/issues/1252), [#1253](https://github.com/idvorkin/context-grabber/issues/1253), [#1259](https://github.com/idvorkin/context-grabber/issues/1259), [#1268](https://github.com/idvorkin/context-grabber/issues/1268), [#1269](https://github.com/idvorkin/context-grabber/issues/1269)
- **Status:** implemented in [1a685bc5](https://github.com/idvorkin/context-grabber/commit/1a685bc5); verified by the host rung (`just native-test`, `CockpitOutageTests`: a blip that heals files nothing) and the Mac build (`just native-build-mac`); the simulator and the devices are not yet verified (no iPhone runs while the whiteboard work is in progress)
- **Spec:** [An error on screen files a report by itself](../superpowers/specs/2026-11-19-errors-file-themselves-design.md), [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the developer reading the automatic reports
- **I want to** get no report when the Cockpit's proxy answers 502 to one poll and the next one reads fine
- **so that** a chat that heals in four seconds does not become ten issues

#### Acceptance Criteria:
- **Scenario:** A Cockpit that blinks files no report
- **Given:** a chat thread is open, the device is online, and the Cockpit just answered HTTP 502 (or any 5xx, or the read timed
  out, could not connect or lost its connection)
- **When:** the next poll reads the thread
- **Then:** no automatic report was saved (a thread that had loaded shows no banner for one blip, story 1606), and the log
  has `chat` `cockpit_outage` `ended` with `filed: false`

---

### User Story 1139:

- **Summary:** A Cockpit that stays away files one report
- **Issues:** [#1245](https://github.com/idvorkin/context-grabber/issues/1245), [#1246](https://github.com/idvorkin/context-grabber/issues/1246), [#1247](https://github.com/idvorkin/context-grabber/issues/1247), [#1248](https://github.com/idvorkin/context-grabber/issues/1248), [#1249](https://github.com/idvorkin/context-grabber/issues/1249), [#1250](https://github.com/idvorkin/context-grabber/issues/1250), [#1251](https://github.com/idvorkin/context-grabber/issues/1251), [#1252](https://github.com/idvorkin/context-grabber/issues/1252), [#1253](https://github.com/idvorkin/context-grabber/issues/1253), [#1259](https://github.com/idvorkin/context-grabber/issues/1259), [#1268](https://github.com/idvorkin/context-grabber/issues/1268), [#1269](https://github.com/idvorkin/context-grabber/issues/1269)
- **Status:** implemented in [1a685bc5](https://github.com/idvorkin/context-grabber/commit/1a685bc5); verified by the host rung (`just native-test`, `CockpitOutageTests`: two minutes of failures file once, a pause starts the count again) and the Mac build (`just native-build-mac`); the simulator and the devices are not yet verified (no iPhone runs while the whiteboard work is in progress)
- **Spec:** [An error on screen files a report by itself](../superpowers/specs/2026-11-19-errors-file-themselves-design.md), [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the developer reading the automatic reports
- **I want to** get one report when the Cockpit stays away, and no more while it lasts
- **so that** a real outage is still seen, once

#### Acceptance Criteria:
- **Scenario:** A Cockpit that stays away files one report
- **Given:** a chat thread is open, the device is online, and every read has failed the way story 1136 names for 2 minutes
- **When:** the next read fails that way
- **Then:** one automatic report is saved for the outage, saying how long it has lasted and how many reads failed; no other is
  saved while it lasts; the log has `cockpit_outage` `filed`, and `ended` with `filed: true` once a read gets through

---

### User Story 1600:

- **Summary:** A device that is offline files no report
- **Issues:** [#1245](https://github.com/idvorkin/context-grabber/issues/1245), [#1246](https://github.com/idvorkin/context-grabber/issues/1246), [#1247](https://github.com/idvorkin/context-grabber/issues/1247), [#1248](https://github.com/idvorkin/context-grabber/issues/1248), [#1249](https://github.com/idvorkin/context-grabber/issues/1249), [#1250](https://github.com/idvorkin/context-grabber/issues/1250), [#1251](https://github.com/idvorkin/context-grabber/issues/1251), [#1252](https://github.com/idvorkin/context-grabber/issues/1252), [#1253](https://github.com/idvorkin/context-grabber/issues/1253), [#1259](https://github.com/idvorkin/context-grabber/issues/1259), [#1268](https://github.com/idvorkin/context-grabber/issues/1268), [#1269](https://github.com/idvorkin/context-grabber/issues/1269)
- **Status:** implemented in [1a685bc5](https://github.com/idvorkin/context-grabber/commit/1a685bc5); verified by the host rung (`just native-test`, `CockpitOutageTests`: the device offline never files) and the Mac build (`just native-build-mac`); the simulator and the devices are not yet verified (no iPhone runs while the whiteboard work is in progress)
- **Spec:** [An error on screen files a report by itself](../superpowers/specs/2026-11-19-errors-file-themselves-design.md), [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the developer reading the automatic reports
- **I want to** get no report when a chat read fails because the device's own connection is down
- **so that** the iPad waking before the app notices it is offline (#1268) is not an issue

#### Acceptance Criteria:
- **Scenario:** A device that is offline files no report
- **Given:** the app has not yet noticed the device is offline
- **When:** a chat read fails with *The Internet connection appears to be offline*
- **Then:** it shows *The Cockpit isn't answering* with Copy error and saves no report, however long it lasts

---

### User Story 1601:

- **Summary:** Any other failed chat read files at once
- **Issues:** [#1245](https://github.com/idvorkin/context-grabber/issues/1245), [#1246](https://github.com/idvorkin/context-grabber/issues/1246), [#1247](https://github.com/idvorkin/context-grabber/issues/1247), [#1248](https://github.com/idvorkin/context-grabber/issues/1248), [#1249](https://github.com/idvorkin/context-grabber/issues/1249), [#1250](https://github.com/idvorkin/context-grabber/issues/1250), [#1251](https://github.com/idvorkin/context-grabber/issues/1251), [#1252](https://github.com/idvorkin/context-grabber/issues/1252), [#1253](https://github.com/idvorkin/context-grabber/issues/1253), [#1259](https://github.com/idvorkin/context-grabber/issues/1259), [#1268](https://github.com/idvorkin/context-grabber/issues/1268), [#1269](https://github.com/idvorkin/context-grabber/issues/1269)
- **Status:** implemented in [1a685bc5](https://github.com/idvorkin/context-grabber/commit/1a685bc5); verified by the host rung (`just native-test`, `CockpitOutageTests`: other failures file at once) and the Mac build (`just native-build-mac`); the simulator and the devices are not yet verified (no iPhone runs while the whiteboard work is in progress)
- **Spec:** [An error on screen files a report by itself](../superpowers/specs/2026-11-19-errors-file-themselves-design.md), [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the developer reading the automatic reports
- **I want to** keep a report for a chat read that fails in a way an outage does not explain
- **so that** a real bug is not hidden by the outage rule

#### Acceptance Criteria:
- **Scenario:** Any other failed chat read files at once
- **Given:** a chat thread is open
- **When:** the Cockpit answers HTTP 404, or an answer the app cannot read
- **Then:** it files at once, as story 155 says

---

### User Story 1602:

- **Summary:** The chat list keeps trying while the Cockpit is away
- **Issues:** [#1245](https://github.com/idvorkin/context-grabber/issues/1245), [#1246](https://github.com/idvorkin/context-grabber/issues/1246), [#1247](https://github.com/idvorkin/context-grabber/issues/1247), [#1248](https://github.com/idvorkin/context-grabber/issues/1248), [#1249](https://github.com/idvorkin/context-grabber/issues/1249), [#1250](https://github.com/idvorkin/context-grabber/issues/1250), [#1251](https://github.com/idvorkin/context-grabber/issues/1251), [#1252](https://github.com/idvorkin/context-grabber/issues/1252), [#1253](https://github.com/idvorkin/context-grabber/issues/1253), [#1259](https://github.com/idvorkin/context-grabber/issues/1259), [#1268](https://github.com/idvorkin/context-grabber/issues/1268), [#1269](https://github.com/idvorkin/context-grabber/issues/1269)
- **Status:** implemented in [1a685bc5](https://github.com/idvorkin/context-grabber/commit/1a685bc5); verified by the Mac build (`just native-build-mac`) only, the retry being app code no host test reaches; the simulator and the devices are not yet verified (no iPhone runs while the whiteboard work is in progress)
- **Spec:** [An error on screen files a report by itself](../superpowers/specs/2026-11-19-errors-file-themselves-design.md), [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** the developer reading the automatic reports
- **I want to** see the chat list read again by itself while it shows that the Cockpit is away
- **so that** the list heals without my pulling it, and the outage ends as soon as the Cockpit answers

#### Acceptance Criteria:
- **Scenario:** The chat list keeps trying while the Cockpit is away
- **Given:** the chat list is on screen and its last read failed the way story 1136 names, whether or not the banner of story 1604 shows yet
- **When:** 15 seconds pass
- **Then:** the list is read again, and again every 15 seconds until it reads or leaves the screen

---

### User Story 1604:

- **Summary:** The chat list says plainly when the Cockpit is down
- **Issues:** bead `context-grabber-3kgu`, [#1352](https://github.com/idvorkin/context-grabber/issues/1352), [#1353](https://github.com/idvorkin/context-grabber/issues/1353), [#1361](https://github.com/idvorkin/context-grabber/issues/1361)
- **Status:** implemented in [51a53eab](https://github.com/idvorkin/context-grabber/commit/51a53eab); verified by the host rung (`just native-test`, `CockpitDownTests`), the Mac build (`just native-build-mac`) and the iPad Pro 11-inch (M5) simulator (`ChatCockpitDownUITests` against the fake Cockpit answering 502, with the other chat classes); the devices are not yet verified
- **Spec:** [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor reading his chats
- **I want to** see *Cockpit not answering* at the top of the chat list when the Cockpit can't be reached or answers 5xx, with the chats it last read still under it
- **so that** an empty or stale list never passes for *no chats* or *nothing new*

#### Acceptance Criteria:
- **Scenario:** The chat list says plainly when the Cockpit is down
- **Given:** the device is online and the Cockpit answers the list's reads with HTTP 502 (or any 5xx, a timeout, or a refused connection)
- **When:** the list's reads fail enough to count as down: the first failure while it holds no rows, the second in a row once it has read
- **Then:** a banner beginning *Cockpit not answering* shows at the top with Copy error, with the rows it last read still under it

---

### User Story 1605:

- **Summary:** The down banner says what failed, since when, and the last good read
- **Issues:** bead `context-grabber-3kgu`, [#1352](https://github.com/idvorkin/context-grabber/issues/1352), [#1353](https://github.com/idvorkin/context-grabber/issues/1353), [#1361](https://github.com/idvorkin/context-grabber/issues/1361)
- **Status:** implemented in [51a53eab](https://github.com/idvorkin/context-grabber/commit/51a53eab); verified by the host rung (`just native-test`, `CockpitDownTests`), the Mac build (`just native-build-mac`) and the iPad Pro 11-inch (M5) simulator (`ChatCockpitDownUITests` against the fake Cockpit answering 502, with the other chat classes); the devices are not yet verified
- **Spec:** [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor reading his chats
- **I want to** copy the banner and get what failed, its HTTP status or reason, when it started failing and when the last good read was
- **so that** a report or a message to Larry carries the evidence (#1361 was a 502 on one thread at 12:39)

#### Acceptance Criteria:
- **Scenario:** The down banner says what failed, since when, and the last good read
- **Given:** a thread read at 12:31 and its reads have answered HTTP 502 since 12:39
- **When:** Igor copies the banner
- **Then:** the copy reads *Cockpit not answering — reading this chat answered HTTP 502 since 12:39; last good read 12:31*, a screen with no read since launch says *no good read since the app opened*, and the words stay the same while the outage lasts

---

### User Story 1606:

- **Summary:** The down banner waits for a second failure and clears itself
- **Issues:** bead `context-grabber-3kgu`, [#1352](https://github.com/idvorkin/context-grabber/issues/1352), [#1353](https://github.com/idvorkin/context-grabber/issues/1353), [#1361](https://github.com/idvorkin/context-grabber/issues/1361)
- **Status:** implemented in [51a53eab](https://github.com/idvorkin/context-grabber/commit/51a53eab); verified by the host rung (`just native-test`, `CockpitDownTests`), the Mac build (`just native-build-mac`) and the iPad Pro 11-inch (M5) simulator (`ChatCockpitDownUITests` against the fake Cockpit answering 502, with the other chat classes); the devices are not yet verified
- **Spec:** [Chat with Larry](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor reading his chats
- **I want to** see no banner for one blip the next poll heals, and see the banner go by itself when the Cockpit answers
- **so that** the banner means the Cockpit is really down, and I never have to pull to get rid of it

#### Acceptance Criteria:
- **Scenario:** The down banner waits for a second failure and clears itself
- **Given:** a thread is open with its messages loaded, and its reads have failed with HTTP 502, once (no banner) or long enough for the banner to show
- **When:** the next read gets through
- **Then:** no banner is on screen and the fresh messages are in place, and a later failure counts from one again, as does one more than five minutes after the thread's last failed read
---

### User Story 1608:

- **Summary:** A thread says it is loading while its first read is on its way
- **Issues:** [#1362](https://github.com/idvorkin/context-grabber/issues/1362)
- **Status:** implemented in [13706a3b](https://github.com/idvorkin/context-grabber/commit/13706a3b); verified by the host rung (`ChatThreadLoadingTests`), the Mac build (`just native-build-mac`) and the iPad Pro 11-inch (M5) simulator (`ChatCockpitDownUITests.testASlowFirstReadSaysItIsLoading` against the fake Cockpit's `/fake/slow`, with the other chat classes); the devices are not yet verified
- **Spec:** [Chat with Larry — Saying plainly when the Cockpit is down](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Igor opening a chat while the Cockpit is slow to answer
- **I want to** see that the chat is loading rather than a blank page
- **so that** I know it is on its way and do not take an empty screen for a lost chat

#### Acceptance Criteria:
- **Scenario:** A slow first read says it is loading
- **Given:** a thread that has not been read since the app opened, and a Cockpit that takes several seconds to answer it
- **When:** Igor opens the thread
- **Then:** the thread says *Loading this chat…* with a spinner at once, and when the read lands the messages replace it; a new chat from the +, a thread whose messages are already on screen, or the device offline never shows the line
---

### User Story 2031:

- **Summary:** A message I send never follows a redirect
- **Status:** implemented in [f5900ac3](https://github.com/idvorkin/context-grabber/commit/f5900ac3) (bead context-grabber-6o0h); verified by host tests against a real HTTP server (CockpitFetchTests: a 302 and a 307 answered as themselves, nothing reaching the other address, the copyable error naming it, the log line not); the chat smoke on the iPhone simulator sends through a 307 and checks nothing reached the other address and the message went once the Cockpit answered (without the fix the message went to the other address); not yet tried on the phone
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-6o0h

#### Use Case:
- **As** Igor, writing to Larry
- **I want** what I write to go only to my Cockpit
- **so that** nothing private ends up at another address

#### Acceptance Criteria:
- **Scenario:** The Cockpit's address answers with a redirect
- **Given:** the Cockpit's address answers a send by pointing it at another address
- **When:** I send a message
- **Then:** nothing goes to the other address, the message waits as unsent with a copyable error naming the status and where it pointed, and the log records the refusal without the message or that address

### User Story 2032:

- **Summary:** Nothing else the app sends to the Cockpit follows a redirect
- **Status:** implemented in [f5900ac3](https://github.com/idvorkin/context-grabber/commit/f5900ac3) (bead context-grabber-6o0h) and applied to call WebSockets in [12d0e9be](https://github.com/idvorkin/context-grabber/commit/12d0e9be). The original chat send was checked against a redirect in the simulator. `CockpitFetchTests` cover HTTP refusal and, in [09cbc646](https://github.com/idvorkin/context-grabber/commit/09cbc646), a WebSocket redirect to a working endpoint. A live call on the phone remains to be checked.
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-6o0h

#### Use Case:
- **As** Igor, answering a decision, drawing on the whiteboard, calling, or letting the app send my day
- **I want** every one of those to go only to my Cockpit
- **so that** no send or read anywhere in the app leaks through a redirect

#### Acceptance Criteria:
- **Scenario:** Another send meets a redirect
- **Given:** the Cockpit's address answers with a redirect
- **When:** the app sends a decision answer, a whiteboard turn or save, the archive, the daily summary, live context, the alert registration or the call's request
- **Then:** nothing goes to the other address and that send fails with its usual copyable error naming the status
