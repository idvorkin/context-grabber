# Feeding Larry: unsent words

What I typed or spoke but haven't sent: kept per chat, across launches, and never lost to a recording.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 1794:

- **Summary:** A chat's unsent words are there when I come back to it
- **Status:** implemented in [427c50577](https://github.com/idvorkin/context-grabber/commit/427c50577) and [455935e05](https://github.com/idvorkin/context-grabber/commit/455935e05); verified on the host rung (`ChatDraftsTests`) and the simulator (`ChatDraftUITests`, iPhone 17 and iPad Pro 11-inch; passed on both again at [6f2c89cb1](https://github.com/idvorkin/context-grabber/commit/6f2c89cb1) with no stalled waits; earlier iPad runs that stalled 60 s waiting for XCTest's idle signal after Back were the test tool under a busy Mac, not this change: the stalls came only in busy rounds, a build with the draft store off stalled too, and builds without this code stall the same way, bead context-grabber-qnpz). Not on a device
- **Issues:** bead context-grabber-0gon (2026-12-03, found while testing the Larry widget: words typed and not sent were lost on leaving a chat)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** what I typed in a chat to wait there until I send it
- **so that** I never write the same thing twice

#### Acceptance Criteria:
- **Scenario:** Leaving and coming back
- **Given:** words typed in a thread's bar and not sent
- **When:** I go Back, look at another chat, and open the thread again
- **Then:** the words are in its bar, and the other chat's bar never showed them

### User Story 1795:

- **Summary:** A new chat's unsent words wait for the next new chat
- **Status:** implemented in [427c50577](https://github.com/idvorkin/context-grabber/commit/427c50577) and [455935e05](https://github.com/idvorkin/context-grabber/commit/455935e05); verified on the host rung (`ChatDraftsTests`) and the simulator (`ChatDraftUITests`, iPhone 17 and iPad Pro 11-inch; passed on both again at [6f2c89cb1](https://github.com/idvorkin/context-grabber/commit/6f2c89cb1) with no stalled waits; earlier iPad runs that stalled 60 s waiting for XCTest's idle signal after Back were the test tool under a busy Mac, not this change: the stalls came only in busy rounds, a build with the draft store off stalled too, and builds without this code stall the same way, bead context-grabber-qnpz). Not on a device
- **Issues:** bead context-grabber-0gon (2026-12-03, found while testing the Larry widget: words typed and not sent were lost on leaving a chat)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** what I began in a new chat kept apart from every thread
- **so that** a thought I left is still there, and lands in no other chat

#### Acceptance Criteria:
- **Scenario:** A new chat left unsent
- **Given:** words typed in a new chat nothing was sent from
- **When:** I leave it, open a thread, then open a new chat
- **Then:** the new chat has the words and the thread does not

### User Story 1796:

- **Summary:** Sent words don't come back
- **Status:** implemented in [427c50577](https://github.com/idvorkin/context-grabber/commit/427c50577) and [455935e05](https://github.com/idvorkin/context-grabber/commit/455935e05), then [79c6c7dde](https://github.com/idvorkin/context-grabber/commit/79c6c7dde) (a covered bar on the same chat; compiled in the Mac build, not run); verified on the host rung (`ChatDraftsTests`) and the simulator (`ChatDraftUITests`, iPhone 17 and iPad Pro 11-inch; passed on both again at [6f2c89cb1](https://github.com/idvorkin/context-grabber/commit/6f2c89cb1) with no stalled waits; earlier iPad runs that stalled 60 s waiting for XCTest's idle signal after Back were the test tool under a busy Mac, not this change: the stalls came only in busy rounds, a build with the draft store off stalled too, and builds without this code stall the same way, bead context-grabber-qnpz). Not on a device
- **Issues:** bead context-grabber-0gon (2026-12-03, found while testing the Larry widget: words typed and not sent were lost on leaving a chat)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** a bar that is empty once its words are sent
- **so that** I never send the same thing twice

#### Acceptance Criteria:
- **Scenario:** Sending a kept message
- **Given:** a thread whose bar holds words kept from before
- **When:** I send them, leave and come back
- **Then:** the bar is empty

### User Story 1797:

- **Summary:** Unsent words survive the app closing, on this device only
- **Status:** implemented in [427c50577](https://github.com/idvorkin/context-grabber/commit/427c50577) and [455935e05](https://github.com/idvorkin/context-grabber/commit/455935e05), then [b7f6de5c1](https://github.com/idvorkin/context-grabber/commit/b7f6de5c1) (the file on its own); verified on the host rung (`ChatDraftsTests`, `ChatDraftFileTests`) and the simulator (`ChatDraftUITests`, iPhone 17 and iPad Pro 11-inch; passed on both again at [6f2c89cb1](https://github.com/idvorkin/context-grabber/commit/6f2c89cb1) with no stalled waits; earlier iPad runs that stalled 60 s waiting for XCTest's idle signal after Back were the test tool under a busy Mac, not this change: the stalls came only in busy rounds, a build with the draft store off stalled too, and builds without this code stall the same way, bead context-grabber-qnpz). Not on a device
- **Issues:** bead context-grabber-0gon (2026-12-03, found while testing the Larry widget: words typed and not sent were lost on leaving a chat)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** my unsent words kept when the app is closed, and nowhere but my phone
- **so that** a killed app loses nothing and nothing unsent leaves the device

#### Acceptance Criteria:
- **Scenario:** The app closed
- **Given:** words typed in a thread and not sent
- **When:** the app is closed and opened again
- **Then:** the words are in that thread's bar, and no session log, export or backup holds them

### User Story 2019:

- **Summary:** Words after a first message follow it to its thread
- **Status:** implemented in [427c50577](https://github.com/idvorkin/context-grabber/commit/427c50577); verified on the host rung (`ChatDraftsTests`). Not on the simulator or a device
- **Issues:** bead context-grabber-0gon (2026-12-03, its review)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** what I typed after a new chat's first message to wait in the thread that message starts
- **so that** the rest of a thought stays with its beginning

#### Acceptance Criteria:
- **Scenario:** The first message lands while I am away
- **Given:** a new chat whose first message has not reached Larry, and more words typed after it
- **When:** I leave, the message reaches Larry, and I open its thread
- **Then:** the words are in that thread's bar, and a new chat's bar never showed them

### User Story 2020:

- **Summary:** A first message that starts no thread gives its words back
- **Status:** implemented in [79c6c7dde](https://github.com/idvorkin/context-grabber/commit/79c6c7dde); verified on the host rung (`ChatDraftsTests`). Not on the simulator or a device
- **Issues:** bead context-grabber-0gon (2026-12-03, its review)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** what I typed after a first message back when that message is refused or deleted
- **so that** words with no thread to go to are not lost

#### Acceptance Criteria:
- **Scenario:** The first message is refused or deleted while I am away
- **Given:** words typed after a first message that has not reached Larry, and other words unsent in a new chat
- **When:** that first message is refused or I delete it, and I open a new chat
- **Then:** its bar has the new chat's own words, then the returned words on a new line

### User Story 2021:

- **Summary:** A damaged file of unsent words is set aside
- **Status:** implemented in [b7f6de5c1](https://github.com/idvorkin/context-grabber/commit/b7f6de5c1); verified on the host rung (`ChatDraftFileTests`). Not on the simulator or a device
- **Issues:** bead context-grabber-0gon (2026-12-03, its review)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** unsent words the app can't make sense of left whole on the phone
- **so that** a problem with the file never erases what I wrote

#### Acceptance Criteria:
- **Scenario:** The file is damaged
- **Given:** kept words the app can't make sense of
- **When:** I open a chat and type
- **Then:** the damaged words are set aside out of backups, never written over, and what I type now is kept

### User Story 2022:

- **Summary:** Unsent words that can't be read now wait until they can
- **Status:** implemented in [b7f6de5c1](https://github.com/idvorkin/context-grabber/commit/b7f6de5c1); verified on the host rung (`ChatDraftFileTests`). Not on the simulator or a device
- **Issues:** bead context-grabber-0gon (2026-12-03, its review)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** unsent words left alone while the phone can't read them
- **so that** a problem with the file never erases what I wrote

#### Acceptance Criteria:
- **Scenario:** The file can't be read just now
- **Given:** kept words that can't be read
- **When:** I type in that chat, and come back to it once they can be read
- **Then:** nothing was written over them, and the bar has the kept words, then what I typed on a new line

### User Story 2023:

- **Summary:** A recording adds to the words already kept
- **Status:** implemented in this PR's third review round (its commit is named here once it exists); verified on the host rung (`ChatDraftsTests`) and compiled in the Mac build. No recording was made, on the simulator or a device
- **Issues:** bead context-grabber-0gon (2026-12-03, its review)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** what I say to go after the words I left in that chat
- **so that** speaking never erases what I wrote

#### Acceptance Criteria:
- **Scenario:** Speaking into a chat with kept words
- **Given:** a chat with kept words, in its bar or not shown there yet
- **When:** I tap the mic and speak
- **Then:** the bar has the kept words, then what I said

### User Story 2024:

- **Summary:** Words that arrive during a recording wait for its end
- **Status:** implemented in this PR's third review round (its commit is named here once it exists); verified on the host rung (`ChatDraftsTests`) and compiled in the Mac build. No recording was made, on the simulator or a device
- **Issues:** bead context-grabber-0gon (2026-12-03, its review)

#### Use Case:
- **As Igor,** writing to Larry in pieces between other things
- **I want** words that come back to a chat while I speak to wait until I stop
- **so that** neither what I say nor what I wrote is lost

#### Acceptance Criteria:
- **Scenario:** Words come back while I speak
- **Given:** a recording in a chat's bar
- **When:** words kept for that chat come back to it, and then the recording ends
- **Then:** the bar has what I said, then those words on a new line
