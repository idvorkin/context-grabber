# Building and testing

How a change gets from a commit to Igor's phone quickly, without giving up the evidence that it works. Written for this
app and meant to be shared with Igor's other apps once it has proved itself here.

The numbers these stories start from (2026-11-04, the whiteboard's UI tests on the iPhone 17 simulator): 56 tests in
about 25 minutes, one at a time, about 27 seconds each. Almost none of that is compiling or moving between tests. Of the
steps timed, about a third is waiting for the app to go idle, a fifth starting and stopping the app, a fifth finding
things on screen, and a sixth waiting for things to appear.

Part of the [user stories](README.md); persona and format are described there.

---

### User Story 670:

- **Summary:** Most of what a change needs proved is proved on the Mac, in seconds
- **Status:** not implemented; bead `context-grabber-3k6`. Moved to host tests so far, each with the UI or smoke checks that only repeated it cut: the whiteboard turn's rules (`WhiteboardGhostTurnsTests`, [3985337](https://github.com/idvorkin/context-grabber/commit/3985337)), the whiteboard's persistence policy (`BoardKeepingTests`, [f41be39](https://github.com/idvorkin/context-grabber/commit/f41be39)), the Inbox's send orchestration (`InboxOutboxTests`, [845a6f2](https://github.com/idvorkin/context-grabber/commit/845a6f2)) and the chat archive and new-thread rules (`ChatArchiverTests`, `ChatNewThreadScreenTests`, [23dd212](https://github.com/idvorkin/context-grabber/commit/23dd212)); verified together at [f83889f](https://github.com/idvorkin/context-grabber/commit/f83889f) on the Mac host (rung 1, 1,123 ContextCore tests) and the simulator (rung 2: the whiteboard and chat UI suites and the smoke). The duplicates the 2026-11-12 assessment found: story 770

#### Use Case:
- **As Igor,** waiting for a fix to reach his phone
- **I want to** have each rule tested on the Mac, in a library with no simulator, and keep the simulator for what only a real screen can show
- **so that** a change is proved in seconds, and the simulator's queue stays short

#### Acceptance Criteria:
- **Scenario:** A rule that needs no screen
- **Given:** a UI test whose check does not depend on a real view, gesture or system service
- **When:** the test is reviewed
- **Then:** its check moves to a host test, and the UI test is deleted or shrinks to what only the screen can show

---

### User Story 671:

- **Summary:** My other apps share the testing tools instead of each growing its own
- **Status:** not implemented; bead `context-grabber-3k6`

#### Use Case:
- **As Igor,** with several apps on one Mac
- **I want to** have the test helpers and the practice that worked here available to my other apps
- **so that** a speedup found in one app reaches the rest, and no app solves it again

#### Acceptance Criteria:
- **Scenario:** A practice that has proved itself here
- **Given:** a testing helper or practice has shortened this app's runs, with the measurement to show it
- **When:** another app starts its testing work
- **Then:** it can take the helper from the shared library and read the practice in the shared practices for every app

---

### User Story 672:

- **Summary:** UI tests keep the app open unless a restart is the point
- **Status:** started: `ChatArchiveUITests` shares one running app in [9fd6dbe4](https://github.com/idvorkin/context-grabber/commit/9fd6dbe4) and [3edeacae](https://github.com/idvorkin/context-grabber/commit/3edeacae) and goes back to the list by its own Back, verified on the simulator (iPhone 17, 2026-11-11: three tests, one launch, 26 s against 56-70 s relaunching each). A link home as the reset was tried first and dropped: XCTest waited 33 s for the app to idle after it. The other classes follow one at a time, each measured: `ChatSkillThreadUITests` shares one too in [9c2c9834](https://github.com/idvorkin/context-grabber/commit/9c2c9834) (iPhone 17, 2026-11-11: two tests, 22 s against 27 s). The whiteboard's paper classes stay as they are: `WhiteboardPaperLinesUITests` shared saved 11 s of 191 s, as their time is their own drawing and waiting, not launches, and a keyboard left up (#850) carried into the next test; bead `context-grabber-3k6`

#### Use Case:
- **As Igor,** waiting on a test run
- **I want to** have UI tests share a running app and move it to the state each one needs
- **so that** the run doesn't spend minutes starting and stopping the app

#### Acceptance Criteria:
- **Scenario:** A test that isn't about restarting
- **Given:** a UI test that doesn't check what survives a restart
- **When:** it begins after another test
- **Then:** it runs in the already open app, starting from the same clean state a fresh launch would give it

---

### User Story 673:

- **Summary:** A test checks for what it needs without a fixed wait
- **Status:** partly implemented in d91ca4d, 2e67445, 2fcd476: the UI tests wait with `appears(within:)`, verified on the simulator (rung 2, the board suite 63 tests in 1621 s, chat 22 of 22); on branch `native/673-waits` the whiteboard's waits for the save (the page number's *saved* value) and for ink to settle on screen replace 11 fixed pauses, verified on the simulator (2026-11-10: all 30 whiteboard tests pass in a ladder climb, 545 s against 661 s for the run before it; the four save waits pass alone on the iPad; PhoneBoardsUITests passes alone, its failure in the climb's order is #868); a wait for something to go away is story 1504; the rest remain: a new board settling (tangled with #850), a wait that proves nothing happened, and pauses before a screenshot kept for a person; bead `context-grabber-3k6`

#### Use Case:
- **As Igor,** waiting on a test run
- **I want to** have tests move on as soon as what they're waiting for is there
- **so that** looks that come a second late, and pauses of a set length, stop adding up to minutes

#### Acceptance Criteria:
- **Scenario:** The thing is already on screen
- **Given:** a UI test is waiting for something already on screen
- **When:** it checks
- **Then:** it moves on in well under a second

---

### User Story 674:

- **Summary:** After the pipeline, only what its changes touched runs again
- **Status:** not implemented; bead `context-grabber-3k6`

#### Use Case:
- **As Igor,** waiting for a ready PR to merge
- **I want to** have the last check before merging rerun only the tests a pipeline's changes could affect
- **so that** a change to a doc comment doesn't cost another full run

#### Acceptance Criteria:
- **Scenario:** The pipeline touched one test and a comment
- **Given:** the whole suite passed before the pipeline ran
- **and Given:** the pipeline changed only documents, comments and one test class
- **When:** the check before merging runs
- **Then:** it runs that test class, says what it skipped and why, and the PR's comment names the rung

---

### User Story 675:

- **Summary:** The most urgent work goes first on the simulator
- **Status:** not implemented; bead `context-grabber-3k6`

#### Use Case:
- **As Igor,** waiting for something he asked for
- **I want to** have a ready PR's last check run ahead of exploratory runs and repeats
- **so that** a fix one check away from my phone doesn't wait behind a test being repeated

#### Acceptance Criteria:
- **Scenario:** Two runs waiting on the one simulator
- **Given:** a ready PR's last check and an exploratory run are both waiting
- **When:** the simulator comes free
- **Then:** the PR's check runs first

---

### User Story 676:

- **Summary:** A full whiteboard run takes under ten minutes
- **Status:** not implemented; bead `context-grabber-3k6`; ten minutes is a proposed target, Igor's to change

#### Use Case:
- **As Igor,** deciding whether a whiteboard change is safe
- **I want to** have the whole whiteboard suite finish in under ten minutes
- **so that** running it is an easy choice rather than a half-hour wait

#### Acceptance Criteria:
- **Scenario:** A full run on an idle Mac
- **Given:** nothing else is using the simulator
- **When:** the full whiteboard suite runs
- **Then:** it finishes in under ten minutes and proves every behaviour the 25-minute suite proved, on the simulator or on the Mac

---

### User Story 799:

- **Summary:** The host rung's script checks pass or fail the same way when several run at once
- **Status:** implemented in [96aab44b](https://github.com/idvorkin/context-grabber/commit/96aab44b) (#990); verified on the host rung: the signing-guard check, 24 copies started 0.3 s apart in batches of six (0 failures; before the fix, 5 of 18 failed this way, exit 143 or the No Accounts case killed), then 43 more, 20 of them with all 18 cores busy at a load average of 133, in batches of five and alone (0 failures). Amended in [d53a4f90](https://github.com/idvorkin/context-grabber/commit/d53a4f90) (bead `context-grabber-srvp`): the signing-guard check waits up to 300 s for the stand-in caffeinate and for the guard's waiting line, guards only a hang reaches, not 5 s and 10 s; with caffeinate slowed by 7 s the old wait failed and the new one passes
- **Issues:** [#981](https://github.com/idvorkin/context-grabber/issues/981) (the signing-guard check's clean build killed with exit 143 while another agent's copy of the same check ran; the copy's cleanup ended every process naming the shared fake device, the other run's build included); its "held the display awake" check failing about 1 run in 8 (the fake build could finish before the background display-awake stand-in wrote its line); bead `context-grabber-srvp` (2026-12-10: wall-clock speed bounds in the host checks failed under load)

#### Use Case:
- **As Igor,** with several agents and the pipeline's test step running `just test` on one Mac at once
- **I want to** have every host check touch only its own run's processes and files, and wait for what it checks rather than race it
- **so that** a red host rung means the change broke something, and one agent's run never fails another's or parks a pipeline

#### Acceptance Criteria:
- **Scenario:** The same host check runs in two places at once
- **Given:** two copies of a host check run on one Mac, under load, with the real screen locked or not
- **When:** each sets up its fakes, runs its cases and cleans up
- **Then:** each passes or fails on its own merits: its cleanup stops only its own processes, none of its inputs is the Mac's real state, and a check of something started in the background waits for it to happen rather than racing it

---

### User Story 683:

- **Summary:** One command climbs the test ladder, cheapest rung first, and stops at the first failure
- **Status:** implemented in 735f6b4, e1dde12; the lint, host and simulator rungs ran for real on 2026-11-05 (rung 2 on one chat class: build 34 s, `ChatArchiveUITests` 7 of 7 in 198 s, the project generated first); the Mac rung has run only in dry runs; bead `context-grabber-3k6`; [spec](../superpowers/specs/2026-10-04-swift-native-app-design.md)

#### Use Case:
- **As Igor,** waiting to know whether a change is safe
- **I want to** run one command that tries the cheapest checks first and only goes on to the simulator tests this change touches
- **so that** a mistake shows up in seconds, and a change to one screen doesn't cost a half-hour run

#### Acceptance Criteria:
- **Scenario:** A change to the chat screen, and a failure on a cheap rung
- **Given:** the branch changed only chat's code
- **and Given:** the Mac build fails on it
- **and Given:** no other Xcode build is running
- **When:** the ladder runs
- **Then:** it stops at the Mac rung without starting the simulator, printing the seconds for each rung and that it stopped on the Mac

---

### User Story 686:

- **Summary:** A change to one screen runs that screen's own UI tests
- **Status:** implemented in 0712a24, 0e7e7b1; verified on the host rung (`scripts/native/test-ladder-map.sh`)
- **Issues:** [#795](https://github.com/idvorkin/context-grabber/issues/795)

#### Use Case:
- **As Igor,** changing one screen of the app
- **I want to** have the ladder run that screen's own UI tests
- **so that** the change is checked on the simulator before it reaches my phone, without the forty-five minutes of every test

#### Acceptance Criteria:
- **Scenario:** A change to the Gym Timer
- **Given:** the branch changed only the Gym Timer's code
- **When:** the ladder reaches the simulator rung
- **Then:** it runs the Gym Timer's own UI tests and no other screen's, naming them before it starts

---

### User Story 687:

- **Summary:** A change to a screen no simulator test opens is named, not passed over
- **Status:** implemented in 0712a24, 0e7e7b1; verified on the host rung (`scripts/native/test-ladder-map.sh`)
- **Issues:** [#795](https://github.com/idvorkin/context-grabber/issues/795)

#### Use Case:
- **As Igor,** reading what the ladder checked
- **I want to** be told when a change got no UI tests of its own
- **so that** a green run is never mistaken for a tested screen

#### Acceptance Criteria:
- **Scenario:** A change to the iPad's windows
- **Given:** the branch changed only the iPad's windows, which no simulator UI test opens
- **When:** the ladder runs
- **Then:** it chooses no UI tests for that change, names the changed file, and says how to run every UI test

---

### User Story 745:

- **Summary:** Every UI test run says where its time went
- **Status:** implemented in 28af189; verified on the host rung (`scripts/native/test-ui-timings.sh`, against a real whiteboard run's log); each line carries the ladder climb's run id on branch `native/ladder-ledger-1038` (story 1016), verified on the host rung by `scripts/native/test-ladder-map.sh`
- **Issues:** [#826](https://github.com/idvorkin/context-grabber/issues/826); [#1038](https://github.com/idvorkin/context-grabber/issues/1038)

#### Use Case:
- **As Igor,** waiting on slow simulator runs
- **I want to** see, after every UI test run, how long each test took and how much of that was launching the app, retried steps and waiting
- **so that** we speed up the part that actually costs the time, and can tell whether a change helped

#### Acceptance Criteria:
- **Scenario:** A UI test run finishes
- **Given:** a run of one or more UI test classes on the simulator
- **When:** its tests have finished, passed or failed
- **Then:** the run prints the slowest tests, each class's total and launch time, and the kinds of wait that cost the most, and keeps one line per test that later runs can be compared against

---

### User Story 750:

- **Summary:** A box with no Mac checks the whole app's Swift before anything reaches the Mac
- **Status:** implemented in [97a0b57](https://github.com/idvorkin/context-grabber/commit/97a0b57); verified on the Linux rung (`just test-linux` on aarch64 Ubuntu: 1,185 tests, the three cross-builds, the app's sources for iOS and the three script checks all ok); the Mac's own rungs are unchanged; a missing kept build directory created in [7dae5d56](https://github.com/idvorkin/context-grabber/commit/7dae5d56) (#904), verified on the host rung by running the new block alone: a relative path not yet there made and resolved against the caller, an uncreatable one stops with exit 2 naming it; the full Linux rung was not run, as this Mac has no Linux box; bare Apple-only imports caught on the Mac in [6b0bb364](https://github.com/idvorkin/context-grabber/commit/6b0bb364) and checked by the compiler's import scan in [f55f865e](https://github.com/idvorkin/context-grabber/commit/f55f865e) (bead context-grabber-cmk), verified on the host rung (`just native-test`: the check named BoardRoomBandTests and PaperProbeMoveAuditTests before their guards, passes after) and the Mac build
- **Issues:** the test-ladder audit of 2026-11-10 ("Linux as a real rung"); [#904](https://github.com/idvorkin/context-grabber/issues/904) (a kept build directory that did not exist yet failed the rung); bead `context-grabber-cmk` (two board tests imported CoreGraphics bare and broke Linux's swift test)

#### Use Case:
- **As Igor,** with agents working on Linux boxes while the Mac is busy or locked
- **I want to** have every change compiled and host-tested off the Mac first, app code included
- **so that** a type slip in a view or a broken ladder map shows up on the agent's box in minutes, not in the Mac's build an hour later

#### Acceptance Criteria:
- **Scenario:** An agent checks a Swift change that must build on Linux
- **Given:** a change to app code or package sources or tests, and a Linux box with Swift and the Darwin SDK
- **When:** the change goes through the Mac host rung or the Linux rung
- **Then:** the Mac host rung fails with the file and framework when an Apple-only import is reachable on Linux. A branch guarded by `#if canImport` or `#if os` passes when it excludes Linux. The Linux rung creates and uses a requested build directory (relative to the caller or absolute), or stops immediately and names it if creation fails. It runs ContextCore's tests, cross-compiles the package and the app, widgets, share extension and UI tests for Apple, then checks scripts including the ladder map and Linux imports. Each step reports success, failure or a skip with its reason.

---

### User Story 688:

- **Summary:** A new branch builds in a worktree that already has a build
- **Status:** implemented in 0e0cf96; verified on the Mac rung (a slot returned and re-leased for a new branch rebuilt in 7 s with one file touched, against 39 s for its first build); the pool raised from eight to twelve slots, two per build lane at the M5 Pro's six, in 7dfe36ee (config and docs only; `treehouse.toml` read back); raised to eighteen, at most three per build lane, for more parallel agents, in 82ecb6b7 (bead context-grabber-i8yf; config and docs only; slots 15 and 18 leased by `lease-slot.sh` under the eighteen-slot pool)
- **Issues:** [#803](https://github.com/idvorkin/context-grabber/issues/803)

#### Use Case:
- **As Igor,** with several agents each working on a branch of its own
- **I want to** have a new branch start in a worktree that was built before
- **so that** its first build takes the time of what changed, and build folders stop filling the disk

#### Acceptance Criteria:
- **Scenario:** A second branch in a returned worktree
- **Given:** a pool worktree was built for one branch and returned
- **When:** an agent leases it for a new branch and builds for the simulator
- **Then:** the build reuses what the earlier one compiled, and the Mac holds no more build folders than the pool has worktrees

---

### User Story 689:

- **Summary:** A stuck or flaky UI test costs a minute or two, not a whole rerun
- **Status:** implemented in 4337f19; verified on the host by `scripts/native/test-xcodebuild-log.sh` (a fake xcodebuild: the time limit, the retry, the stopped hang, a retry printing past the idle limit) and `scripts/native/test-ui-timings.sh` (a retried case named); the hang wait cut from 30 s to 10 s in e427499 (retries run before the one closing suite line, so the cut skips only xcodebuild's idle tail), verified on the host by the same check; on branch `native/flaky-retry-86z1` (story 1017) a case that passed only on its retry fails the run, verified on the host rung by the same two checks
- **Issues:** the pipeline timing study of 2026-11-10 (Igor: "I don't want to be spending 20 minutes in the simulator"; "fix all the issues"); bead context-grabber-tne1 (2026-11-22: the wrapper's end-of-run cleanup killed a watchdog by a number it had left long before, which a busy Mac had since given to another run's wrapper; that run exited 143 with nothing said. A watchdog is now stopped only while it is still the wrapper's own child)

#### Use Case:
- **As Igor,** waiting on a change to reach the phone
- **I want to** have a UI test that hangs or fails once cost little, while still being told about it
- **so that** one flaky case doesn't buy another 10-minute pass of the whole list

#### Acceptance Criteria:
- **Scenario:** A UI test run on the simulator
- **Given:** a run where one case fails once and passes on a second try, one case runs past two minutes, and xcodebuild sits idle after the last suite closes
- **When:** the run ends
- **Then:** the failed case alone ran again and the run's timing summary names it as passed only on retry, and the run fails for it unless it is quarantined (story 1017). The long case failed at two minutes. The wrapper began stopping xcodebuild once the log had been quiet for 10 s after suite closure and the result bundle wait was over (story 790), keeping the result from the log.

---

### User Story 790:

- **Summary:** A failed UI test's screenshots can still be opened after the run
- **Status:** implemented in [ce8857d2](https://github.com/idvorkin/context-grabber/commit/ce8857d2); verified on the host by `scripts/native/test-xcodebuild-log.sh` (a fake xcodebuild that writes its bundle for 8 s, silently, after its suite closes and then hangs: the stop waits for `Info.plist`, the failure names the bundle; one that never finishes is given up on at the limit and says so; a command's own bundle path is kept, a build gets none; the check fails against the old script), and on the simulator (rung 2, `GymTimerUITests`): the run's bundle at `native/Build/logs/ladder-ui-tests.xcresult` opened with `xcrun xcresulttool get test-results summary` (Passed, 1 test). That run's xcodebuild ended by itself, so the stop's wait was seen only with the fake. Amended in ff27c838 (bead `context-grabber-wyp5`): the stop waits for the last of several test targets, verified on the host by the same script (a second target quiet for 12 s past 1 s idle and 2 s bundle limits runs to its pass; the check fails against the old script)
- **Issues:** bead `context-grabber-r4wh` (2026-11-21: every recent result bundle in the pool slots held only `Staging`, no `Info.plist`, so `xcresulttool` called it corrupted and the screenshots failed tests keep were gone; evidence for two flaky tests had to be re-gathered by making the tests write PNGs); bead `context-grabber-wyp5` (2026-11-22: the stop armed on the first target's closing suite, so a second target that went quiet past the limits was stopped as hung; not yet seen on a run, the contracts' second target takes about 10 s)

#### Use Case:
- **As Igor,** or an agent, looking into a UI test that failed
- **I want to** open the run's result bundle and see the screenshots and view trees the failed test kept
- **so that** a failure is read from its evidence, not run again with extra instrumentation

#### Acceptance Criteria:
- **Scenario:** xcodebuild sits quiet after the last suite closes
- **Given:** a UI test run whose last suite has closed (in a run of several test targets, the last target's), while xcodebuild is still writing the run's result bundle
- **When:** the run's idle stop would fire
- **Then:** the run waits until the bundle is written in full (up to two minutes after the suite closed), then stops xcodebuild if it is still there; the bundle sits beside the run's log, named for the run, and opens with `xcrun xcresulttool`; a failed run names it; a bundle not written in time is given up on and the run says it can't be opened

---

### User Story 782:

- **Summary:** The simulator rung keeps the Mac's display on, and runs on a locked screen without its tests that open the mic
- **Status:** implemented in c58dba5; verified on the host by `scripts/native/test-ladder-map.sh` (fake `caffeinate` and lock probe: rung 2 runs under `caffeinate -d -i` after a `caffeinate -u`, the Mac rung under `-i` alone, and a locked screen stops rung 2 with exit 75 before anything builds); not yet seen on a real dark Mac; amended in a344919f (story 1022: a locked screen first waits up to 2 minutes for an unlock); amended on branch `fix/locked-skip-mic-wm8y` (bead `context-grabber-wm8y`: a locked screen no longer stops the rung, verified on the host by the same script: rung 2 on a locked screen runs its class and says it skips the tests that open the mic)
- **Issues:** the fast-sim-tests study of 2026-11-16 (the 915 run's whiteboard step: 29 minutes, 17 of them waiting for a dark, locked screen; a run that morning, two hours)

#### Use Case:
- **As Igor,** away from the Mac while a change climbs the ladder
- **I want to** have the simulator rung keep the display lit, and run on a locked screen with only the tests that open the mic held back
- **so that** a run that takes 11 to 14 minutes doesn't take 30 minutes or two hours, and a locked Mac still tests everything it safely can

#### Acceptance Criteria:
- **Scenario:** Starting the simulator rung
- **Given:** the Mac's display may be asleep, and its screen may be locked
- **When:** the ladder starts rung 2
- **Then:** it wakes the display and holds it on for the whole rung, and if the screen is locked it says *the Mac's screen is locked: rung 2 runs, skipping the tests that open the mic* and runs, the wrapper skipping those tests (story 1022)

---

### User Story 783:

- **Summary:** A UI test run that never starts is stopped in three minutes, naming the likely cause
- **Status:** implemented in c58dba5; verified on the host by `scripts/native/test-xcodebuild-log.sh` (a fake xcodebuild that never starts a suite is stopped and exits 75 with the message; one that compiles first, a build, and a run that starts in time are left alone)
- **Issues:** the fast-sim-tests study of 2026-11-16 (the only bound on a run that never started was the rung's 60-minute limit); bead context-grabber-625j (2026-12-06: the check timed the stop against 30 s, and a 2-second stop took longer on a Mac at load average in the hundreds; the script's checks now ask whether the run ended on its own under a guard only a hang reaches)

#### Use Case:
- **As Igor,** waiting on a UI test run
- **I want to** have a run whose first test hasn't started within three minutes stopped and blamed on the likely cause
- **so that** a dark or locked screen costs three minutes and a clear line, not a quarter of an hour or the whole time limit

#### Acceptance Criteria:
- **Scenario:** A run of built tests that doesn't start
- **Given:** a test run of an existing build, with no test suite started 180 s after xcodebuild began
- **When:** the 180 s pass
- **Then:** xcodebuild is stopped and the run fails with exit 75, saying no test started, that UI tests don't start with the display asleep or the screen locked, and whether the screen is locked now; a run that compiles first, or starts in time, runs on

---

### User Story 784:

- **Summary:** A change to one of the board's own view files runs only the UI test classes that open it
- **Status:** implemented in 1f27906 and 9d8c81c for the one such file on main, the board fixture hook (`WhiteboardRowDeleteUITests` and `ChatImageUITests`, where it ran all eight whiteboard classes and missed the chat one); verified on the host by `scripts/native/test-ladder-map.sh`. The board's two big views (the board and its paper) draw every board and still run every class. The view files on branches tonight get their rows as they land: the name in the bar (`WhiteboardRowDeleteUITests`), the panel's newest line (`WhiteboardTurnUITests`). The question cards (#919) have theirs: their two view files and their rules in `ContextCore` run `WhiteboardQuestionUITests` alone, and that class joined the whiteboard's list, which the map's check now holds to every `Whiteboard*UITests` class in the tree; #1041 (bead context-grabber-cplo): the conversation strip (#1039) runs `WhiteboardTurnUITests`, `WhiteboardConnectUITests` and `WhiteboardOnPaperUITests` and the smoke's whiteboard section instead of all fifteen, and a change with the canvas or the drawing screen in it takes every class; verified on the host by `scripts/native/test-ladder-map.sh` in `just test`
- **Issues:** the fast-sim-tests study of 2026-11-16 (any view file ran all eight whiteboard classes, 11 to 14 minutes); [#1041](https://github.com/idvorkin/context-grabber/issues/1041)

#### Use Case:
- **As Igor,** waiting on a fix to one small part of the board
- **I want to** have the simulator run the classes that open that part, not every whiteboard class
- **so that** a one-file view fix costs a minute or two of UI tests, not the whole whiteboard step

#### Acceptance Criteria:
- **Scenario:** A change to the board fixture hook
- **Given:** a branch that changes only the app's board fixture hook
- **When:** the test ladder climbs
- **Then:** the simulator runs the row-delete class and chat's picture-from-a-board class and no other whiteboard class, while a change to the board's own view still runs every whiteboard class, and `--full` still runs the whole suite

---

### User Story 753:

- **Summary:** A change to one whiteboard rule runs only the whiteboard tests that show it
- **Status:** implemented in 1107aad; verified on the host by `scripts/native/test-ladder-map.sh` (the paste, ghost and board-list rules, and the hooks running every class)
- **Issues:** the pipeline timing study of 2026-11-10 (any whiteboard file ran all 8 classes, 9–11 min)

#### Use Case:
- **As Igor,** waiting on a whiteboard fix to reach the iPad
- **I want to** have the simulator run only the whiteboard tests a change can break
- **so that** a change to how a paste is laid out doesn't cost a 10-minute pass of every board test

#### Acceptance Criteria:
- **Scenario:** A change to the paste rule
- **Given:** a branch that changes only how a paste is laid out on a board
- **When:** the test ladder climbs
- **Then:** the simulator runs the two paste test classes and no other whiteboard class, while a change to the board's own views or its launch hooks still runs every whiteboard class

---

### User Story 756:

- **Summary:** A change to the picture's frame, Larry's clock or the note runs only the turn and ghosts tests
- **Status:** implemented in [2b6dade](https://github.com/idvorkin/context-grabber/commit/2b6dade); verified on the host by `scripts/native/test-ladder-map.sh` (each of the three rules alone selecting the turn and the ghosts-on-paper classes)
- **Issues:** the pipeline timing study of 2026-11-10 (any whiteboard file ran all 8 classes, 9–11 min)

#### Use Case:
- **As Igor,** waiting on a fix to Larry's turn to reach the iPad
- **I want to** have the simulator run only the classes that show the picture's frame, Larry's clock and the note
- **so that** such a change doesn't cost a pass of every board test (story 753)

#### Acceptance Criteria:
- **Scenario:** A change to the picture's frame
- **Given:** a branch that changes only where Larry's picture is framed on the board
- **When:** the test ladder climbs
- **Then:** the simulator runs the turn and the ghosts-on-paper classes and no other whiteboard class (it ran all 8)

---

### User Story 754:

- **Summary:** UI tests don't wait for screens to slide
- **Status:** implemented in ed896a9 and be6e45f; verified on the simulator (iPhone 17, 2026-11-10): the chat suite's 16 tests went from about 243 s to 193 s, all passing; the whiteboard's classes keep their animations, as PaperLines on the iPad simulator counted a second stroke after the Board menu without them (the menu's closing tap reaching the canvas), until #850 is settled

#### Use Case:
- **As Igor,** waiting on a test run
- **I want to** have the app under UI test skip its sliding and fading animations
- **so that** each step stops waiting out an animation nobody is watching, and a whiteboard pass gets shorter

#### Acceptance Criteria:
- **Scenario:** A UI test opens a screen and a menu
- **Given:** any UI test but the whiteboard's, launched the way every UI test launches the app
- **When:** it pushes a screen, opens a sheet or a menu
- **Then:** the screen, sheet or menu is there at once rather than after its animation, and the app the phone runs is unchanged

---

### User Story 1924:

- **Summary:** A busy Mac never makes a UI test wait a minute for the glass to stop moving
- **Status:** implemented in [866d365c](https://github.com/idvorkin/context-grabber/commit/866d365c); verified on the iPad Pro 13-inch (M5) simulator (rung 2, 2026-12-03), `AskDraftUITests.testWordsTypedOnTheThreadsCardAreKeptOnTheAlertsCard` in 9 interleaved rounds on a busy Mac (load averages 15 to 120, four rounds with 12 CPU burners): with the old wait (`TEST_RUNNER_ANIMATION_IDLE_WAIT=keep`) 3 of 9 runs stalled 60 s after Back and failed past the 2-minute allowance, with the skip 0 of 9 stalled, all passing in 18 to 25 s; the run's log named the swizzle and XCTest's first question each time; narrowed to Grabber's own processes in [1420cf084](https://github.com/idvorkin/context-grabber/commit/1420cf084) (context-grabber-fg4h): on the iPhone 17 simulator `LarryWidgetUITests`' large and medium widget tests failed 2 of 2 with the skip on every process and passed 2 of 2 narrowed, the log answering NO for com.idvorkin.grabbernative and as XCTest would for com.apple.springboard; the iPad words test passed 2 of 2 narrowed at load averages of 200 to 280; the home screen's edit menu skips it too in [1be43918f](https://github.com/idvorkin/context-grabber/commit/1be43918f) (context-grabber-azis): on the iPhone 17 simulator the medium widget test's gallery add stalled 60 s at the long press and at Edit Home Screen in 3 of 4 runs and ran out its 2 minutes; with the skip 0 stalls, and after resetting a home page the repeats had filled, 3 of 3 passing. The Edit tap after them skips it too in [5f756944](https://github.com/idvorkin/context-grabber/commit/5f756944) (context-grabber-zecx): on the iPhone 17 simulator with the Mac locked, the medium widget test passed 4 of 4 with no retries, the animations wait after Edit down from about 0.9 s to under 0.4 s (before: 3 of 4 passing, the fourth an unrelated gallery-size failure). Medium-widget teardown was added in [c530ce13](https://github.com/idvorkin/context-grabber/commit/c530ce13) and refined through [8b13bc8d](https://github.com/idvorkin/context-grabber/commit/8b13bc8d). Two consecutive iPhone 17 simulator runs passed with the initial teardown.
- **Issues:** context-grabber-qnpz, context-grabber-fg4h (the skip reached the home screen too: the widget gallery's search field took no typing until it was narrowed to Grabber's own processes); context-grabber-azis (the home screen's long press and Edit Home Screen waited 60 s each for the same notice and used up a widget test's 2 minutes: that one step skips the wait too); context-grabber-y5sv (medium Larry widgets piled up between runs until the test could no longer add one); context-grabber-zecx (the Edit tap one step after azis's two waited 919 s for the same notice with the Mac locked: it skips that wait too and waits for its own button)

#### Use Case:
- **As Igor,** waiting on a test run while the Mac is busy with other lanes
- **I want to** have a UI test's step go on once the app has handled it, without waiting for animations that never end
- **so that** a busy round doesn't cost a minute per step or push a test past its time limit (the iPad stalls of 2026-11-26, 2026-11-27 and 2026-12-03)

#### Acceptance Criteria:
- **Scenario:** A tap while the Mac is busy
- **Given:** any UI test but the whiteboard's, launched the way every UI test launches the app, on the iPad simulator with the Mac busy
- **When:** it taps, types or goes Back and the app is ready for the next step
- **Then:** the next step starts without XCTest's 60-second wait for Grabber's animations to finish, and a short animation the test checks (a dimmed card) still shows. SpringBoard keeps the wait outside the widget test steps below. Safari and other apps keep the wait.

  - When adding a Larry widget, the test skips the wait for the Home Screen long press and *Edit Home Screen*. The wait is back for the toolbar's *Edit* button, *Add Widget*, the gallery's search field and typing. If the edit-menu steps stop the test, SpringBoard waits for animations again in the next test.
  - During teardown, the medium Larry widget test uses the page it left showing. It skips the wait for the long press on the widget it added and both *Remove Widget* and *Remove*. Each tap can be retried once if its menu or alert is still showing and the button is hittable after 1.5 seconds. The wait is back when the removal steps end. Teardown checks that two consecutive reads show one fewer medium Larry widget than before removal.

---

### User Story 755:

- **Summary:** One climb of the ladder runs the touched UI tests and the smoke on one build and one boot
- **Status:** implemented on branch `native/755-ladder-smoke`; verified by the ladder's map self-test (host: the smoke runs on the rung's build and simulator; a Gym Timer file maps to the timer section, a UI test file to none, shared code to all) and one real climb (iPhone 17, 2026-11-10: `--rung 2 --changed` a Gym Timer file built once, ran its two classes in 62 s, then the timer smoke on the same boot in 60 s, 145 s in all)

#### Use Case:
- **As Igor,** waiting on a change's simulator check
- **I want to** have the ladder run the smoke's touched sections right after the touched UI test classes, on the build and the simulator it already has
- **so that** a change pays for one simulator build, one boot and one wait for the build lock, not two

#### Acceptance Criteria:
- **Scenario:** A change to one feature
- **Given:** a branch that changes the Gym Timer's screen
- **When:** I run `just test-ladder`
- **Then:** rung 2 builds once, runs the timer's UI test classes, then the smoke's timer section on the same booted simulator, times each step, and stops at the first failure; `--dry-run` names the smoke's sections; `LADDER_SMOKE=0` leaves the smoke out

---

### User Story 770:

- **Summary:** A UI test that only repeats a host test or another UI test is cut, after the host test is seen to fail
- **Status:** implemented in [ebc153f](https://github.com/idvorkin/context-grabber/commit/ebc153f), [49d577c](https://github.com/idvorkin/context-grabber/commit/49d577c), [4abeb11](https://github.com/idvorkin/context-grabber/commit/4abeb11); verified on the host: before each delete the rule it held was broken by a one-line change and the host test that guards it was seen to fail, then the source restored (the mutations are in the PR). Where no host test held the rule it moved into `ContextCore` first (why a board can't open, what a table reads aloud), with host tests. The rest of the same trim is stories 757–759, 780 and 781. #905's pass over the call, export, home, drill and mirror suites: [105485e7](https://github.com/idvorkin/context-grabber/commit/105485e7) removes `HomeTodayCardUITests`' three-to-a-line checks, which `HomeGridUITests` makes on the same screen. Its other cuts are launches shared (story 757). The drill (`MetricDetailUITests`) and the strip sheets were already one launch each (49d29014). Export's one class, `HealthAccessUITests`, is the smoke's HealthKit grant and has nothing to cut
- **Issues:** the simulator assessment of 2026-11-12 (`~/tmp/agent/notes/2026-11-12-sim-tests-down-the-ladder.md`); story 670; #905

#### Use Case:
- **As Igor,** waiting on a whiteboard or chat change to reach the iPad
- **I want to** have the simulator run each rule once, where only a screen can show it
- **so that** a whiteboard pass costs about a minute and a half less, without a rule losing its test

#### Acceptance Criteria:
- **Scenario:** A UI test that repeats a host test
- **Given:** a UI test whose rule a host test already holds
- **When:** the rule is broken in the source by one line
- **Then:** the host test fails, and only then is the UI test deleted; when no host test fails, a host test is written first or the UI test stays

---

### User Story 757:

- **Summary:** Two UI tests that check one screen share a launch
- **Status:** implemented in [ebc153f](https://github.com/idvorkin/context-grabber/commit/ebc153f) (the whiteboard's two ghost tests in one launch, the colours test checking one colour, Larry's marks without a reopen); [6347bd17](https://github.com/idvorkin/context-grabber/commit/6347bd17) (bead context-grabber-3rk) puts the paper lines' four tests in two launches (a new board's grid with a board keeping its colour and lines; ruled or grid with the lines on Lilac), measured on the iPad simulator (rung 2): 97.9 s on average for the four today, 61.3 s for the two; verified on the host only (the UI tests typecheck); the simulator run of the changed UI tests and the smoke comes before the merge, on the final code. #905: [105485e7](https://github.com/idvorkin/context-grabber/commit/105485e7) applies it to the call, home and mirror suites. The Cockpit page's ☎ is the last step of `CockpitBackUITests`' launch, Report a problem's tile is checked in `HomeGridUITests`' launch, and the daily strip's two-week sheet shares the counters' launch: eight launches become five. Measured on the iPhone 17 simulator (rung 2), back to back on one lane, 2026-11-22: the seven classes' clean passes took 128.7 s and 142.7 s on main and 96.0 s after, about 40 s less in all. That is about 11 s less for a Cockpit change, 12 s for a daily strip change and 16 s for a `--full` or `--all` run's home classes, with nothing changed for the mirror
- **Issues:** the simulator assessment of 2026-11-12; story 770; #905

#### Use Case:
- **As Igor,** waiting on a whiteboard change's simulator pass
- **I want to** have checks of the same screen made in one launch of the app
- **so that** a launch, the slowest step of a UI test, is paid once per screen and not once per check

#### Acceptance Criteria:
- **Scenario:** Two UI tests that open the same screen
- **Given:** two UI tests that each launch the app to check one thing on the same screen
- **When:** they are merged
- **Then:** one launch makes every check both made, in the order the screen allows

---

### User Story 758:

- **Summary:** What an iPhone does with boards is read from the smoke's log, not from a test class of its own
- **Status:** implemented in [c9ec172](https://github.com/idvorkin/context-grabber/commit/c9ec172) and the review fix after it (the list's New board and the log's `new_board` read one rule); verified on the host (`BoardIndexTests`: a phone starts no board, draws on none, and the bar says to draw on the iPad; `scripts/native/test-ladder-map.sh`: a whiteboard change runs no iPhone class); the simulator run of the changed UI tests and the smoke comes before the merge, on the final code. The smoke reads `editable` as described in [the grid launch hook](../TESTING.md). No test looks at the phone's screen for the missing buttons any more, only at the rules they read, and *Send to Larry* still being there on a phone has no test
- **Issues:** the simulator assessment of 2026-11-12; stories 746, 770

#### Use Case:
- **As Igor,** waiting on a whiteboard change, whose UI tests run on an iPad simulator
- **I want to** have the iPhone's look at boards judged in the smoke's launch on the iPhone simulator
- **so that** a whiteboard change doesn't boot a second simulator for one class (about 65 s)

#### Acceptance Criteria:
- **Scenario:** The iPhone's look at the boards
- **Given:** a whiteboard change, whose UI test classes run on an iPad simulator
- **When:** the ladder climbs
- **Then:** what an iPhone does with boards (no New board, its own board look-only with the bar's reason) is read from the smoke's session log on the iPhone simulator it already booted, rather than from a class of its own in a second test session

---

### User Story 759:

- **Summary:** The minute-long Health session runs for a Health change, not a breathing change, and stops waiting for a sheet that isn't coming
- **Status:** implemented in [dc31beb](https://github.com/idvorkin/context-grabber/commit/dc31beb); verified on the host (`scripts/native/test-ladder-map.sh`: breathing code doesn't select `BreatheMindfulUITests`, the Health source does); the simulator run of the changed UI tests and the smoke comes before the merge, on the final code
- **Issues:** the simulator assessment of 2026-11-12; stories 242, 770

#### Use Case:
- **As Igor,** waiting on a change to the breathing screen
- **I want to** have the session that writes to Health run only when the Health code changes
- **so that** a breathing change is about 160 s shorter, and the write to Health is still checked when it can break

#### Acceptance Criteria:
- **Scenario:** A breathing change and a Health change
- **Given:** a branch that changes the breathing screen, and another that changes how the app writes to Health
- **When:** the ladder climbs each
- **Then:** the breathing change runs the breathing classes without the minute-long Health session, the Health change runs that session, and the session's wait for Health's sheet ends as soon as Today's cards show

---

### User Story 780:

- **Summary:** A chat change runs no check that belongs to the whiteboard or to a host test
- **Status:** implemented in [49d577c](https://github.com/idvorkin/context-grabber/commit/49d577c), [4abeb11](https://github.com/idvorkin/context-grabber/commit/4abeb11); verified on the host (`BoardIndexTests`: why a board can't open; `ChatTablesTests`: what a table reads aloud; `scripts/native/test-ladder-map.sh`); the simulator run of the changed UI tests and the smoke comes before the merge, on the final code. The table's label inside the bubble's combined label has no simulator check
- **Issues:** the simulator assessment of 2026-11-12; story 770

#### Use Case:
- **As Igor,** waiting on a chat change's simulator pass
- **I want to** have the chat classes hold only what a chat screen alone can show
- **so that** a chat pass is about half a minute shorter

#### Acceptance Criteria:
- **Scenario:** A chat change
- **Given:** a branch that changes the chat screens
- **When:** the ladder climbs
- **Then:** the chat classes run without a check that is whiteboard code (a link to a missing board) or a host test's (what a table reads aloud), and the picture's two ways out and the bar's mic share one launch each with the tests that already open those screens

---

### User Story 781:

- **Summary:** A metric's detail, the blog's tiles and the strip's sheets are each checked in fewer launches
- **Status:** implemented in [49d2901](https://github.com/idvorkin/context-grabber/commit/49d2901); verified on the host only (the strip's rules are `CounterWeekTests`; the UI tests typecheck); the simulator run of the changed UI tests and the smoke comes before the merge, on the final code
- **Issues:** the simulator assessment of 2026-11-12; story 770

#### Use Case:
- **As Igor,** waiting on a change to the mirror
- **I want to** have each screen's checks made in as few launches as the screen allows
- **so that** the mirror's UI tests stop paying a launch per check

#### Acceptance Criteria:
- **Scenario:** A screen's checks in one launch
- **Given:** a metric's detail, the blog's three tiles and the daily strip's press-and-hold sheets, each with its rules on the host
- **When:** their UI tests run
- **Then:** the detail's form, the report over it and its close are one launch; the three tiles are one launch that comes back from Safari between them; and each strip sheet makes one round of edit and save

---

### User Story 827:

- **Summary:** The smoke skips its audio checks on a locked Mac, and says so
- **Status:** implemented on branch `native/batch-decided-1114`; verified by the script check `scripts/native/test-smoke-lock.sh` in `just native-test` (the lock probe faked); and by a real smoke run on a locked Mac (`SMOKE_ONLY=call just native-test-sim` at 76eb6552, 2026-11-19, for #364): the real-audio call printed *skipped: Mac screen locked*, the run's last lines counted it as skipped, and the synthetic and dropped calls still ran and passed; amended in a344919f (story 1022: a smoke asked for on a locked screen waits for an unlock, then exits 75); amended in 4ee1f8a0 (story 1025: the real-audio call is also skipped with the lid closed on the built-in mic)
- **Issues:** [#419](https://github.com/idvorkin/context-grabber/issues/419) (a locked Mac starves the simulator's audio); [#364](https://github.com/idvorkin/context-grabber/issues/364) (the real-audio call's mic gave exact zeros and the clean call filed an automatic report; unlocked, it passes); Igor, 2026-11-14: skip them rather than rerun for 5 to 12 minutes

#### Use Case:
- **As Igor,** waiting on a simulator run while the Mac's screen has locked
- **I want to** have the audio checks skipped and named as skipped
- **so that** a locked screen doesn't fail the run and cost a rerun, and a skipped check is never read as a pass

#### Acceptance Criteria:
- **Scenario:** A smoke run on a locked Mac
- **Given:** a smoke run under way
- **When:** the screen locks after the smoke started (a smoke asked for on a locked screen starts as usual and skips the same checks, story 1022), and the smoke reaches the timer, breathing and the real-audio call
- **Then:** each prints *skipped: Mac screen locked* and doesn't run, the run's last lines count them as skipped and not passed, and unlocked they run as before (the real-audio call is also skipped while the lid is closed on the built-in mic, story 1025)

---

### User Story 828:

- **Summary:** A report of how long a change takes, from the repo
- **Status:** implemented on branch `native/batch-decided-1114`; run once by hand against GitHub and the deploys ledger, writing to a scratch folder; no automated check (it reads live GitHub). On branch `native/ladder-ledger-1038` (story 1016) only a cable install or a build TestFlight offers counts as on a device, the upload has its own column, and the ledger is written by the repo's own recorder: the one it named was never checked out, so the ledger did not exist (2026-11-21)
- **Issues:** the lead-time study of 2026-11-14; [#1038](https://github.com/idvorkin/context-grabber/issues/1038)

#### Use Case:
- **As Igor,** wanting to know where a change's time goes, week after week
- **I want to** run one recipe that reads the merged PRs and the deploys and writes the lead-time page
- **so that** the report outlives the scratch folder it was born in, and nothing private goes into the public repo

#### Acceptance Criteria:
- **Scenario:** Running the report
- **Given:** `gh` is signed in and the deploys ledger is where `LEAD_TIMES_DEPLOYS` says, or its default
- **When:** I run `just lead-times`
- **Then:** it writes `data.json` and `index.html` to the output folder, each PR's minutes from asked to merged to on a device, and nothing in the repo changes


---

### User Story 785:

- **Summary:** Up to four Mac and simulator jobs at once, as many as the Mac's memory allows
- **Status:** implemented in 33c2bb47; verified on the host by `scripts/native/test-build-lane.sh` (the lane count from the memory and from `BUILD_LANES`, the first free lane's lock, lane N's simulator named and cloned once, the wait for other xcodebuilds per lane, one lane unchanged) and the ladder's map self-test (the simulator rung takes a lane's lock); 3773facd (#1008) keeps both self-tests blind to a `BUILD_LANES` or `BUILD_LANE` in the shell, verified on the host by `just test` with `BUILD_LANES=6 BUILD_LANE=3` set and unset; the simulator rung keeps its lane count past its time limit, whose zsh reads `~/.zshenv` (context-grabber-jacw), verified on the host by the ladder's map self-test with a time limit that sets `BUILD_LANES=6` (fails without the fix, on a Mac with or without mac-driver); e5d9097f keeps the lane self-tests blind to a caller's `SIM`, `WHITEBOARD_SIM`, lane waits and lock folder (context-grabber-2l07), verified on the host by `scripts/native/test-lane-env.sh` (fails 6 checks before the fix, fewer than the ladder's 14 because its hostile environment is its own and not the ladder's; passes after) and `just test` with `SIM="iPad Pro 11-inch (M5)"` set. Amended in 5ad2d4c6 (bead `context-grabber-9e5c`): the wait for a free lane is timed by uptime, so a Mac asleep doesn't use it up; verified on the host by `scripts/native/test-build-lane.sh` (the script run with a sleep that moves its wall clock on 600 s per poll: it waits on and runs the job once a lane frees, where the old wait gave up with 75; every lane held still ends with 75 once the wait runs out)
- **Issues:** #954 (Igor, 2026-11-19, on the M5 Pro MacBook Pro, 48 GB, 18 cores: "this machine has way more horsepower so you can run multi simulators", "we can run 4 builds at once on this machine"); #1008 (a `BUILD_LANES` set in the shell, `BUILD_LANES=6` in Igor's `~/.zshenv` on 2026-11-20, leaked into the lane and ladder self-tests and failed `just test`); context-grabber-jacw (2026-11-21, once `~/gits/mac-driver` was cloned: its `time-limit` is a zsh script, so the timed rung read `BUILD_LANES=6` from `~/.zshenv` and the map self-test failed every `just test`); context-grabber-2l07 (2026-11-24: the ladder's `SIM="iPad Pro 11-inch (M5)"`, which AGENTS.md sets on every run, leaked into the lane self-test and failed 14 of its checks, so the ladder stopped at rung 1); bead `context-grabber-9e5c` (2026-12-10, found in the srvp sweep: the wait read wall time, so a Mac asleep ended it at wake)

#### Use Case:
- **As Igor,** with several agents fixing issues in parallel on a 48 GB Mac
- **I want to** have their Mac builds and simulator runs go side by side, up to what the Mac's memory holds, instead of queueing behind one lock
- **so that** an agent's simulator check waits for a free lane, not for every other agent's whole run, while a 16 GB Mac still runs one at a time

#### Acceptance Criteria:
- **Scenario:** The lane count
- **Given:** a Mac with 48 GB of memory and no `BUILD_LANES` set
- **When:** a Mac or simulator rung starts
- **Then:** the Mac has four build lanes (one for every 12 GB, at most four, at least one): one on a 16 GB Mac, and `BUILD_LANES` names any other number

- **Scenario:** A job takes the first free lane
- **Given:** four lanes, with lanes 1 and 2 busy
- **When:** a third agent's simulator rung starts
- **Then:** it runs at once in lane 3, says so, and uses lane 3's own simulators (*iPhone 17 lane 3*, *iPad Pro 11-inch (M5) lane 3*) and its own fake-server ports; when all four are busy it waits, for up to an hour, and the ladder counts that wait apart from the rung's own seconds

- **Scenario:** A lane's simulator, the first time
- **Given:** lane 3 has never run on this Mac
- **When:** its first job needs the iPhone simulator
- **Then:** *iPhone 17 lane 3* is made once as a copy of *iPhone 17*, taken while lane 1 is idle so the copy keeps Health access and the seeded data; `just native-sim-lanes` makes every lane's copies ahead of time

- **Scenario:** Other Xcode builds
- **Given:** four lanes and three other xcodebuilds running
- **When:** a simulator rung is about to start
- **Then:** it starts; with four others running it waits, and refuses after half an hour; on a one-lane Mac it waits for any other, as before

- **Scenario:** A one-lane Mac
- **Given:** a 16 GB Mac
- **When:** two agents start simulator rungs
- **Then:** the second waits for the first on the same lock as before lanes, older checkouts included, and runs on the same named simulators

---

### User Story 795:

- **Summary:** At most four host builds and tests at once, machine-wide
- **Status:** implemented in 1cb4e8c2; verified on the host by `scripts/native/test-host-lane.sh` (part of `just test`) and by `just test` and `just native-build-mac` passing through the slots: six jobs on four slots, never more than four running, all six run; the slot count from the cores and from `HOST_LANES`
- **Issues:** context-grabber-mkd0 (2026-11-22: about twenty agents ran `swift build` and `swift test` at once, 27 swift-frontend processes, load 281 on the 18-core Mac, from Larry's five-minute check; the Xcode builds queued in build lanes, the host builds didn't)

#### Use Case:
- **As Igor,** with many agents running `just test` and Mac builds on one Mac at the same time
- **I want to** have the host builds and tests (the lint, ContextCore's tests, the Mac build) take one of a few slots and the rest queue
- **so that** the Mac stays usable and each run finishes sooner than when all of them fight for the cores

#### Acceptance Criteria:
- **Scenario:** Six host jobs on four slots
- **Given:** an 18-core Mac with no `HOST_LANES` set, so four host slots (a quarter of the cores, at most four, at least one; `HOST_LANES` names any other number)
- **When:** six agents start a host job each through the slot wrapper
- **Then:** four jobs run and the other two wait for a slot. All six finish with at most four running at a time.

---

### User Story 797:

- **Summary:** A host job waiting for a slot says so, and gives up after an hour
- **Status:** implemented in 1cb4e8c2; verified on the host by `scripts/native/test-host-lane.sh` (part of `just test`) and by `just test` and `just native-build-mac` passing through the slots: the queued jobs say they are waiting for a host slot; every slot held past the wait is exit 75 with nothing run; the command's own exit 75 is its own. Amended in 5ad2d4c6 (bead `context-grabber-9e5c`): the hour is an hour of the Mac awake: the wait is timed by uptime; verified on the host by `scripts/native/test-host-lane.sh` (a faked 600 s sleep per poll: the job runs once its slot frees, where the old wait gave up with 75; a slot held past the wait is still 75)
- **Issues:** context-grabber-mkd0 (2026-11-22: about twenty agents ran `swift build` and `swift test` at once, 27 swift-frontend processes, load 281 on the 18-core Mac, from Larry's five-minute check; the Xcode builds queued in build lanes, the host builds didn't); bead `context-grabber-9e5c` (2026-12-10, found in the srvp sweep: the wait read wall time, so a Mac asleep ended it at wake)

#### Use Case:
- **As** an agent whose host job is queued behind others
- **I want to** see that it is waiting for a host slot rather than hung
- **so that** I wait for it instead of killing it or debugging a slow test

#### Acceptance Criteria:
- **Scenario:** Every slot busy
- **Given:** every host slot is held by another job
- **When:** I start a host job through the slot wrapper
- **Then:** the wrapper reports that it is waiting for a slot once. It runs the job when it acquires a slot or exits 75 after `HOST_LANE_WAIT` seconds (one hour by default) without running the job.

---

### User Story 798:

- **Summary:** A host slot whose holder died is free at once
- **Status:** implemented in 1cb4e8c2; verified on the host by `scripts/native/test-host-lane.sh` (part of `just test`) and by `just test` and `just native-build-mac` passing through the slots: a holder killed with `kill -9` frees its slot, and the next job runs in it without waiting though its lock file is still there. Amended in [d53a4f90](https://github.com/idvorkin/context-grabber/commit/d53a4f90) (bead `context-grabber-srvp`): the host check judges "the next job didn't wait" by the gate's waiting line and its exit, never by seconds, with the wall clock moved on 600 s during it, as a Mac asleep leaves it; its polls for the jobs to start wait up to 300 s, a guard only a hang reaches. It failed with the old 3 s wall-clock bound under that faked sleep, and with the old 20 s poll under a job slowed by 40 s
- **Issues:** context-grabber-mkd0 (2026-11-22: about twenty agents ran `swift build` and `swift test` at once, 27 swift-frontend processes, load 281 on the 18-core Mac, from Larry's five-minute check; the Xcode builds queued in build lanes, the host builds didn't); bead `context-grabber-srvp` (2026-12-10: wall-clock speed bounds in the host checks failed under load)

#### Use Case:
- **As** an agent starting a host build after another agent's run was killed or crashed
- **I want to** take the slot that run held without anyone cleaning up after it
- **so that** a dead run never leaves the Mac with fewer slots than it has

#### Acceptance Criteria:
- **Scenario:** A killed holder
- **Given:** a host job holding a slot was killed with `kill -9`, leaving its lock file behind
- **When:** the next host job starts
- **Then:** it takes that slot at once, without waiting

---

### User Story 1940:

- **Summary:** `just test` runs its host checks side by side and finishes well inside the gate's time
- **Status:** implemented in [2068e67f](https://github.com/idvorkin/context-grabber/commit/2068e67f). Verified on the host by `scripts/native/test-host-checks.sh`, `scripts/native/test-host-lane.sh` and `just test` end to end (52 checks, 0 failed, in 204 s at load 15–25, down from 536 s). One check at a time took 748 s at load 4–17.
- **Issues:** bead `context-grabber-f36q` (2026-12-10: the no-mistakes test step stopped `just test` with exit 143 at about 540 s on PR #1757; the same head passed in 536 s by hand. Measured 2026-12-11 one at a time: the wrapper's check 270 s, the ladder's map 156 s, hot reload's 83 s, ContextCore's tests 36 s, every other check under 30 s)

#### Use Case:
- **As** an agent whose PR goes through the gate's test step
- **I want to** have `just test` run every check it ran before, in a fraction of the time
- **so that** a loaded Mac doesn't push the run past the step's limit, and I hear the result sooner

#### Acceptance Criteria:
- **Scenario:** The checks run side by side
- **Given:** the host rung's checks and ContextCore's tests
- **When:** I run `just test`
- **Then:** each runs in a host slot of its own, so with every agent's checks together no more run than the Mac has host slots (one that takes a slot itself runs in the one it holds). The slowest checks from the last run go to the front of the queue. Every check runs, and its full output and duration print together when it ends.

---

### User Story 1941:

- **Summary:** When a check fails, `just test` still runs the rest and names the failures last
- **Status:** implemented in [2068e67f](https://github.com/idvorkin/context-grabber/commit/2068e67f). Verified on the host by `scripts/native/test-host-checks.sh` (part of `just test`).
- **Issues:** bead `context-grabber-f36q` (split from story 1940)

#### Use Case:
- **As** an agent whose `just test` has a failing check
- **I want to** have every other check still run and the failures named at the end
- **so that** one failure doesn't hide another, and I find what failed without scrolling

#### Acceptance Criteria:
- **Scenario:** A check fails
- **Given:** one check fails among the others
- **When:** `just test` ends
- **Then:** every other check still ran, the run fails, and its last lines name each failed check

---

### User Story 1942:

- **Summary:** Stopping `just test` stops the checks it started
- **Status:** implemented in [2068e67f](https://github.com/idvorkin/context-grabber/commit/2068e67f) and verified on the host by `scripts/native/test-host-checks.sh` (part of `just test`). [79260a53](https://github.com/idvorkin/context-grabber/commit/79260a53) extends cancellation and its regression check to descendants that ignore TERM.
- **Issues:** bead `context-grabber-f36q` (split from story 1940)

#### Use Case:
- **As** an agent or gate that stops `just test` partway
- **I want to** have the checks it started stop with it
- **so that** no check is left running, holding a host slot, after the run is gone

#### Acceptance Criteria:
- **Scenario:** The run is stopped
- **Given:** `just test` is stopped partway (the gate's time limit, or Ctrl-C)
- **When:** it is stopped
- **Then:** the checks it started and their descendants stop with it, including any that ignore the initial stop signal, while an independent run keeps going

---

### User Story 1943:

- **Summary:** The UI test wrapper goes on as soon as a stopped xcodebuild ends
- **Status:** implemented in [2068e67f](https://github.com/idvorkin/context-grabber/commit/2068e67f). Verified on the host by `scripts/native/test-xcodebuild-log.sh` (part of `just test`), which reported the same 96 passing checks in 140 s, down from 274 s.
- **Issues:** bead `context-grabber-f36q` (split from story 1940)

#### Use Case:
- **As** an agent whose UI test run's xcodebuild the wrapper stops
- **I want to** have the wrapper go on the moment xcodebuild ends, not after a fixed wait
- **so that** the wrapper's runs, and its own check, don't wait out grace periods for nothing

#### Acceptance Criteria:
- **Scenario:** A stopped xcodebuild is let go as soon as it ends
- **Given:** a UI test run whose xcodebuild the wrapper stops (a hang after the suite closed, or a lock with a mic test still to come)
- **When:** the wrapper asks xcodebuild to stop
- **Then:** the wrapper goes on as soon as it detects that xcodebuild has exited, or forces it to stop when the grace period ends

---

### User Story 1951:

- **Summary:** `just test` runs only the host checks the branch's change needs, and says which and why
- **Status:** implemented on branch `native/selective-test-cbwk` (bead context-grabber-cbwk); verified on the host rung by `scripts/native/test-test-select.py` in `just test`: against the real justfile, a story edit runs the three story checks with no lint, ContextCore or app code runs lint, ContextCore's tests, the iOS cross-build and the story checks, scripts, the justfile, the gate's config, the project spec and an unmapped path run everything naming the file, `--full` and `TEST_SELECT=full` run everything, and every check the map names is on the host-check list; in a throwaway repository, a commit, an unstaged edit, an untracked file and both names of a rename are the change, main itself and a missing origin/main run everything, lint runs before the chosen checks, and a failure in either fails the run
- **Issues:** bead context-grabber-cbwk (Igor, 2026-12-13: `just test` ran all 52 checks, about 205 to 260 s, for a story line or a pin bump)
- **Spec:** [Selective `just test`](../superpowers/specs/2026-12-13-selective-just-test-design.md)

#### Use Case:
- **As Igor,** waiting on the pipeline's test step for a small change
- **I want to** have `just test` run only the host checks that change can affect, print which it chose and why, and run everything when it can't tell or I ask
- **so that** a story line doesn't wait on the build scripts' own checks, and nothing is skipped without a word

#### Acceptance Criteria:
- **Scenario:** A branch that changes only a story
- **Given:** the branch's only change against main is a story file
- **When:** `just test` runs
- **Then:** it runs the story checks and no lint, printing the file's rule, the checks it chose and the ones it left out; a change under scripts, the justfile, the gate's config or a path its map doesn't cover, main itself, or `just test --full` runs everything

### User Story 786:

- **Summary:** A lane's simulator copies can be made again from lane 1's, after lane 1 gains Health access or new data
- **Status:** implemented in 7ae00520; verified on the host by `scripts/native/test-build-lane.sh` (rung 1; no simulator run, the Mac's screen locked)
- **Issues:** #980 (found 2026-11-19 after #954: the lane copies were made before lane 1's *iPhone 17* had Health access, so every lane's Health check skipped, and `just native-sim-lanes` never replaces a copy that exists)

#### Use Case:
- **As Igor,** whose lane simulators were copied from lane 1's before it was granted Health access
- **I want to** have every lane's copies thrown away and copied again from lane 1's with one command
- **so that** every lane runs with lane 1's Health access and data, without deleting simulators by hand under each lane's lock

#### Acceptance Criteria:
- **Scenario:** Refreshing the copies
- **Given:** four lanes, each of lanes 2–4 with copies of lane 1's iPhone and iPad, and no job running
- **When:** I run `just native-sim-lanes refresh`
- **Then:** lane by lane, holding that lane's lock and lane 1's, each lane's iPhone and iPad copies are deleted and copied again from lane 1's, and it says which lanes it refreshed

---

### User Story 787:

- **Summary:** Refreshing the lane copies skips a busy lane instead of pulling its simulator from under its job
- **Status:** implemented in 7ae00520; verified on the host by `scripts/native/test-build-lane.sh` (rung 1; no simulator run, the Mac's screen locked)
- **Issues:** #980; split from story 786

#### Use Case:
- **As Igor,** refreshing the lane copies while other agents run simulator jobs
- **I want to** have a lane in use left alone and named, and a copy never replaced by a blank simulator
- **so that** no agent's run loses its simulator, and I know which lanes to refresh again

#### Acceptance Criteria:
- **Scenario:** A busy lane, or a busy lane 1
- **Given:** lane 3 is running a job, or lane 1 stays busy past the wait (`BUILD_LANE_REFRESH_WAIT`, default none)
- **When:** I run `just native-sim-lanes refresh`
- **Then:** lane 3's copies are left as they are (with a busy lane 1, every lane's are), the other lanes are refreshed, it names each lane it skipped, and it exits 75

---

### User Story 788:

- **Summary:** A report of every lane's simulator copies, which exist and which are missing
- **Status:** implemented in 7ae00520; verified on the host by `scripts/native/test-build-lane.sh` (rung 1; no simulator run, the Mac's screen locked)
- **Issues:** #980

#### Use Case:
- **As Igor,** or an agent, about to refresh the lane copies or wondering why a lane's Health check skipped
- **I want to** see each lane's iPhone and iPad copy, with its simulator id and whether it is booted, or that it is missing
- **so that** I can tell what a refresh would replace, without changing anything

#### Acceptance Criteria:
- **Scenario:** The report
- **Given:** four lanes, lane 2 with both copies and lane 4 with none
- **When:** I run `just native-sim-lanes list`
- **Then:** it prints one line per lane and device (lane 1's named simulators first), lane 2's with their ids and states, lane 4's as missing, and no simulator is made, deleted, shut down or booted

---

### User Story 789:

- **Summary:** A story ID used twice, or outside its journey's range, fails the host rung by name
- **Status:** implemented on branch `native/story-id-check-993`; verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`: hand-written story trees (a duplicate in one file and across two, an ID outside its journey, overlapping ranges, an unlisted file, a missing one, a heading in another form, an unreadable IDs column) each fail with exactly the expected lines, a clean tree passes, and docs/stories passes once the duplicates on main (480–482 in the home screen journey, 980 in the whiteboard's) were renumbered and the journey table brought up to the IDs in use. The Linux lane's 1620–1639 (bead context-grabber-py4h): implemented in a2c281b8 on branch `chore/story-ids-linux-range-py4h`, verified on the host rung by `scripts/native/test-story-ids.sh`: a story numbered 1620 in a journey that doesn't hold it passes the check. The Linux lane's range is gone with the shared ledger (bead context-grabber-py4h, d30f74d1): 1620–1639 are Building and testing's, and a story there outside its journey's IDs fails like any other
- **Issues:** [#993](https://github.com/idvorkin/context-grabber/issues/993) (parallel PRs on 2026-11-19 collided on story IDs four times, each caught only by a reviewer or by luck; 480–482 and 980 were already duplicated on main), bead context-grabber-py4h (the Linux lane numbers its stories 1620–1639 without a row in the journey table until py4h's shared ledger lands)

#### Use Case:
- **As Igor,** with several agents adding stories at once
- **I want to** have the host rung fail on a story ID that is taken twice or sits outside its journey's ranges
- **so that** two stories never share an ID, and a collision costs a renumber before merge rather than a reviewer's luck

#### Acceptance Criteria:
- **Scenario:** A story takes an ID that is already used, or that its journey doesn't hold
- **Given:** the stories and the journey table with each journey's IDs, where no two journeys hold the same ID
- **When:** the host rung runs (on the Mac or the Linux box)
- **Then:** it fails naming each ID used twice with both places, each ID outside its journey's IDs, any two journeys whose IDs overlap, and any story file or heading it can't check; with none of these it passes

---

### User Story 791:

- **Summary:** A new story's ID is reserved, never picked from the branch alone
- **Status:** implemented in f50b4ddc, c195bb52 on branch `native/story-id-reserve` (bead context-grabber-jg3w); Mac build passes (rung 1.5); verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`, against a fake gh and a fake main: an ID on the branch, on main, added by an open PR or reserved earlier is skipped; six reservations held open at once inside the ledger's lock get six different IDs, and a journey is found by a word from its row. This story's own ID, and 792 to 794, came from the command. A full journey's message (bead context-grabber-0e04): implemented in be441483 on branch `native/story-ids-range-0e04`, verified on the host rung by `scripts/native/test-story-ids.sh`: a full journey hands out nothing and its message names the journey, the next unused block (above every row's IDs on the branch and on main, and every ID on main, in an open PR or reserved) and every journey's free IDs; the whiteboard took 1160–1499. The pipeline's review and document steps and the agent instructions (bead context-grabber-1vvb): on branch `native/story-ids-pipeline-1vvb`, their instructions say a story they add or split off takes its ID from reserve and that none of them adds a journey's block by hand; docs and config only, checked by reading the merged instructions (no host test reads them). A too-large open PR (bead context-grabber-1338): implemented in e68a6a2e on branch `fix/story-ids-big-pr-1338`, verified on the host rung by `scripts/native/test-story-ids.sh`: the story-file patches from a too-large PR's file list, and the headings in a story file that has no patch, take their IDs; a PR that can be read neither way, or whose file list comes up short of its changed files, is named in a warning and the reservation still hands out IDs. The Linux lane's 1620–1639 (bead context-grabber-py4h): implemented in a2c281b8 on branch `chore/story-ids-linux-range-py4h`, verified on the host rung by `scripts/native/test-story-ids.sh`: reserve steps over 1620–1639 in a journey whose IDs run through them, never hands one out however many are asked for, and a full journey's next unused block skips 1600–1699 for 1700–1799. The shared ledger (bead context-grabber-py4h): implemented in d30f74d1 on branch `chore/shared-story-ledger-py4h`, verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`, with a bare repository as the shared remote and two repositories as two machines: three reservations at once on each of two machines get six different IDs and the ledger holds all six, a reservation one machine made is skipped by the other's, the remote is picked by its idvorkin/context-grabber URL when origin is a fork, and 1620–1639 are handed out like any other IDs; one real reservation (1514) pushed refs/story-ids/ledger to GitHub; the next block of a thousand (bead context-grabber-k5y1): implemented in 946c381d, verified on the host rung by `scripts/native/test-story-ids.sh`: a full journey's message names the next thousand above every journey's IDs (1000–1999 over small rows, 2000–2999 over an open PR's 1250, 4000–4999 over main's 3000–3999, 5000–5999 over a 4000–4999 row); with the old message those four checks fail
- **Issues:** bead context-grabber-1338 (gh refuses a very large PR's whole diff, and that one failure failed every reservation), bead context-grabber-jg3w (parallel PRs each took "the next free ID" from their own branch; each passed story 789's check alone, and main took duplicates four times on 2026-11-22: 955, 1101, 1155, 1113–1115), bead context-grabber-0e04 (the whiteboard ran out of IDs on 2026-11-22; agents went back to picking by hand), bead context-grabber-1vvb (the pipeline's review step picked IDs itself twice on 2026-11-22: #1274 added block 1600–1619 and used 1600–1602, #1276 used 232), bead context-grabber-py4h (the Linux lane numbers its stories 1620–1639 until py4h's shared ledger lands), bead context-grabber-k5y1 (the full-journey message still suggested a block of a hundred after Igor set blocks of a thousand)
- **Spec:** [Story ID reservations](../superpowers/specs/2026-11-22-story-id-reservations-design.md)

#### Use Case:
- **As Igor,** with several agents adding stories at once, on this Mac and others
- **I want to** have each new story's ID handed out by one command that looks at main, every open PR and every agent's reservations, on any machine
- **so that** two branches stop taking the same "next free ID" and colliding once both merge

#### Acceptance Criteria:
- **Scenario:** Two agents reserve IDs in the same journey
- **Given:** main, the branch's own stories, the story headings open PRs add, and IDs any agent on any machine reserved in the last day
- **When:** each runs `scripts/native/story-ids.py reserve <journey> [n]`, at the same moment, on this Mac or one on this Mac and one on the Linux lane
- **Then:** each gets the lowest free IDs of that journey's ranges, one per line, none of them taken by any of those or by the other

- **Scenario:** A journey runs out of IDs (bead context-grabber-0e04)
- **Given:** a journey whose IDs column has fewer free IDs than asked for
- **When:** an agent reserves IDs in it
- **Then:** no ID is handed out, and the message names the journey as its row does, its IDs, the next unused block of a thousand IDs, starting at the next thousand above every journey's IDs (on the branch and on main) and every ID taken on main, in an open PR or reserved (6000–6999 above a highest ID of 5999), to add to the end of its row, and how many free IDs every journey has left

- **Scenario:** An open PR too large for GitHub to show whole (bead context-grabber-1338)
- **Given:** an open PR whose whole diff GitHub refuses
- **When:** an agent reserves IDs
- **Then:** the IDs that PR's stories add are still skipped, read from its story files' changes (or, for a story file too large to show, every story in that file on the PR), and if the PR can't be read either way (or GitHub's list of its files comes up short) the reservation still hands out IDs and its message names that PR as unread

---

### User Story 792:

- **Summary:** A reservation lapses after a day, or once its story is on main
- **Status:** implemented in f50b4ddc, c195bb52 on branch `native/story-id-reserve` (bead context-grabber-jg3w); Mac build passes (rung 1.5); verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`: a reservation two days old is handed out again, one whose ID reached main is dropped from the ledger, a live one is kept. The shared ledger (bead context-grabber-py4h): implemented in d30f74d1 on branch `chore/shared-story-ledger-py4h`, verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`, with a bare repository as the shared remote and two repositories as two machines: a reservation two days old is handed out again and one whose ID reached main leaves the shared ledger
- **Issues:** bead context-grabber-jg3w
- **Spec:** [Story ID reservations](../superpowers/specs/2026-11-22-story-id-reservations-design.md)

#### Use Case:
- **As Igor,** with agents that sometimes abandon a branch
- **I want to** have an unused reservation give its ID back on its own
- **so that** a journey's range doesn't fill with IDs no story will ever use

#### Acceptance Criteria:
- **Scenario:** An old reservation
- **Given:** the shared ledger holds one reservation made over 24 hours ago and another whose story has merged
- **When:** the next reservation runs
- **Then:** neither holds its ID any longer: the first ID can be handed out again, and the second is taken because main has it; both leave the ledger

---

### User Story 793:

- **Summary:** Right before merging, the story IDs are checked on the branch merged with main as it is now
- **Status:** implemented in f50b4ddc, c195bb52 on branch `native/story-id-reserve` (bead context-grabber-jg3w); Mac build passes (rung 1.5); verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`, on a throwaway repository: a branch that passes alone but adds an ID main took since fails naming both places, a branch with a free ID passes, a branch that conflicts with main fails; the detached HEAD in 871158a8 (bead context-grabber-9g0j), verified on the host rung by the same script: a detached HEAD the one pushed branch points at is judged as that branch and passes, and one no pushed branch points at fails naming `just pre-merge <branch>`
- **Issues:** bead context-grabber-jg3w, bead context-grabber-9g0j
- **Spec:** [Story ID reservations](../superpowers/specs/2026-11-22-story-id-reservations-design.md)

#### Use Case:
- **As Igor,** with PRs merging while others wait at the end of the pipeline
- **I want to** have the agent check the story IDs against main once more, right before it merges
- **so that** a collision another merge made in the meantime is caught on the branch, not on main

#### Acceptance Criteria:
- **Scenario:** Main gained a story with the same ID since the branch was checked
- **Given:** the branch's PR has passed the pipeline, and main has since merged another PR that added a story with one of its IDs
- **When:** the agent runs `just pre-merge` immediately before `gh pr merge`
- **Then:** it fails naming the ID and both places, judging the branch as pushed (the pipeline's own commits included, even when the checkout is behind them) merged with main, without touching the checkout; from a detached HEAD it judges the one pushed branch at that commit, and when no pushed branch is there it fails naming the branch to pass instead of letting the merge go ahead

---

### User Story 794:

- **Summary:** A reservation that can't see everything hands out nothing
- **Status:** implemented in f50b4ddc, c195bb52 on branch `native/story-id-reserve` (bead context-grabber-jg3w); Mac build passes (rung 1.5); verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`: with the fake gh failing to list the open PRs it prints no ID, exits 1 and leaves the ledger unwritten; a word that names two journeys and a journey with too few free IDs fail the same way, the last naming the next unused block to add (story 791; be441483, dbb7d43b on branch `native/story-ids-range-0e04`, bead context-grabber-0e04). The shared ledger (bead context-grabber-py4h): implemented in d30f74d1 on branch `chore/shared-story-ledger-py4h`, verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`, with a bare repository as the shared remote and two repositories as two machines: with the shared ledger unreachable it prints no ID and names the shared ledger; with no remote at idvorkin/context-grabber it names the remote to add
- **Issues:** bead context-grabber-jg3w
- **Spec:** [Story ID reservations](../superpowers/specs/2026-11-22-story-id-reservations-design.md)

#### Use Case:
- **As Igor,** with agents that reserve IDs from flaky networks
- **I want to** have a reservation fail rather than guess when it can't read main, the open PRs or the shared ledger
- **so that** an ID chosen blind, the bug reservations exist to stop, is never handed out

#### Acceptance Criteria:
- **Scenario:** The open PRs can't be listed
- **Given:** gh can't reach GitHub, main can't be fetched, or the shared ledger can't be read or written
- **When:** an agent runs the reserve command
- **Then:** it prints no ID, says what it couldn't read, exits non-zero and reserves nothing; it fails the same way when the journey word names more than one journey or the journey has no free ID left, which names the next unused block to add to its row (story 791)

---

### User Story 1515:

- **Summary:** The pipeline won't push a story ID another open PR holds
- **Status:** implemented in babe86bc on branch `chore/story-ids-claimed-6p52` (bead context-grabber-6p52); verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`, against a fake gh and a throwaway repository: a new ID no open PR adds passes, one another open PR adds fails naming the ID, the PR and its branch, one whose only other PR shares a commit subject with the branch passes, and with the open PRs unlisted it fails; run once against GitHub from this branch it passed (1515, 3 open PRs). The gate runs it as its lint command once this config is on main
- **Issues:** bead context-grabber-6p52 (on 2026-11-24 the pipeline's review and document steps picked story IDs themselves three times despite the instruction to reserve: 1609/1610, and 1292/1293 twice, the last two colliding with another open PR and failing every lane's pre-merge until main was renumbered in #1408)
- **Spec:** [Story ID reservations](../superpowers/specs/2026-11-22-story-id-reservations-design.md)

#### Use Case:
- **As Igor,** with the pipeline's own steps adding and splitting stories on many branches at once
- **I want to** have the pipeline refuse to push a story ID that another open PR already adds
- **so that** a hand-picked ID is caught on its branch, not on main where it blocks every merge

#### Acceptance Criteria:
- **Scenario:** The review step splits a story and takes an ID another open PR adds
- **Given:** an open PR on another branch adds story N, and this branch's commits over main add story N too
- **When:** the pipeline's lint step runs the story ID claim check
- **Then:** it fails naming N, that PR and its branch, and says to take a new ID from `story-ids.py reserve` and renumber; it passes when the only open PR adding N is this branch's own, found by a shared commit subject even after a rebase, and fails rather than guess when it can't fetch main or list the open PRs

### User Story 1944:

- **Summary:** A change that is only documents or a version bump gets one review round, held only by errors
- **Status:** implemented in [00ff3b76c](https://github.com/idvorkin/context-grabber/commit/00ff3b76c) on branch `native/pipeline-speed-l722` (bead context-grabber-l722): the review's instructions for documents and the app's package pins, and the driver rule in AGENTS.md; configuration and instructions only, checked by reading the merged instructions (no host test reads them). The first small run after it merged is the measurement
- **Issues:** bead context-grabber-l722 (Igor, 2026-12-13: a pin bump with its story line took three review rounds, 1,002 s, on 2026-12-13; 38 of 134 findings in 60 runs were raised in round 2 or later about the fix itself)
- **Spec:** [Pipeline speedups](../superpowers/specs/2026-12-13-pipeline-speedups-design.md)

#### Use Case:
- **As Igor,** waiting on a PR that only changes words or moves a package to its next version
- **I want to** have its review raise only what is wrong, fixed in one turn, with the rest filed for later
- **so that** a story line or a pin bump reaches main in minutes, not after three rounds of rewording

#### Acceptance Criteria:
- **Scenario:** A pin bump and its story line are reviewed
- **Given:** every file the branch changes is a Markdown document, or the app's project spec with only a package's version line changed
- **When:** the pipeline's review raises one error and two warnings in round 1
- **Then:** the error is fixed in one fix turn, the warnings and anything round 2 raises become beads, and the review is approved without a third pass

### User Story 1945:

- **Summary:** The test step answers "go" when `just test` and the build turn have shown all the host can
- **Status:** implemented in [00ff3b76c](https://github.com/idvorkin/context-grabber/commit/00ff3b76c) on branch `native/pipeline-speed-l722` (bead context-grabber-l722): the test step's instructions; configuration only, checked by reading the merged instructions (no host test reads them). The first small run after it merged is the measurement
- **Issues:** bead context-grabber-l722 (2026-12-13: a pin bump's test turn spent 330 s after `just test` and came back "inconclusive", which needed an approved exception, though the build turn had already run the host checks, the Mac build and the UI test class)
- **Spec:** [Pipeline speedups](../superpowers/specs/2026-12-13-pipeline-speedups-design.md)

#### Use Case:
- **As Igor,** whose build turn already verifies a change live before the pipeline runs
- **I want to** have the test step stop after `just test` when there's nothing more the host can show, and say what is left for the simulator or the phone
- **so that** a run doesn't spend minutes on a turn that can only end "inconclusive" and park for an exception

#### Acceptance Criteria:
- **Scenario:** A documents-only change passes `just test`
- **Given:** `just test` passed in the run, and the change has no code the host tests can exercise, or the run's intent records the build turn's simulator or phone evidence, naming the commit it ran on, with no app or core code changed since
- **When:** the test step's turn runs
- **Then:** it runs nothing more, returns "go", says which checks the build turn already ran, and lists only what is still outstanding as "to verify live", naming the simulator or the phone that can show it; a docs-only change lists reading the rendered document

- **Scenario:** `just test` failed
- **Given:** the gate's `just test` failed in the run
- **When:** the test step's turn runs
- **Then:** it returns "no-go"

### User Story 1946:

- **Summary:** No review runs a third fix round
- **Status:** implemented in [00ff3b76c](https://github.com/idvorkin/context-grabber/commit/00ff3b76c) on branch `native/pipeline-speed-l722` (bead context-grabber-l722): the driver rule in AGENTS.md, and the gate's own fix-round limit set to two, which the installed no-mistakes (1.106.1) ignores until it is updated to 1.109 or later (that limit stops the run for a decision rather than approving, so the driver still files and approves). Checked by reading the merged rule and configuration
- **Issues:** bead context-grabber-l722 (Igor, 2026-12-13; 7 of 60 runs took three review rounds and 2 took four or more)
- **Spec:** [Pipeline speedups](../superpowers/specs/2026-12-13-pipeline-speedups-design.md)

#### Use Case:
- **As Igor,** with lanes driving many PRs through the pipeline at once
- **I want to** have every review end by its third pass, with whatever that pass raises filed as beads
- **so that** a review never loops on findings about its own fixes

#### Acceptance Criteria:
- **Scenario:** The third pass still has findings
- **Given:** a review has had two fix rounds
- **When:** round 3 raises an error and a warning
- **Then:** both are filed as beads naming the run, and the review is approved without another fix; a fix the gate refused for touching a protected file still stops for Igor's decision

---

### User Story 796:

- **Summary:** A journey's stories can live in several files, and every ID is still checked once and in range
- **Status:** implemented on branch `native/whiteboard-stories-split-9yxo` (bead context-grabber-9yxo), where the whiteboard's 8,400-line story file became nine files by feature area with no story changed; verified on the host rung by `scripts/native/test-story-ids.sh` in `just test`: a two-file journey passes, and an ID used in two of its files, an ID outside its ranges in its second file, a part the row doesn't link, a linked part that is missing and a file linked by two journeys each fail with exactly the expected lines; docs/stories passes with the whiteboard split
- **Issues:** bead context-grabber-9yxo (parallel PRs kept colliding in the one whiteboard story file)

#### Use Case:
- **As Igor,** with several agents adding whiteboard stories at once
- **I want to** have a big journey's stories split into files by feature area, still under one row of the journey table
- **so that** parallel PRs stop colliding in one file, while two stories still never share an ID

#### Acceptance Criteria:
- **Scenario:** A journey's row links several files
- **Given:** the journey table, where one journey's row links each of its files and gives one IDs column
- **When:** the host rung runs
- **Then:** every story in any of those files is checked against that journey's IDs and against every other story's ID, and a story file no row links, a linked file that is missing, or a file two rows link fails by name

---

### User Story 980:

- **Summary:** One booted simulator per build lane, left booted between runs
- **Status:** implemented in f63a8e0, d1e8e18; verified on the host by the ladder's map self-test (265 checks: the phone and the iPad booted with `bootstatus -b`, nothing shut down at the end) and on the simulator 2026-11-17 (rung 2, `--changed` WhiteboardTurnUITests and GymTimerUITests, twice in a row): the old scripts booted 3 times each run (236 s, 273 s), these 2 then 1 (240 s, 178 s); the second run found the iPad booted and used it with no boot (CoreSimulator.log, boots inside each rung's own window). Per lane (#954): implemented in 33c2bb47; verified on the host by `scripts/native/test-build-lane.sh` (a busy lane's simulator left booted, the lane's other device and a simulator of no lane shut down, an idle lane's shut down only past the lane count, one lane shutting every other down as before); a simulator of no lane is another app's and left booted since story 1934 (bead `context-grabber-si98`): implemented in 6b5ae9d8, verified on the host by `scripts/native/test-build-lane.sh`
- **Issues:** the boot-less brief of 2026-11-15 (Igor: "sure do it"); 31 boots on 2026-11-14, and the disk full of wallpaper snapshots on 2026-11-17; #954 (Igor, 2026-11-19, on the 48 GB M5 Pro: "we can run 4 builds at once on this machine")

#### Use Case:
- **As Igor,** running simulator checks many times a day, from several agents at once on a Mac with the memory for it
- **I want to** have the simulator a run used left booted for that lane's next run, and no more booted than the Mac has build lanes
- **so that** each run doesn't pay a boot's 300 MB of wallpaper snapshots that are never removed, its heat and its wait, and booted simulators never starve each other or get shut down under another job

#### Acceptance Criteria:
- **Scenario:** Two runs on one device
- **Given:** a simulator run that just passed or failed on the iPhone simulator of its lane
- **When:** the next run in that lane needs the iPhone simulator too
- **Then:** it finds it booted and uses it without a boot, and the simulator log shows no new boot

- **Scenario:** Another lane is busy
- **Given:** a Mac with four build lanes, and a job in lane 1 running its tests on the iPhone simulator
- **When:** a job in lane 2 boots its own iPhone simulator (*iPhone 17 lane 2*)
- **Then:** lane 1's simulator stays booted and its tests run on; lane 2's iPad, if booted, is shut down first, and a simulator that belongs to no lane is another app's and is left booted (story 1934)

- **Scenario:** More booted than there are lanes
- **Given:** a Mac with two build lanes, lane 2's job about to boot, and lane 1 idle with its simulator still booted from its last run, plus lane 3's from when the Mac had more lanes
- **When:** lane 2 boots its simulator
- **Then:** idle simulators are shut down until no more than two are booted, its own included, and a busy lane's never is

- **Scenario:** A one-lane Mac
- **Given:** a 16 GB Mac, or `BUILD_LANES=1`
- **When:** a job boots its simulator
- **Then:** every other booted simulator of this app is shut down first, as before lanes; another app's is left booted (story 1934)

---

### User Story 981:

- **Summary:** A climb on both the iPhone and the iPad switches device at most once
- **Status:** implemented in f63a8e0, d1e8e18; verified on the host by the ladder's map self-test (none booted: the phone, then the iPad; the iPad booted: the iPad, then the phone, the iPad shut first). verified on the simulator 2026-11-17: a second climb started on the iPad the first left booted (`rung 2 iPad simulator: 0 s`), then switched once to the iPhone

#### Use Case:
- **As Igor,** waiting on a whiteboard change, which runs its drawing classes on the iPad and the smoke on the iPhone
- **I want to** have the ladder run all of one device's steps, then all of the other's, starting with the one already booted
- **so that** a climb costs one boot at most, and a second climb right after costs no more than the first

#### Acceptance Criteria:
- **Scenario:** The iPad left booted by the last climb
- **Given:** the iPad simulator is booted and a branch that changes the whiteboard and the Gym Timer
- **When:** I run `just test-ladder`
- **Then:** the whiteboard's classes run first on the iPad as it is, then the iPad is shut down and the iPhone booted once for the timer's classes and the smoke, and the iPhone is left booted

---

### User Story 982:

- **Summary:** The whiteboard's ⌘V test runs on a simulator that is already up
- **Status:** not implemented. The ladder still fresh-boots the iPad when `WhiteboardPasteUITests` runs, and only then, and `test-whiteboard-ui.sh` still reboots once per suite run. The one experiment (the ⌘V test three times on one boot, 2026-11-17) failed before any key was pressed, on a tap, at load 300 on a stalled screen, so it says nothing about keys yet

#### Use Case:
- **As Igor,** running the whiteboard's paste tests again and again
- **I want to** have ⌘V and ⌘Z reach the app on a simulator that earlier runs used
- **so that** the whiteboard suite doesn't reboot the iPad on every run to get its keys through

#### Acceptance Criteria:
- **Scenario:** The keys test, twice on one boot
- **Given:** the iPad simulator booted, with the keys test already run on it
- **When:** the whiteboard suite or the ladder runs `WhiteboardPasteUITests` again
- **Then:** ⌘V pastes and ⌘Z takes it back, with no reboot in between

---

### User Story 983:

- **Summary:** A hot Mac gets its simulator shut down at the end of a run
- **Status:** implemented in f63a8e0, 1390e3d; verified on the host by the ladder's map self-test (a thermal warning from `pmset` shuts the simulator down and says why; a warning level back at 0 leaves it booted). The heat watch's own messages are not read: they live off the repo
- **Issues:** Larry's heat stop of 2026-11-17 (heavy thermal at load 84 during a ladder run)

#### Use Case:
- **As Igor,** whose Air throttles when it runs hot
- **I want to** have the ladder shut its simulator down rather than leave it booted when the Mac is hot
- **so that** a simulator left up for the next run never adds to the heat that stopped this one

#### Acceptance Criteria:
- **Scenario:** A run ends on a hot Mac
- **Given:** macOS reports a thermal or performance warning level above 0 (a level back at 0 after an earlier warning is cool; the load alone doesn't count: on this Mac it counts hung processes, and shut a cool run's simulator down at load 71 on 2026-11-17)
- **When:** the ladder's simulator rung ends, pass or fail
- **Then:** it shuts its simulator down and prints why; on a cool Mac it leaves it booted

---

### User Story 984:

- **Summary:** The wallpaper snapshots of every shut-down simulator are pruned before a boot
- **Status:** implemented in c2067b7 (through machine-doctor, which skipped every time: its `sims` command was never merged); our own prune in 9ae4b49, 0230c40; verified on the host by the ladder's map self-test (the prune runs before the boot and clears both shut-down simulators' snapshots) and on the simulator rung, 2026-11-18 (GymTimerUITests: the boot cleared the iPhone 17 and iPad snapshots, 910 MB, while both were shut down)
- **Issues:** health-04, 2026-11-17: 3.5 GB of snapshots on the iPad simulator since the morning, the disk twice under 10 GB free

#### Use Case:
- **As Igor,** whose Air's disk fills with wallpaper snapshots no one evicts
- **I want to** have them deleted on the shut-down simulators before a boot
- **so that** the boots can't push the disk under the line that stops every build, and no one has to clear it by hand

#### Acceptance Criteria:
- **Scenario:** A boot
- **Given:** the target simulator is shut down
- **When:** a run boots it
- **Then:** the wallpaper snapshots of every shut-down simulator, the target among them, are deleted first, whatever the free disk, then the simulator boots

---

### User Story 985:

- **Summary:** No more simulators booted than the Mac has build lanes (one on a 16 GB Mac)
- **Status:** implemented in f63a8e0; verified on the host by the ladder's map self-test (the iPad booted: it is shut down before the phone boots). Per lane (#954): implemented in 33c2bb47; verified on the host by `scripts/native/test-build-lane.sh`
- **Issues:** split from story 980; #954

#### Use Case:
- **As Igor,** on a 16 GB Air where one booted simulator takes about 10 GB, or a 48 GB Mac with room for four
- **I want to** have any simulator past the Mac's lane count shut down before a run's own device boots, never one a busy lane is using
- **so that** booted simulators never starve each other, and no job loses its simulator mid-run

#### Acceptance Criteria:
- **Scenario:** Another simulator is up, on a one-lane Mac
- **Given:** a Mac with one build lane, and a different simulator booted by any earlier run
- **When:** a run needs its own device
- **Then:** the other is shut down before its device boots, so only one is ever booted

- **Scenario:** Another lane's simulator is up
- **Given:** a Mac with four build lanes and another lane's simulator booted
- **When:** a run needs its own device
- **Then:** the other lane's simulator is left booted, busy or idle, while no more than four are booted with this run's

---

### User Story 986:

- **Summary:** A simulator already booted is used as it is, with no prune and no boot
- **Status:** implemented in c2067b7; verified on the host by the ladder's map self-test (the device boots with `bootstatus -b`, which returns at once when it is up)
- **Issues:** split from story 984

#### Use Case:
- **As Igor,** running checks one after another on the same device
- **I want to** have a run that finds its simulator booted skip the snapshot prune and the boot
- **so that** a run on a booted simulator costs no extra wait

#### Acceptance Criteria:
- **Scenario:** The target is already booted
- **Given:** the target simulator is booted
- **When:** a run uses it
- **Then:** nothing is pruned and nothing boots

---

### User Story 987:

- **Summary:** The wallpaper snapshots of every shut-down simulator are pruned when a simulator run ends
- **Status:** implemented in 9ae4b49, 0230c40; verified on the host by the ladder's map self-test (the rung prunes again after its last boot) and on the simulator rung, 2026-11-18 (GymTimerUITests: the teardowns ran and found nothing more after the boot's prune; the iPhone left booted kept its own)
- **Issues:** split from story 984; Igor, 2026-11-18: "can we do that cleanup as part of test tear down since it's in sim"

#### Use Case:
- **As Igor,** whose Air's disk fills with wallpaper snapshots no one evicts
- **I want to** have them deleted on the shut-down simulators when a simulator run ends
- **so that** the snapshots a run's boots left behind are gone before the next build needs the disk

#### Acceptance Criteria:
- **Scenario:** A simulator run ends
- **Given:** the ladder's simulator rung, the whiteboard suite or the smoke is running
- **When:** it tears down, pass or fail
- **Then:** the wallpaper snapshots of every shut-down simulator are deleted; the simulator left booted keeps its own

---

### User Story 988:

- **Summary:** A booted simulator's wallpaper snapshots are never pruned
- **Status:** implemented in 9ae4b49; verified on the host by the ladder's map self-test (a booted one's snapshots stay; one booted between the look and the delete stays, and goes once it is shut down again)
- **Issues:** split from story 984

#### Use Case:
- **As Igor,** whose simulators PosterBoard holds open while they run
- **I want to** have the prune leave a booted simulator's snapshots alone, even one that booted after the prune looked
- **so that** a prune never pulls files out from under a running simulator

#### Acceptance Criteria:
- **Scenario:** A booted simulator
- **Given:** a simulator is booted, even one that booted after the prune looked
- **When:** the prune runs
- **Then:** its snapshots are left alone

---

### User Story 989:

- **Summary:** The prune says what it did in one line and never fails a boot or a run
- **Status:** implemented in 9ae4b49; verified on the host by the ladder's map self-test (one line with the simulators and the MB; one line when there is nothing; a failing `simctl` is a line and exit 0)
- **Issues:** split from story 984

#### Use Case:
- **As Igor,** reading a run's output
- **I want to** see one line naming the simulators cleared and the MB freed, and have a failed prune ignored
- **so that** housekeeping never hides a test result or stops a run

#### Acceptance Criteria:
- **Scenario:** What the prune says
- **Given:** any prune, including one whose `simctl` fails
- **When:** it finishes
- **Then:** one line names the simulators cleared and the MB freed (or says there was nothing), and it exits 0 so the boot or the run goes on

---

### User Story 1010:

- **Summary:** The smoke judges the Gym Timer's workout only once its last line has landed, and says which way a short one went
- **Status:** implemented in 20d11016; verified on the host rung (`just test`) and the simulator rung (`SMOKE_ONLY=timer just native-test-sim`, iPhone, 2026-11-19: all passed, the log read 18253 ms into the launch against the last `timer_` line, the finish's `timer_session inactive`, at 17839 ms)
- **Issues:** [#389](https://github.com/idvorkin/context-grabber/issues/389) (a workout seen ending early: 3 of 4 duck windows, no Live Activity end; the run could not say whether the workout stopped or the smoke read too soon)

#### Use Case:
- **As Igor,** reading a simulator smoke run that failed the timer's checks
- **I want to** have the smoke wait for the workout's last lines before it judges, and say how long after the last one it read the log
- **so that** a slow simulator never fails a good workout, and a failure says whether the workout stopped early or the smoke read too soon

#### Acceptance Criteria:
- **Scenario:** The smoke's timer run
- **Given:** the smoke starts its short Gym Timer workout
- **When:** the workout finishes
- **Then:** the smoke judges the log only after the finish's letting go of the audio and the Live Activity's end (or its one *unavailable* line) have been logged, waiting a bounded time for each, and prints how long after the workout's last `timer_` line it read the log
- **And:** a line that never comes is a failure naming what was missing and the last `timer_` line the workout did log, with its second into the workout, so a stopped workout reads differently from a slow one

---

### User Story 1011:

- **Summary:** One command sends the current commit to TestFlight, beside the cable install
- **Status:** implemented in 1b6d88dc and e38dd576; the archive and App Store export verified on the Mac (`just testflight --export-only`, 2026-11-20: 2.0.0 (2305) from 53f4dd93, the app, widgets and share extension signed Apple Distribution with App Store profiles); the upload and the TestFlight install wait for Igor's key and app record (docs/TESTING.md "TestFlight")
- **Issues:** [#1012](https://github.com/idvorkin/context-grabber/issues/1012)

#### Use Case:
- **As Igor,** away from the Mac or with the phone not on its cable
- **I want to** send a commit to TestFlight with one command and install it from the TestFlight app
- **so that** a build reaches my phone without a cable, while the cable install stays for everyday work ([spec](../superpowers/specs/2026-11-20-testflight-lane-design.md))

#### Acceptance Criteria:
- **Scenario:** Shipping a clean commit
- **Given:** a clean checkout and the App Store Connect key set up in the environment or the ignored local file
- **When:** Igor runs `just testflight`
- **Then:** the app is archived in its release build with the commit stamped in, signed as a package for App Store distribution, and uploaded, with version 2.0.0 and the commit count as its build number
- **And:** the lane ends by naming the version, the build number and the commit, and installed from TestFlight the build names that commit in its session log's first line

---

### User Story 1903:

- **Summary:** Every build says the same build number and commit as the builds page
- **Status:** implemented in [957df483](https://github.com/idvorkin/context-grabber/commit/957df483), [05cca812](https://github.com/idvorkin/context-grabber/commit/05cca812); verified on the host rung (`scripts/native/test-stamp-build-number.sh`) and the Mac build
- **Issues:** [#1585](https://github.com/idvorkin/context-grabber/issues/1585)

#### Use Case:
- **As Igor,** comparing the app's About with the Cockpit's builds page
- **I want to** see the same "2.0.0 (4259)" and commit in both, with a number that only grows
- **so that** I can tell which build I'm running, and an over-the-air install of a newer build replaces a cable one
  ([spec](../superpowers/specs/2026-11-20-testflight-lane-design.md#the-build-number))

#### Acceptance Criteria:
- **Scenario:** A cable, network, Xcode, simulator or Mac build
- **Given:** no build number or commit passed in for the build
- **When:** the app and its extensions are built
- **Then:** each carries the number of commits up to the built commit as its build number, and the app names that commit
- **And:** About reads "2.0.0 (<that number>)" with that commit, as the builds page does, and the next commit's build has a larger number
- **And:** a build whose number was passed in (TestFlight, the over-the-air package) keeps it; a shallow clone keeps "1" and says why in the build log without failing the build

---

### User Story 1012:

- **Summary:** The TestFlight lane says what is missing before it spends a build
- **Status:** implemented in 1b6d88dc; verified on the Mac by hand (no key: exit 78 naming the three values; a dirty checkout: exit 65 naming the files; a key file inside the checkout refused), and on the host rung from the dry run (`scripts/native/test-testflight.sh`, ff17cac9)
- **Issues:** [#1012](https://github.com/idvorkin/context-grabber/issues/1012)

#### Use Case:
- **As Igor,** running the TestFlight lane before its one-time setup is done, or from a checkout with changes in it
- **I want to** have the lane stop at once, naming what is missing or changed
- **so that** a five-minute release build never ends in an upload that could not happen, and no build on TestFlight is a commit that doesn't exist

#### Acceptance Criteria:
- **Scenario:** No key, or uncommitted changes
- **Given:** the key's id, its issuer or its file is missing, or the checkout has uncommitted changes
- **When:** Igor runs `just testflight`
- **Then:** it stops before building, naming which of the three is missing and where they are read from, or the changed files

---

### User Story 1013:

- **Summary:** The TestFlight lane can build and sign without uploading, and needs no key to do it
- **Status:** implemented in 1b6d88dc and e38dd576; verified on the Mac (`just testflight --export-only`, 2026-11-20, no key set: the package signed and named, nothing uploaded); that it needs no key, on the host rung from the dry run (`scripts/native/test-testflight.sh`, ff17cac9)
- **Issues:** [#1012](https://github.com/idvorkin/context-grabber/issues/1012)

#### Use Case:
- **As Igor,** or an agent without the App Store Connect key
- **I want to** run the release build and its App Store signing on their own
- **so that** a release-only compile failure or a signing problem shows up before the day a build has to reach the phone

#### Acceptance Criteria:
- **Scenario:** Export only
- **Given:** a clean checkout, with or without the key
- **When:** `just testflight --export-only` runs
- **Then:** it archives and signs the package for App Store distribution, names where the package is, and uploads nothing

---

### User Story 1014:

- **Summary:** A change only to the replay of Larry's board changes runs its host fixtures, not the whiteboard's UI tests
- **Status:** implemented on branch `native/replay-host-route-1036`; verified on the host rung (`scripts/native/test-ladder-map.sh` runs the real selector and smoke selector: the replay alone, the harness, the shared planner, the replay with the canvas and with chat) and compared on one commit (944718ed, 2026-11-21): the old route ran 15 whiteboard classes, 63 cases, first run passed with one skip, plus the whiteboard smoke, 1,605 s of a simulator lane; the new route ran lint 1 s, the host rung 181 s and the Mac build 38 s, and no simulator. A one-line break of the replay's Keep step failed the host's replay fixtures (`BoardReplayTests`), which no UI test could see, as the app never calls the replay
- **Issues:** [#1036](https://github.com/idvorkin/context-grabber/issues/1036); bead `context-grabber-wcmi`

#### Use Case:
- **As Igor,** waiting on a fix to how Larry's board changes replay on a copy of a board
- **I want to** have the ladder run the host tests that replay the real boards, and not every whiteboard UI test on the iPad
- **so that** a change no screen can show costs seconds on the host, not twenty minutes of a build lane, while a change to what the canvas draws still runs everything

#### Acceptance Criteria:
- **Scenario:** A change to the replay alone, to what it shares with the canvas, or to both
- **Given:** a branch that changes only the replay, which the app never runs
- **When:** the test ladder climbs
- **Then:** it runs lint, the host tests with their replay fixtures and the Mac build, and no simulator build, UI test class or smoke section, saying why; a change to the planner the replay shares with the canvas still runs every whiteboard class and the whiteboard smoke, and a change to the replay and the canvas together gets everything either would

---

### User Story 1015:

- **Summary:** The iPad's own UI test runs on the iPad, and a skip there fails rather than passes
- **Status:** implemented on branch `native/ipad-class-destination-1037`; verified on the host rung (`scripts/native/test-ladder-map.sh`: the class alone, beside an iPhone and a whiteboard class, and under `--all`, from the real selector's dry run; climbs with fakes put it on the iPad's simulator and the iPhone class on the iPhone's, a skip there fails, `--full` keeps it) and on the simulator (2026-11-21, lane 5's *iPad Pro 11-inch (M5)*: `just test-ladder --rung 2 --changed native/UITests/IPadUITests.swift` ran the landscape test on the iPad for the first time, 0 passed, 2 failed, 0 skipped, 214 s: the location prompt over Places, and on the retry the call launcher; before, it went to the iPhone and skipped. The failure is bead `context-grabber-4j2p`, fixed in [1f81cc1e](https://github.com/idvorkin/context-grabber/commit/1f81cc1e): green on lane 2's iPad, 2026-11-22, 1 passed and 0 skipped on the ladder's rung 2)
- **Issues:** [#1037](https://github.com/idvorkin/context-grabber/issues/1037); bead `context-grabber-hkqy`

#### Use Case:
- **As Igor,** trusting a green ladder to mean the iPad's home screen was checked
- **I want to** have the test that turns the iPad to landscape and opens each launcher run on an iPad simulator whenever it is chosen
- **so that** a passing run never hides that the iPad's test only skipped on a phone

#### Acceptance Criteria:
- **Scenario:** The iPad's test chosen with iPhone classes, and the iPad's test skipping
- **Given:** a change that selects the iPad's launcher test and an iPhone class, or a run of every class
- **When:** the test ladder climbs
- **Then:** the iPad's test runs on the iPad's simulator in a run of its own and the iPhone class on the iPhone's, the step says how many of the iPad's tests passed and skipped, and a skip on the iPad fails the climb, saying the destination was wrong

---

### User Story 1016:

- **Summary:** A change can be followed from what the ladder chose, through the lanes, to the phone
- **Status:** implemented on branch `native/ladder-ledger-1038`; verified on the host rung: `scripts/native/test-ladder-map.sh` reads the ledger a climb with fakes writes (one run id across the lane's process, the start's selection and simulators, the lane and its wait, the device, a warm or cold build, each rung, a pass, a failure's first rung, a locked screen as unavailable, a skip on the iPad, the timing lines' run id, none for a dry run or `off`), and `scripts/native/test-ladder-report.sh` holds a fixture's retry, wrong-device skip, missing deploy, upload alone, interrupted and censored climbs apart and records an install through the recorder. Two real climbs on 2026-11-21 wrote the ledger (lint passed; rung 2 on a locked screen: lane 1, no wait, unavailable). The sample of the 20 latest climbs from the logs already on this Mac: the whiteboard's 11 climbs ran a median of 611 s (p90 2,178 s, 9 known) with 7 first-pass failures and 106 avoidable lane minutes, chat's 5 ran 262 s (p90 442 s) with 2, and not one change had a known delivery: no install had ever been recorded. A climb with no start line is listed under area unknown, marked `(no start line)`, instead of stopping the report in [9d84db3b](https://github.com/idvorkin/context-grabber/commit/9d84db3b) (bead `context-grabber-o9sv`); verified on the host rung (`scripts/native/test-ladder-report.sh`'s orphan fixture). Preview timing added in 5ef48db7d and 344d9033 (bead context-grabber-iugn). The preview failure fixtures in `scripts/native/test-ladder-report.sh` cover lane time and avoidable time from both the ledger and text logs
- **Issues:** [#1038](https://github.com/idvorkin/context-grabber/issues/1038); bead `context-grabber-qawx`; bead `context-grabber-o9sv`

#### Use Case:
- **As Igor,** deciding whether the next hour goes into test selection, a slow test, lane capacity or getting builds onto the phone
- **I want to** see, for each change, what the ladder chose and why, how long it waited for a lane, how long it ran, what retried or skipped, and when it reached a device
- **so that** I put the work where the minutes actually go, not where a class's duration alone suggests

#### Acceptance Criteria:
- **Scenario:** A failure and its retry, a skip on the wrong device, and a change never installed
- **Given:** climbs of the ladder that failed and then passed on a second attempt with a case retried, one whose iPad test skipped, one that never finished, and a change that was merged but never installed or only uploaded to TestFlight
- **When:** I run `just ladder-report`
- **Then:** each climb shows as itself (its attempt, its outcome and first failure, the retried case, the skipped coverage, a delivery that is unknown, only uploaded, or the install that delivered it), and by kind of change I see the median and slowest-tenth queue and execution times with their counts, the first-pass failures, the skipped coverage, the share delivered, and the kinds ranked by the lane minutes they could save. The report includes previews in total lane time and counts the preview time of a climb stopped there toward avoidable time

- **Scenario:** A climb whose start line is missing
- **Given:** a climb in the ledger with its other lines but no start line (dropped, or interleaved away by another lane)
- **When:** I run `just ladder-report`
- **Then:** the report still runs, that climb is listed under area unknown and said to have no start line, and the climbs beside it are reported as before

---

### User Story 1017:

- **Summary:** A UI test that passed only on its retry fails the run, unless it is a quarantined known flake
- **Status:** implemented on branch `native/flaky-retry-86z1`; verified on the host rung: `scripts/native/test-xcodebuild-log.sh` (a fake xcodebuild whose case fails, then passes on its retry: the run fails with exit 65 naming it, after a stopped hang too; a quarantine line with a bead lets the run pass, one for the whole class too, one without a tracker quarantines nothing), `scripts/native/test-ui-timings.sh` (the flake named as counted, the quarantined one named apart, a repeat of a passing case is no retry), `scripts/native/test-ladder-report.sh` (a climb that passed on a retried case and one the wrapper failed for it are flaky, a quarantined flake still passes, a repeat is no retry). Read against every slot's timing lines on 2026-11-22: counted from the states, 7 cases in the whole history passed only on retry (PaperGhosts 5 of them, fixed by #1051); the 57 retried PaperPaste lines and PaperLines' 32 were repeats asked for (#906's 40 iterations), not retries, so the one quarantine is the paste flake still open (bead `context-grabber-2jw`). After a hang, a suite failed only by retried tries is judged as a flake in [037e2870](https://github.com/idvorkin/context-grabber/commit/037e2870) and [a76fb07e](https://github.com/idvorkin/context-grabber/commit/a76fb07e) (bead `context-grabber-36f`); verified on the host rung (`just test`: `test-xcodebuild-log.sh`'s fake xcodebuild fails a case, passes it on its retry, closes the suite *failed* and hangs; the run fails naming the flake, passes when it is quarantined, and still fails as a failed run when another case's last try failed or the flake count can't read the log). The fail-closed check was introduced in [7f23b42a](https://github.com/idvorkin/context-grabber/commit/7f23b42a) and completed in [ad951fd8](https://github.com/idvorkin/context-grabber/commit/ad951fd8) (bead `context-grabber-z8p7`). Verified on the host rung with `scripts/native/test-xcodebuild-log.sh` (normal exits, a stopped hang, screen locks, a clean pass with a parser error, and a quarantined retry with a timing ledger write error).
- **Issues:** bead `context-grabber-86z1` (whiteboard architecture review, item 7: "the retry hides flakes from pass/fail"); bead `context-grabber-z8p7` (review finding on #1110: with ui-timings failing, a run that passed only on its retry exited 0, its flake list empty); bead `context-grabber-36f` (2026-11-14 trim run: `WhiteboardPaperLinesUITests.testTheFirstStrokeAfterTheMenuDraws` failed once and passed on its retry, then xcodebuild hung and was stopped; the suite line said *failed* because one try had, so the rung failed as a failed run and stopped before the other classes and the smoke)

#### Use Case:
- **As Igor,** reading whether a change's UI tests passed
- **I want to** have a test that failed once and passed on its retry count as a failure, unless it is a known flake someone is chasing
- **so that** flakes get fixed instead of hiding behind the retry, and a green run means every test passed the first time

#### Acceptance Criteria:
- **Scenario:** A flake, a quarantined flake and a repeat
- **Given:** a UI test run where one case fails and then passes on its retry, another does the same but is quarantined with the bead that tracks it, and a third is asked to run three times and passes each time; whether xcodebuild ends by itself or hangs after the tests and is stopped, with the suite's closing line saying *failed* because a try failed; and whether or not the flake check can read the run
- **When:** the run ends and I run `just ladder-report`
- **Then:** the run fails, naming the first case as a flake; the quarantined case is named as quarantined with its bead and doesn't fail the run; the repeats are counted as repeats, not retries; a quarantine line with no bead or issue quarantines nothing; and the report calls a climb that failed on flakes alone flaky, counts it as a failed attempt, and shows each class's passes on retry apart from its repeats; after a stopped hang the flakes are judged the same way, and a run where any case's last try failed still fails as a failed run; when the flake check can't read the run, a run in which any try failed exits 65 saying the flakes weren't checked, including after a hang or screen lock, while a run with no failed try keeps its ordinary result; and a failure to save the timing records leaves a completed flake verdict in effect

---

### User Story 1018:

- **Summary:** A UI test that fails after the Mac's screen has locked during the run is sent back to be rerun, rather than failing as if it were broken
- **Status:** implemented on branch `native/voice-test-lock-2v63`; verified on the host by `scripts/native/test-xcodebuild-log.sh` (the lock probe faked: a case that fails after the screen locked makes the run exit 75 with the line, whether xcodebuild hangs or ends, and so does a case that passed only on its retry; a passed run stands with a note; a locked run that failed with no failed case, a case that failed before the lock, and a run never locked fail as before). On the simulator (iPhone 17, 2026-11-21 at 07880738, the Mac's screen locked), the voice button test's app aborted where the bead's runs did, both tries, and the wrapper ended that run with exit 75 and the line. Unlocked, the same test passed twice that morning (05:29 and 05:35, the screen unlocked from 04:32); its pass unlocked on this branch is still to see; amended in a344919f (story 1023: a simulator run is stopped at the lock instead); amended in [04d9e5aa](https://github.com/idvorkin/context-grabber/commit/04d9e5aa) (bead `context-grabber-rize`): the check holds its fake lock until the wrapper has noted it, so a loaded Mac that stalls the lock watch past the hold no longer reads a late failure as one from before the lock; a probe stalling 5 s after it sees the lock failed the check before and passes after, on the host
- **Issues:** bead `context-grabber-2v63` (`ChatNewThreadUITests.testTheVoiceButtonOpensANewChatWithItsMicTapped` failed, then the app crashed on the retry, on two agents' runs of 2026-11-21: all four crash reports are the app aborting inside Apple's audio toolbox, its call to the simulator's audio server timing out as the mic opened, each while the Mac's screen was locked); [#419](https://github.com/idvorkin/context-grabber/issues/419) (a locked Mac starves the simulator's audio); bead `context-grabber-rize` (the check's "a failed locked run that ended itself" failed in the gate on a loaded Mac, 2026-12-14)

#### Use Case:
- **As Igor,** reading a UI test run while I'm away from the Mac
- **I want to** have a test that failed after the screen locked named as that, and sent back to be rerun unlocked
- **so that** nobody chases a crash in the mic, the call or the timer that only a locked Mac makes, and a real failure still fails

#### Acceptance Criteria:
- **Scenario:** The screen locks during a UI test run
- **Given:** a UI test run, during which the Mac's screen locks at some point, even for a few seconds
- **When:** the run ends
- **Then:** if every case that failed (a retried pass's first try included) failed after the screen was first seen locked, the run stops with exit 75, as a run that could not run does, saying the screen locked during it and when, that a locked Mac starves the simulator's audio and stalls UI tests, and to unlock and rerun; if a case had already failed before the lock, or nothing that failed was a test (a build that failed), the run fails as before and names the lock; a run that passed stands, with a line saying the screen locked; a run during which the screen never locked is as before
- **And:** on a simulator the run doesn't wait to end: a lock seen while its tests are still running stops it at once (story 1023), so this reading applies to a run that isn't on a simulator, and to a simulator run whose tests had all finished when the lock was seen. A failed try whose flake check couldn't complete exits 65 under story 1017.

---

### User Story 1019:

- **Summary:** What PaperKit itself does, that the whiteboard relies on, is checked on the simulator before it reaches the iPad
- **Status:** implemented in 5edb8156; verified on the simulator rung (iOS 27.2, 2026-11-21: `just native-test-contracts` on lane 1's *iPad Pro 11-inch (M5)*, 12 of 12 on each of two runs, after a run on lane 3's iPad failed two checks because the picker kept a pick from an earlier launch, so each run now starts it on the pen). Writing them found two things nobody knew: a set built from an older markup than the held one is refused and takes the held one's newer ink with it (the shape of #999 and #1015), and a pick made in code moves the picker but not the paper's tool (the shape of #1078)
- **Issues:** bead `context-grabber-0u3k`

#### Use Case:
- **As Igor,** drawing on the iPad on a new iOS
- **I want to** have what the board relies on PaperKit and PencilKit doing checked on the simulator, by tests that fail when the platform changes it
- **so that** the next surprise of the platform is a red test on the Mac, not ink that comes back or an eraser that draws on my board

#### Acceptance Criteria:
- **Scenario:** The platform changes something the board relies on
- **Given:** an Xcode or iOS update, or a change to how the board drives PaperKit
- **When:** `just native-test-contracts` runs
- **Then:** each behaviour the board relies on (the picker's tool against the paper's, which markup sets are held and which refused, the undo names, the kinds of ink) is checked on real PaperKit on an iPad simulator, a change in any of them fails its test naming the board's code that rests on it, and a failure is never retried into a pass

---

### User Story 1020:

- **Summary:** What PaperKit does with a real touch, that the whiteboard relies on, is checked on the simulator
- **Status:** implemented in 53a78aec and verified on the simulator rung (`just native-test-contracts` on lane 2's *iPad Pro 11-inch (M5)*, iOS 27.2, 2026-11-21, all 12 hosted contracts and 3 touch contracts passed) and the Mac build. The stroke gesture fix in 5690b3e80 was verified on the simulator rung (ladder's contract tests on *iPad Pro 11-inch (M5)*, iOS 27.2, 2026-12-14, all 3 touch contracts passed).
- **Issues:** bead `context-grabber-8o93` (follow-up of story 1019's bead `context-grabber-0u3k`); the contracts pin what #883, #965 and #1105 rest on. The eraser picked with a finger in the tool picker (#1078) is another agent's, under the same bead. Bead `context-grabber-cd3c.2` tracks the stroke gesture fix from the 2026-12-13 store walk.

#### Use Case:
- **As Igor,** drawing on the iPad on a new iOS
- **I want to** have what PaperKit does with my finger checked on the simulator
- **so that** a tap that leaves a dot, an Undo that reads wrong, or an eraser that takes a fold it shouldn't is a red test on the Mac, not a surprise on my board

#### Acceptance Criteria:
- **Scenario:** The platform changes what a touch does
- **Given:** a bare PaperKit paper set up as the board sets it up, with the board's own touch watcher and none of its handling, opened by a launch hook
- **When:** `just native-test-contracts` runs and a UI test touches it with a finger
- **Then:** a finger stroke lifted immediately at the end of the drag is one step on PaperKit's undo stack named *Add Strokes* (the name the bar's Undo reads as plain *Undo*), and its lift reaches the watcher as ended
- **And:** a touch called off while it is down reaches the watcher as cancelled and never also as ended (the fold erase takes no fold by its marker on that)
- **And:** with the finger set to select, as the board sets it while marks show, a tap still leaves a dot that PaperKit's own undo takes back (what the board's tap-dot take-back rests on)
- **And:** each test names the board's behaviour that rests on it, and a failure is never retried into a pass

---

### User Story 1021:

- **Summary:** The test ladder runs the contract tests when a change touches how the board drives PaperKit
- **Status:** implemented in 53a78aec; verified on the host rung (`just native-test`, the ladder's map: a file that imports PaperKit runs the contract tests beside its own classes, the contracts' own files run them alone, a board file that doesn't drive PaperKit doesn't)
- **Issues:** bead `context-grabber-8o93`, with story 1020

#### Use Case:
- **As Igor,** changing the whiteboard
- **I want to** have the ladder run the contract tests whenever a change touches how the board drives PaperKit
- **so that** a change that leans on something PaperKit stopped doing is a red test before it ships, without running them for every board change

#### Acceptance Criteria:
- **Scenario:** A change touches how the board drives PaperKit
- **Given:** a change to a file that imports PaperKit (the board's canvas and any file it is split into), the tool it reads, its ink kinds or its board files, or to the contract tests themselves
- **When:** the test ladder climbs to the simulator
- **Then:** it runs the contract tests on the iPad simulator, beside the classes the file has of its own, with no retry
- **And:** a change to the contract tests, their stage or its hook runs them alone, with no whiteboard class and no smoke, and a whiteboard file that doesn't drive PaperKit doesn't run them

---

### User Story 1022:

- **Summary:** A simulator test run on a locked screen skips only the tests that open the mic, so a locked Mac never crashes the app and still runs the rest
- **Status:** implemented in a344919f (spec 73476853); verified on the host by `scripts/native/test-xcodebuild-log.sh`, `scripts/native/test-build-lane.sh` and `scripts/native/test-ladder-map.sh` (the lock probe faked: a simulator test run on a locked screen waits its time and exits 75 without starting xcodebuild, and starts when the screen unlocks within it; a build and a test off the simulator aren't held; sim-boot on a locked screen boots and shuts down nothing and exits 75; rung 2 refuses with its line). Amended on branch `fix/locked-skip-mic-wm8y` (bead `context-grabber-wm8y`, Igor 2026-11-22: "remove those tests or skip those tests"): verified on the host by `scripts/native/test-xcodebuild-log.sh`, `scripts/native/test-build-lane.sh` and `scripts/native/test-ladder-map.sh` (the lock probe faked: a locked run starts at once with `-skip-testing` for the listed test and names it, in the ladder's ledger too; a locked run of no listed test skips nothing; one of only listed tests doesn't start, 75; one that ran nothing but them isn't a pass, 75; sim-boot boots; rung 2 runs)
- **Issues:** bead `context-grabber-208e` (Igor, 2026-11-22: "I keep seeing crashes from runs. Can we make sure I don't see them?"). Seven `GrabberNative` crash reports on the Mac on 2026-11-21 between 19:00 and 19:48, on the iPhone simulators of lanes 2, 3 and 4, each the app aborting in Apple's audio toolbox (`_ReportRPCTimeout` under `AVAudioEngine.inputNode`) as a test opened the mic, each while the screen was locked (the system log: locked 19:00:19 to 19:02:34, and from 19:11:58 on); story 1018 only read such a run's failure once it was over, after the crash and its dialog. Bead `context-grabber-wm8y`: in that same locked window the PaperKit touch contract UI tests, the contract tests, ChatReaction and ChatSkillThread all passed (slot 12's and slot 13's logs), the voice-button test the only failure; and on 2026-11-22 at 22:42, locked throughout, `WhiteboardTitleRenameUITests` started within seconds on the iPad simulator and passed 2 of 2 in 25 s (`~/tmp/agent/notes/lock-experiment/run1.log`): only a test that opens the mic needs an unlocked Mac. Bead `context-grabber-dbmd` (2026-12-08: its host check's locked start once took 620 s in a pipeline run, against seconds alone; the wrapper now writes an opt-in phase trace, which the check prints when it is slow, and the check no longer inherits the pipeline's bead, which sent every fake run through span.py to the real collector; the cause, from the power log: both runs were on a Mac asleep on battery with the screen locked, and the check timed them by wall time, which runs on through a sleep; it now times them by uptime).

#### Use Case:
- **As Igor,** away from the Mac or back at it after it locked while agents test
- **I want to** have simulator test runs hold back only the tests that open the mic until I unlock, and run the rest
- **so that** a locked Mac never crashes the app, agents keep testing overnight, and what was held back is named and rerun

#### Acceptance Criteria:
- **Scenario:** A simulator test run asked for while the screen is locked
- **Given:** the Mac's screen is locked
- **When:** anything starts a test run on a simulator, or boots one for it (a UI test run through the wrapper every run goes through, the simulator smoke, the ladder's rung 2, the contract tests, the Health grant)
- **Then:** it starts at once, without the tests that open the mic, and names each one it held back, on screen and in the ladder's ledger, saying a locked Mac starves the simulator's audio and can crash the app when a test opens the mic, and to rerun them unlocked; a simulator boots as on an unlocked Mac
- **And:** a run that names only tests that open the mic doesn't start, exit 75, saying so; one that ran nothing but them (a class that holds only such tests) ends with exit 75, not a pass; a run with none of them says the screen is locked and runs as it is
- **And:** a build, a Mac build and a test run that isn't on a simulator start as before

---

### User Story 1023:

- **Summary:** A simulator test run in flight is stopped when the Mac's screen locks while a test that opens the mic is still to run, before it can crash the app
- **Status:** implemented in a344919f (spec 73476853); verified on the host by `scripts/native/test-xcodebuild-log.sh` (the lock probe faked: a lock mid-run stops it within seconds, ends the app and its runner on that simulator and exits 75, or 65 after an earlier failure; a lock after the tests finished changes nothing). Amended on branch `native/sim-lock-targets-i5x4` (bead `context-grabber-i5x4`): a run of two test targets is guarded to its last, verified on the host by the same script (a lock between the targets stops the run once the second starts, exit 75; one lifted before it starts lets the run pass). On the simulator (iPhone 17 lane 2, 2026-11-22, the probe reading a file flipped to locked 3 s into `GymTimerUITests`): the run was stopped and exited 75 with the line, no xcodebuild and no app left running, no new crash report; flipped back, the same class passed. Amended on branch `fix/locked-skip-mic-wm8y` (bead `context-grabber-wm8y`): verified on the host by `scripts/native/test-xcodebuild-log.sh` (with the listed test still to come, the stops above as before; the run that goes on is story 1510). Amended on branch `native/uptime-guards-refr` (bead `context-grabber-refr`): the host check times both stops by uptime, each with a faked 600 s sleep during the run, and fails with the clock switched back to wall time
- **Issues:** bead `context-grabber-208e`, as story 1022; bead `context-grabber-wm8y`, as story 1022; bead `context-grabber-i5x4` (the stop stood down after the first of two test targets: `just native-test-contracts` closes a suite per target, two in slot 12's log of 2026-11-21, so a lock during the second wasn't stopped); bead `context-grabber-refr` (2026-12-08, after `context-grabber-dbmd`: the host check timed "within seconds of the lock" by wall time, so a Mac asleep on battery during it would fail a stop that took seconds; its hang guards, `timeout` and `sleep`, already count uptime on macOS)

#### Use Case:
- **As Igor,** stepping away from the Mac while agents test
- **I want to** have a simulator test run stop when the screen locks under it while a test that opens the mic is still to run, and otherwise run on
- **so that** the app is never left running into a locked Mac's starved audio, crashing into a *quit unexpectedly* dialog, and the run says it was stopped and is rerun

#### Acceptance Criteria:
- **Scenario:** The screen locks during a simulator test run
- **Given:** a test run on a simulator whose tests are still running, with a test that opens the mic (`scripts/native/mic-tests.txt`) still to run
- **When:** the screen is seen locked (it is looked at every 2 s)
- **Then:** the run is stopped within seconds, naming the tests that open the mic still to run: xcodebuild is ended and the app and its test runner are ended on that simulator before a test can open the mic, and the run exits 75 saying when the screen locked, that the run was stopped so the app could not crash, and to unlock and rerun. If a case had already failed before the lock or a failed try went unchecked under story 1017, the run exits 65 and names the lock. Once the run's tests have all finished, a lock no longer stops it, and its result stands.
- **And:** a run of several test targets (the contract tests are two) is guarded to the end of its last: a lock seen during any target stops the run as above, and one seen between two targets stops it as soon as the next target starts while the screen is still locked; unlocked by then, the run goes on: a pass stands with a line saying the screen locked, a failure after that lock is read as story 1018 says, and a later lock that stops the run is the one it names, its 75 or 65 counting the cases that had failed before it

---

### User Story 1024:

- **Summary:** Agents run simulator tests only through the wrapper, so the lock rules of stories 1022 and 1023 always hold
- **Status:** implemented in a344919f (spec 73476853), the rule in the agent instructions and the testing guide; verified by reading them: every `xcodebuild … test` in the testing guide goes through the wrapper
- **Issues:** bead `context-grabber-208e`, as story 1022

#### Use Case:
- **As Igor,** with agents running tests on the Mac
- **I want to** have every simulator test run go through the wrapper
- **so that** no bare `xcodebuild test` slips past the lock check and crashes the app on a locked Mac

#### Acceptance Criteria:
- **Scenario:** Agents run simulator tests
- **Given:** an agent wants to run a UI test or a test class on a simulator
- **When:** it runs it
- **Then:** it runs it through the wrapper or a recipe that uses it, never a bare `xcodebuild test` on a simulator, so the lock rules of stories 1022 and 1023 always hold

---

### User Story 1025:

- **Summary:** The smoke skips the real-audio call while the Mac's lid is closed on the built-in mic
- **Status:** implemented in 4ee1f8a0 on branch `native/smoke-lid-mic-qj5y`; verified by the script check `scripts/native/test-smoke-lock.sh` in `just native-test` (the lid and input probes faked: closed on the built-in mic skips, open, a USB default input and no probe run), and on the simulator (rung 2, lane 1, 2026-11-22, lid closed): `SMOKE_ONLY=call just native-test-sim` before the fix failed the clean call on *the microphone is delivering silence*; after it, two runs printed the skip and passed. A real-audio call with the lid open is not yet run on this branch
- **Issues:** bead `context-grabber-qj5y` (a clean real-audio call filed *the microphone is delivering silence*)

#### Use Case:
- **As Igor,** running the simulator smoke with the MacBook's lid closed on an external display
- **I want to** have the real-audio call skipped and named as skipped when the built-in mic can't hear
- **so that** a closed lid doesn't fail the run, and a skipped check is never read as a pass

#### Acceptance Criteria:
- **Scenario:** A smoke run with the lid closed
- **Given:** the Mac's lid is closed and its default input is the built-in microphone
- **When:** the smoke reaches the real-audio call
- **Then:** it prints *skipped: Mac lid closed, the built-in mic hears nothing* and doesn't run it, the run's last lines count it as skipped and not passed, and the timer, breathing, the synthetic call and the dropped call still run; with the lid open, another input as the default, or a Mac that can't say (Linux), it runs as before

---

### User Story 1026:

- **Summary:** A report the ten-minute window held back still fails a call the smoke expects to be clean
- **Status:** implemented in 4ee1f8a0 on branch `native/smoke-lid-mic-qj5y`; verified on the simulator (rung 2, lane 1, 2026-11-22, lid closed): two `SMOKE_ONLY=call just native-test-sim` runs back to back with the lid probe forced to run both failed the real-audio call's clean check, the second's report held back by the window
- **Issues:** bead `context-grabber-qj5y` (the rerun passed only because the ten-minute window held its report back)

#### Use Case:
- **As Igor,** rerunning the simulator smoke soon after a call went wrong
- **I want to** have each clean call judged on its own log, a report filed or held back both counting
- **so that** a rerun doesn't pass by hiding the same failure

#### Acceptance Criteria:
- **Scenario:** A rerun inside the report window
- **Given:** a call that went wrong filed a report less than ten minutes ago
- **When:** a call the smoke expects to be clean goes wrong again and its report is held back by the window
- **Then:** that call's check still fails

---

### User Story 1027:

- **Summary:** One command puts main, development-signed, on the Cockpit's /builds page for the iPad
- **Status:** implemented in a00720be. Host coverage in `scripts/native/test-ota.sh` covers recipe arguments, the dry run and destination selection. The real development export from 9ec60f90 listed the iPad in all three profiles, expiring 2027-11-20. A full `just ota` from the main checkout is owed after the merge
- **Issues:** bead `context-grabber-omes` (Igor, 2026-11-22: staying on development builds; record and optimise the build loop)

#### Use Case:
- **As Igor,** staying on development builds and away from the Mac's cable
- **I want to** have one command build main, sign it for development and put it on the Cockpit's /builds page
- **so that** the iPad installs the newest main over the air, and I know exactly which build it is

#### Acceptance Criteria:
- **Scenario:** An over-the-air build
- **Given:** a clean main and the Mac unlocked
- **When:** `just ota` runs
- **Then:** it archives main as `just testflight --export-only` does, exports it development-signed under the signing lock and the screen-lock guard, publishes the completed transfer as `grabber-<commit>.ipa`, and prints the version, build, commit, the start of its SHA-256 and each step's seconds
- **And:** `--dry-run` prints that plan and builds, switches and copies nothing

---

### User Story 1028:

- **Summary:** The over-the-air build refuses a package the iPad can't install, and never prints its id
- **Status:** implemented in a00720be. Host coverage in `scripts/native/test-ota.sh` covers the local ID, masking, and a partially unreadable package. The Mac check against the real development export also rejected an ID absent from all three profiles
- **Issues:** bead `context-grabber-omes`

#### Use Case:
- **As Igor,** installing from /builds on the iPad
- **I want to** have a build whose profile lacks the iPad stopped before it is published, and one ota at a time
- **so that** /builds never offers a package that fails to install, and the public repo never carries a device id

#### Acceptance Criteria:
- **Scenario:** A profile without the iPad
- **Given:** the iPad's id in the gitignored local file
- **When:** the exported package's embedded profiles are checked
- **Then:** an unreadable profile or one that doesn't list the iPad stops the run before the copy. The command shows the ID only in masked form and prints readable profiles' expiry dates. A missing ID stops the run, and a second ota while one runs stops at once (exit 75)

---

### User Story 1029:

- **Summary:** After each merge batch, main is built over the air, and the thread hears only of a failure
- **Status:** implemented in a00720be; the two-minute batch, the merge that lands while the publish waits, and failures that no longer stop the watcher in 9f6decf64; only failures posted to the thread in 4cec69ddf. The host fixture in `scripts/native/test-ota.sh` exercises polling remote merges, a merge arriving while the publish waits, a published build posting nothing (and an older watcher's pending success post dropped), and the build exit codes
- **Issues:** bead `context-grabber-omes`; bead `context-grabber-wsx1` (Igor, 2026-12-14: merge to /builds was a median of 212 minutes, because the watcher wasn't running; Larry, 2026-12-14: a post for every published build woke him, so only failures are posted, as BugKit's watcher does, bug-kit #205)

#### Use Case:
- **As Igor,** whose agents merge several PRs in a row
- **I want to** have a new over-the-air build made once a batch of merges settles, with the thread told only when a publish needs a person
- **so that** the iPad is never far behind main without a post waking anyone for every build

#### Acceptance Criteria:
- **Scenario:** A batch of merges settles
- **Given:** the watcher is running and main has merges since the last build
- **When:** two minutes pass with no newer merge
- **Then:** it builds main as it is when the build starts (a merge that landed while it waited for a build lane is in it), logs *published <commit>* with its version, build and the PRs merged since the last build in its own log and publish log, posts nothing to `igor2-88g.1620`, and remembers the build outside the repository. Busy and locked builds are retried at the next poll and post nothing either; other failures are story 1976's (posted once), and never stop the watcher

---

### User Story 1975:

- **Summary:** The over-the-air watcher runs as a service on the Mac, so every merge reaches /builds without anyone starting it
- **Status:** implemented in 9f6decf64; verified on the host by `scripts/native/test-ota.sh` (the LaunchAgent it writes, a build posted by hand counted as published)
- **Issues:** bead `context-grabber-wsx1` (Igor, 2026-12-14, approving the build-deploy study's first fix: 17 over-the-air builds for 120 merges, all by hand)
- **Spec:** [OTA builds](../superpowers/specs/2026-11-22-ota-builds-design.md), the watcher as a service

#### Use Case:
- **As Igor,** whose agents merge all day while nobody keeps a watcher open
- **I want to** have the watcher run as a service that starts at login, comes back if it stops and survives the Mac sleeping
- **so that** the iPad's /builds page is minutes behind main, not hours

#### Acceptance Criteria:
- **Scenario:** Installed once
- **Given:** `just ota-watch-install` run once from the main checkout
- **When:** the Mac logs in, wakes from sleep, or the watcher stops
- **Then:** the watcher is running again and polls main every 30 seconds, and publishes in a build lane at a lower priority than the lanes' own work
- **And:** each poll runs the watcher's newest version, the one the publish brought onto main
- **And:** a build posted by hand (`just ota`) counts as published: it is neither rebuilt nor announced again
- **And:** a second watcher, by hand or a second service, stops at once and says one is running

---

### User Story 1976:

- **Summary:** A publish that fails is written up for the lead and tried again later, never stopping the watcher
- **Status:** implemented in 9f6decf64, the approval link opened on the Mac in ee5c6d56a; verified on the host by `scripts/native/test-ota.sh` (a build failure tried three times then held to the next merge, the lead told once, the Tailscale link passed on and opened once per link, a copy retried on the same package, the Cockpit's reachability checked before the archive)
- **Issues:** bead `context-grabber-wsx1`
- **Spec:** [OTA builds](../superpowers/specs/2026-11-22-ota-builds-design.md), failures

#### Use Case:
- **As the lead,** on the Mac while the service publishes alone
- **I want to** be told once, with something I can copy, when a publish can't finish, and have it retried without rebuilding at every poll
- **so that** a stuck publish is fixed in minutes and the Mac isn't spent re-archiving the same commit

#### Acceptance Criteria:
- **Scenario:** The copy to the Cockpit fails
- **Given:** a built package
- **When:** its copy fails or runs past its time limit
- **Then:** it is copied again, the same package, up to three times, and the build already on /builds stays until a copy completes

- **Scenario:** Tailscale SSH waits for an approval
- **Given:** the Cockpit's SSH asks for an additional check
- **When:** a publish starts
- **Then:** it stops before the archive with the login link, the lead is told on `igor2-88g.1620` with that link, the link opens in the Mac's browser once (a retry with the same link doesn't open it again, a new link does), and the publish is tried again every two minutes until the approval is given

- **Scenario:** A build fails
- **Given:** a publish of main that fails for any other reason
- **When:** the watcher sees the failure
- **Then:** it writes the problem (the reason, the commit, the publish's own lines and where its full output is) to its problems log, tells the lead once, and tries that commit again after ten minutes, three times in all, then not until main moves; a person-must-act failure (the Xcode account, the profile, the iPad's id) or an unreachable Cockpit is tried every ten minutes until it passes

---

### User Story 1977:

- **Summary:** Each publish is logged with how long its merges took to reach /builds
- **Status:** implemented in 9f6decf64; verified on the host by `scripts/native/test-ota.sh` (a publish's PRs, newest and oldest merge to published)
- **Issues:** bead `context-grabber-wsx1`; bead `context-grabber-9ybw` (the publish as a device span, kind offer, once the device spans' rework lands)
- **Spec:** [OTA builds](../superpowers/specs/2026-11-22-ota-builds-design.md), the publish log

#### Use Case:
- **As Igor,** asking whether the merge-to-device wait really fell
- **I want to** have every publish say when its merges landed and when it reached /builds
- **so that** merge to /builds is a measured number, not an estimate

#### Acceptance Criteria:
- **Scenario:** A batch is published
- **Given:** the watcher publishes a batch of merges
- **When:** the package reaches /builds
- **Then:** one line in its publish log names the commit, version, build and PRs, when its oldest and newest merges landed, when the publish started and finished, and the seconds from the newest and the oldest merge to published; `just ota-watch status` shows the last ones

---

### User Story 1509:

- **Summary:** Every UI test that taps a mic control or starts a call is listed as opening the mic or not, so a new one can't crash a locked Mac unnoticed
- **Status:** implemented on branch `fix/locked-skip-mic-wm8y`; verified on the host by `scripts/native/test-mic-tests.sh` (fixtures: a test that taps the mic through a helper and isn't listed fails the check and is named, one that touches no mic control isn't; a listed test that is gone fails; a mic line without its test target is refused; the real UI tests: 2 open the mic, 9 reviewed)
- **Issues:** bead `context-grabber-wm8y` (Igor, 2026-11-22: skip the tests a locked Mac can't run, after story 1022's evidence showed only the mic crashes one)

#### Use Case:
- **As Igor,** with agents testing on the Mac while it is locked
- **I want to** have the list of tests that open the mic kept whole by a check
- **so that** a test someone adds that opens the mic is skipped on a locked Mac, not run into a crash

#### Acceptance Criteria:
- **Scenario:** A UI test that touches a mic control
- **Given:** a UI test that taps, holds or looks for a mic control, the voice button, a microphone picker or a call, itself or through a helper in its file
- **When:** `just test` runs
- **Then:** the check fails, naming it, unless `scripts/native/mic-tests.txt` lists it as one that opens the mic (with its test target, skipped on a locked Mac) or as reviewed and not, each with why; a listed test that no longer exists fails the check too

---

### User Story 1510:

- **Summary:** A simulator test run with no test that opens the mic still to run goes on when the Mac's screen locks
- **Status:** implemented on branch `fix/locked-skip-mic-wm8y`; verified on the host by `scripts/native/test-xcodebuild-log.sh` (the lock probe faked: a lock mid-run with no listed test to come doesn't stop the run, and a test that fails after it fails the run, 65; a lock after the listed test passed, or skipped itself, doesn't stop it, and a pass stands with a line)
- **Issues:** bead `context-grabber-wm8y`, as story 1022

#### Use Case:
- **As Igor,** stepping away from the Mac while agents test
- **I want to** have a simulator test run that can no longer open the mic run on when the screen locks
- **so that** a locked Mac doesn't send back a run it can't crash, and its result stands

#### Acceptance Criteria:
- **Scenario:** The screen locks with no test that opens the mic to come
- **Given:** a simulator test run with no test that opens the mic, or whose ones have all passed, skipped themselves or failed, or that skipped them as it started locked
- **When:** the screen is seen locked
- **Then:** the run goes on; a pass stands with a line saying the screen locked and no test that opens the mic could start, and a test that fails after the lock fails the run as on an unlocked Mac

---

### User Story 1500:

- **Summary:** One document says how a build reaches each device, and what would make it faster
- **Status:** implemented in a00720be. Verified by resolving both relative links from AGENTS.md and docs/TESTING.md to the deploy guide
- **Issues:** bead `context-grabber-omes`

#### Use Case:
- **As Igor,** or an agent about to deploy
- **I want to** read one page covering the cable and network install, the over-the-air build, signing, renewing the profile, adding a device and iCloud's two environments
- **so that** a deploy, a lost account or an expiring profile is handled the same way each time, and the next speed-up is chosen from measured numbers

#### Acceptance Criteria:
- **Scenario:** Before a deploy
- **Given:** an agent or Igor needs a build on a device
- **When:** they open the deploy document from the agent instructions or the testing guide
- **Then:** it names the command for each path, what *unavailable* means, how to wait for a device, the signing rules, what to do before the profile expires, how to add a device, which iCloud environment each build uses, and a table of speed-ups with their estimated savings

---

### User Story 1501:

- **Summary:** A whiteboard UI test launches the Board Lab, the board alone, instead of the whole app
- **Status:** implemented in 86cc1677 (two classes, `WhiteboardEraserUITests` and `WhiteboardTitleRenameUITests`); verified on the iPad simulator (iPad Pro 11-inch (M5), rung 2): the two classes 3 runs each way, median 85.8 s in the app against 81.1 s in the lab, and the whole `test-whiteboard-ui.sh` with both bundles passing (82 app cases and 4 lab cases, 1,648 s); host `just native-test`. No iPhone run (Igor, 2026-11-22)
- **Spec:** [The Board Lab](../superpowers/specs/2026-11-22-board-lab-design.md)
- **Issues:** bead context-grabber-09tx

#### Use Case:
- **As Igor,** waiting on the whiteboard's UI tests on the iPad simulator
- **I want to** have them launch a small app that opens straight onto the boards list, with the same board
- **so that** a test doesn't wait for the parts of a launch the board doesn't need

#### Acceptance Criteria:
- **Scenario:** A class moved to the lab
- **Given:** a whiteboard UI test class listed in the Board Lab's bundle
- **When:** the whiteboard UI test script runs on the iPad simulator
- **Then:** the class launches the Board Lab, finds the boards list as the app's whiteboard hook leaves it, passes with its code unchanged, and the plan records its time before and after with the lab's added build time

---

### User Story 1631:

- **Summary:** The Board Lab never answers Grabber's links, so a link opens the app even with the lab installed
- **Status:** implemented in 21eefd14; verified on the iPad simulator (iPad Pro 11-inch (M5), rung 2): `LinksUITests.testWarmLinksOverEachKindOfScreenBringTheirScreenUp` failed with the old lab installed (every warm link opened the lab) and passed with the rebuilt lab, whose Info.plist has no `CFBundleURLTypes`
- **Spec:** [The Board Lab](../superpowers/specs/2026-11-22-board-lab-design.md)
- **Issues:** bead context-grabber-3hj9.1

#### Use Case:
- **As Igor,** running the app's UI tests on a simulator that also has the Board Lab
- **I want to** have every `grabbernative://` link open Grabber Native
- **so that** a link test checks the app, not whichever of two apps the system picked

#### Acceptance Criteria:
- **Scenario:** A warm link on a simulator with the lab installed
- **Given:** the Board Lab and Grabber Native are both installed on the iPad simulator, and Grabber Native is running
- **When:** a `grabbernative://` link opens through the system, as a Shortcut's *Open URL* does
- **Then:** Grabber Native stays in front and shows the linked screen, and the lab never opens

---

### User Story 1632:

- **Summary:** The ladder puts Exercise Analyzer on the simulator before the test that opens it
- **Status:** implemented in 6632349e; verified by `scripts/native/test-install-exercise-analyzer.sh` (host) and on the iPad simulator (iPad Pro 11-inch (M5), rung 2, 2026-11-25): the ladder installed Exercise Analyzer's simulator build and `ExerciseAnalyzerLinkUITests` passed, where both store walks had failed it with the app missing
- **Issues:** bead context-grabber-3hj9.3; bead context-grabber-3hj9.6 (the Status named the other repo's recipe, which the store walk read as a missing check)

#### Use Case:
- **As Igor,** reading a store walk or a full ladder run
- **I want to** see `ExerciseAnalyzerLinkUITests` test the home row against a real Exercise Analyzer
- **so that** a red there means the row is broken, not that the other app was never installed

#### Acceptance Criteria:
- **Scenario:** The other app's simulator build is on this Mac
- **Given:** Exercise Analyzer's simulator build exists in its repo's build folder (or `EXERCISE_ANALYZER_APP` names one)
- **When:** the ladder's chosen classes include `ExerciseAnalyzerLinkUITests`
- **Then:** it installs that build on the lane's simulator first, and the test runs against it

---

### User Story 1633:

- **Summary:** With no Exercise Analyzer build on this Mac, the ladder leaves out the test that opens it and says why
- **Status:** implemented in 6632349e; verified by `scripts/native/test-install-exercise-analyzer.sh` (host: with no build it installs nothing and exits 3, naming the path it looked for and how to build it); the ladder leaving the class out on exit 3 is not checked yet
- **Issues:** bead context-grabber-89sb (split from story 1632)

#### Use Case:
- **As Igor,** on a Mac that has never built Exercise Analyzer
- **I want to** have the run skip `ExerciseAnalyzerLinkUITests` and say what's missing
- **so that** a missing build reads as a setup gap, not a red test

#### Acceptance Criteria:
- **Scenario:** The other app's simulator build isn't on this Mac
- **Given:** no Exercise Analyzer simulator build in its repo's build folder and no `EXERCISE_ANALYZER_APP`
- **When:** the ladder's chosen classes include `ExerciseAnalyzerLinkUITests`
- **Then:** the class is left out, and the run says which file it looked for and how to build it

---

### User Story 1502:

- **Summary:** The lists every PR adds to in the testing guide are one item a line, and the host rung fails when one drifts from its script
- **Status:** implemented on branch `native/testing-lists-2b54`; verified on the host rung by `scripts/native/test-testing-lists.sh` in `just test` (a dropped class, two classes out of order, a new UI test file and a new host check each fail by name on a copy of the tree; the real tree passes) and the Mac build (rung 1.5); no simulator or phone run, as nothing in the app changed; the scripts' whiteboard lists one a line on branch `native/ui-lists-one-a-line-b295`, verified on the host rung (the suite's 25 classes the same before and after; the ladder's dry run for a whiteboard file, the fake Cockpit, the suite script and the conversation strip the same byte for byte; `scripts/native/test-ladder-map.sh` and `scripts/native/test-testing-lists.sh`, which now also fails on a script list out of name order, in `just test`) and the Mac build (rung 1.5); no simulator or phone run, as nothing in the app changed
- **Issues:** bead context-grabber-2b54 (#1217 hit a merge conflict in the whiteboard suite's one long table row on every rebase, four rounds, each sending the pipeline back to review); bead context-grabber-b295 (adding a whiteboard class still meant editing three one-line lists in the scripts: the suite's and its story list, the ladder's and the ladder check's)

#### Use Case:
- **As Igor,** with several agents landing whiteboard PRs at once
- **I want to** have the testing guide list the host rung's script checks and each UI suite's classes one to a line, in name order for the classes
- **so that** two PRs that each add a class or a check edit different lines and merge without a conflict, and the guide can't silently fall behind what the scripts run

#### Acceptance Criteria:
- **Scenario:** A PR adds a whiteboard or chat UI test class, or a host script check
- **Given:** the testing guide's lists of the host checks, the chat suite's classes and the whiteboard suite's classes, each item on its own line
- **When:** the host rung runs (on the Mac or the Linux box)
- **Then:** it fails naming each class or check that the suite's script, the whiteboard's test files or the host recipe has and the guide doesn't list, or the guide lists and they don't have, and each suite list that is out of name order; with none of these it passes

- **Scenario:** A PR adds a whiteboard UI test class to the scripts
- **Given:** the whiteboard suite's script names its classes one to a line, in name order
- **When:** the PR adds the class's file, its line in the script and its line in the testing guide
- **Then:** nothing else needs editing: the ladder runs the new class for any whiteboard change, its own check expects every whiteboard test file, and the host rung fails if the script's list is out of name order

---

### User Story 1624:

- **Summary:** A story's Status never names a test that is gone
- **Status:** on branch `docs/stale-status-tests`; verified on the host rung by `scripts/native/test-story-tests.sh` in `just test`: hand-written stories citing a live class, a live method, a test file named for its class, another repo's test (`bug-kit:WhatsNewTests`) and a test target's folder pass; a missing class, a missing method of a live class and a missing bare method each fail by name; only Status lines are read. docs/stories passed only once the 99 stale citations on main were moved: 29 say in words what took the test away (the old canvas, the gist, BoardOpLedger's setters) or that its verification was lost; the other 70 point at the test that covers the story now, and where that test is on another rung or checks less than the old one did, the old test is named in words for what it showed then
- **Issues:** Larry's walk-the-store dry run on 2026-11-24 (27 whiteboard stories citing 14 tests gone from main c65b94e9); bead context-grabber-o2kz (stories 252 and 643, whose verification was lost)

#### Use Case:
- **As Igor,** reading a story's Status to see how it was checked
- **I want to** have every test the Status names still exist in the app's code
- **so that** "verified by" means a test I can run today, and a renamed or deleted test is caught the day it goes, not weeks later by a dry run

#### Acceptance Criteria:
- **Scenario:** A story's Status cites a test that is no longer in the code
- **Given:** the stories, and the app's test files
- **When:** the host rung runs
- **Then:** it fails naming the story file, the line and the test that is gone; a test in another repo, written with that repo's name first, is not looked for here

---

### User Story 1630:

- **Summary:** A UI test that isn't about Health launches the app without asking HealthKit, so a crash inside HealthKit's own logging can't fail a whiteboard or chat test
- **Status:** implemented in 49e6300f; verified by `just test` (host, 1083 tests) and on an iPad Pro 11-inch (M5) simulator, 2026-11-24: `WhiteboardPaperGhostsUITests.testKeepingHisMarkLeavesMyPenAsItWas` passed (8 of 8 earlier with the refresh on; the failure was the launch crash, not the test) and its session log shows `mirror_refresh_skipped` with `health_off` and no `mirror_grab`; `HomeTodayCardUITests` (`GRABBER_MIRROR=fixture`) still grabbed its fixture week (`mirror_fixture_done`)
- **Issues:** bead `context-grabber-8dnk` (cause: `WhiteboardPaperGhostsUITests.testKeepingHisMarkLeavesMyPenAsItWas` failed its first try on 2026-11-24 22:20 because the app died 1.6 s after launch, SIGSEGV in libc `dtoa` under `HKQuery` writing its predicate to os_log during the launch Health refresh; the same crash as bead `context-grabber-2xyj`, its fifth sighting on the lane simulators)

#### Use Case:
- **As Igor,** relying on the simulator's UI tests to tell me whether the whiteboard and chat work
- **I want to** have the tests that don't touch Health launch the app with its Health refresh switched off
- **so that** a crash inside Apple's HealthKit on the simulator fails only the tests about Health, not every class that happens to launch at that moment

#### Acceptance Criteria:
- **Scenario:** A UI test launches the app with `GRABBER_HEALTH=off`
- **Given:** every UI test launches through `XCUIApplication.forTests`, which sets `GRABBER_HEALTH=off`
- **When:** the app comes to the front at launch or later
- **Then:** it asks HealthKit nothing for its Today refresh and logs `mirror_refresh_skipped` with `health_request_status` `health_off`; a test that sets `GRABBER_MIRROR` still grabs its fixture week (fixture or HealthKit) as before, and the launch smoke, which doesn't use `forTests`, still runs the real Health refresh

---

### User Story 1627:

- **Summary:** A build lane's simulator runs slim: simslim turns off the background daemons a test run never needs, once per simulator
- **Status:** implemented in 72d9a381, f2009eed, 8cc3a605 and ad364760 (Widgets kept on); verified by `scripts/native/test-sim-slim.sh`, `scripts/native/test-sim-lane.sh` and `scripts/native/test-ladder-map.sh` (host; a simulator that isn't slimmed is waited for once, as before) and on the simulator rung, 2026-11-24: all four iPad Pro 11-inch (M5) lane simulators slimmed (102 of 173 daemons off), then the whiteboard smoke and `WhiteboardUndoRedrawUITests`, `WhiteboardDropRoomUITests` and the PaperKit contract classes on a slim lane passed. Retimed 2026-11-25 with Widgets on, paired on lane 4's simulator (slim, stock, slim, stock under its lock): the rung took the same time slim and stock (184 s slim, 178 and 194 s stock), each class within a second or two; idle a minute after boot it ran 120 processes and 16.6 GB summed RSS slim against 214 and 29.9 GB stock, CPU 0.3% against 1.4%; its disk image is unchanged. The first comparison, 185 s slim against 255 s stock on other lanes, mixed lanes, load and build caches, and is withdrawn. `WhiteboardDropRoomUITests` failed one run on a slim lane while the Mac ran three builds, the same drop-short failure seen on stock lanes the same day (beads d455, mph6). 2026-11-25, ad364760: `UsageTileUITests` passed on an iPad Pro 11-inch (M5) lane simulator with Widgets on (28.7 s) after failing 2 of 2 runs with it off, and `just test` passed (host). 2026-11-25, bead 505v: with `com.apple.linkd` kept, the large widget's tap deals on an iPad Pro 11-inch (M5) lane (`deal_tap` in the extension's log; before, `Failed to fetch metadata for DealCardIntent` and no deal), and `TodaysHandUITests` passed. 2026-12-10, cebeb85b (story 1932): the keep-list is now the `kit` profile, what a caller that names none gets; the ladder asks for exactly what its test groups declare
- **Issues:** chop-conventions ios-codev skill (Igor, 2026-11-24: "did we get the slim sims too"); bead context-grabber-3hj9.4 (Widgets off emptied the widget gallery, so `UsageTileUITests` failed on the slim iPad lanes; `TodaysHandUITests` adds its widget through the same gallery); bead context-grabber-505v (`com.apple.linkd`, in simslim's "other" set, was off, so the large widget's `DealCardIntent` had no metadata and its tap never dealt; now kept)

#### Use Case:
- **As Igor,** running several build lanes, each with its own booted simulator
- **I want to** have each lane's simulator run only the daemons the app and its tests use
- **so that** more lanes fit in the Mac's memory and CPU without starving each other

#### Acceptance Criteria:
- **Scenario:** A lane boots a simulator that isn't slim
- **Given:** simslim is installed and the simulator runs stock
- **When:** sim-boot.sh brings it up for its lane
- **Then:** it is slimmed once, keeping Siri and dictation, Health, iCloud, Photos and Widgets on, and the App Intents index a widget's tap needs (when its caller names no profile; the ladder names exactly what its test groups need, story 1932), and the run waits for it to be booted again after the slim's reboot (a simulator that doesn't come back fails the boot); a simulator already slim, a Mac without simslim, `SIM_SLIM=0` or a failed slim all leave the run going as before

---

### User Story 1932:

- **Summary:** Each simulator runs only the system services its climb's test groups declare, fully slim when none do
- **Status:** implemented in cebeb85b; verified on the host (`scripts/native/test-sim-slim.sh`, `scripts/native/test-sim-needs.sh`, `scripts/native/test-ladder-map.sh`) and on the simulator rung, 2026-12-10. Paired on lane 1's iPad Pro 11-inch (M5), idle a minute after each switch: 4.61 GB footprint with story 1627's keep-list on, 2.87 GB fully slim, alike over two rounds; in-place switches took 4-8 s each way (slim, widgets, widgets and Health, the keep-list, slim), each verified with `simslim verify`. Fully slim, the Mac awake on AC: ten whiteboard classes (StoreMirror, RowDelete, TitleRename, OnPaper, Turn, QuietTap, TheirsTap, PaperGhosts, Review, GroupTap: 54 tests) passed on the iPad, and every chat class (68 tests, the mic test skipped on the locked Mac) and `EulogyUITests` on the iPhone 17; `IPadUITests` (4 of 4), the contract tests and Places passed fully slim in an earlier run. On Health, iCloud and Widgets, switched in place from slim: `TodaysHandUITests`, `UsageTileUITests` and `BreatheMindfulUITests` passed, and the whole smoke passed (its audio checks skipped on the locked Mac); fully slim the smoke had failed on CloudKit ("Error connecting to CloudKit daemon") and the call's Live Activity ('unavailable'). `LarryWidgetUITests`' report-over-Settings test failed on every profile, story 1627's keep-list included: a stale setup since story 738, rewritten as `testALinkWhileAReportIsWrittenOverSettingsOpensBehindIt` (bead context-grabber-kih2). On the iPhone 17 simulator with the widgets profile, 20 passed and 3 iPad-only tests were skipped. A first fully slim run of every class (2026-12-10 10:00-18:00) is withdrawn: the Mac slept with its lid closed throughout, and its tests stalled about 1000 s each. Slice 2 (bead context-grabber-c7wt), slim by default once every other caller declares (stories 1937-1939): implemented in 7d5eeb3a0, with its tests in 5edd267de; verified on the host (`scripts/native/test-sim-slim.sh`, `scripts/native/test-sim-lane.sh`, in `just test`), 2026-12-10; 50d4253c: the full climb no longer adds the suites' mapped classes to its devices' needs, each suite declaring its own when it starts, verified on the host (`scripts/native/test-ladder-map.sh`), 2026-12-10
- **Spec:** [Each test group says what its simulator needs](../superpowers/specs/2026-12-10-simulator-needs-design.md)
- **Issues:** bead `context-grabber-w29m`, bead `context-grabber-c7wt` (slice 2: slim by default); chop-conventions ios-codev skill, "Run each test on the slimmest simulator it can pass on" (Igor, 2026-11-30)

#### Use Case:
- **As Igor,** running several build lanes, each with a booted simulator
- **I want to** have each simulator run only the services the tests it is about to run need
- **so that** the three quarters of the rung that needs none of them runs fully slim, and more lanes fit in memory

#### Acceptance Criteria:
- **Scenario:** A climb of whiteboard classes alone
- **Given:** no whiteboard class is listed in `scripts/native/sim-needs.txt`
- **When:** the ladder runs them on the iPad's simulator
- **Then:** it says the simulator runs with `slim`, brings it there (in place when booted), and the classes run on it

- **Scenario:** A climb with a widget class and the smoke's every section
- **Given:** `TodaysHandUITests` is listed as `widgets`, and the smoke's mirror section as `health`, its whiteboard section as `icloud` and its call section as `widgets`
- **When:** the ladder runs the phone's steps with every smoke section
- **Then:** the phone's simulator runs with Health, iCloud, Widgets and `com.apple.linkd` on and the rest off, for the classes and the smoke alike

- **Scenario:** A simulator already in the profile
- **Given:** `simslim verify` says it matches
- **When:** a step asks for the same profile
- **Then:** nothing is changed and nothing is printed

- **Scenario:** A caller that declares nothing (bead context-grabber-c7wt)
- **Given:** a new script that boots a simulator without saying what it needs
- **When:** it calls `sim-boot.sh` with no profile
- **Then:** the simulator runs fully slim; a test of it that needs a service fails there, on the simulator rung, or on the host rung when it shows the service's sign

---

### User Story 1937:

- **Summary:** A phone climb whose smoke runs only sections that need nothing runs fully slim
- **Status:** implemented in 7d5eeb3a0, with its tests in 5edd267de; verified on the host (`scripts/native/test-sim-needs.sh`, `scripts/native/test-ladder-map.sh`, in `just test`) and on the simulator rung, 2026-12-10, on lane 1's iPhone 17 with the Mac locked: `SMOKE_ONLY=places just native-test-sim` switched it to slim in place in 4 s and passed; `SMOKE_ONLY=all` to health+icloud+widgets in place in 6 s and passed (its three audio checks skipped)
- **Spec:** [Each test group says what its simulator needs](../superpowers/specs/2026-12-10-simulator-needs-design.md)
- **Issues:** bead `context-grabber-c7wt`

#### Use Case:
- **As Igor,** climbing the ladder on a change to the Gym Timer or Places
- **I want to** have the smoke ask only for what the sections it runs need
- **so that** a climb with no Health, iCloud or widget section keeps its phone simulator fully slim

#### Acceptance Criteria:
- **Scenario:** A phone climb whose smoke needs nothing
- **Given:** a change that touches only the Gym Timer and Places, and no phone class that needs a service
- **When:** the ladder runs the phone's steps, the smoke running only its timer and Places sections
- **Then:** the phone's simulator runs fully slim, and the smoke passes on it

---

### User Story 1938:

- **Summary:** Every way onto a simulator besides the ladder's own steps declares what its simulator needs
- **Status:** implemented in 7d5eeb3a0, with its tests in 5edd267de; the suites' reading of their own classes moved into `sim-needs.py profiles --suite` in 50d4253c, verified on the host only (`scripts/native/test-sim-needs.sh` on the real suites, in `just test`). Before that change, on the simulator rung, 2026-12-10, on lane 1's iPhone 17 with the Mac locked: the chat suite (`test-chat-ui.sh`) switched it to widgets in place in 5 s, and 107 of its 109 tests passed, 6 skipped; the 2 failures are one test on both tries, `LarryWidgetUITests.testALinkWhileAReportIsWrittenOverSettingsOpensBehindIt` at line 345, bead context-grabber-kih2, which fails on any profile. The whiteboard suite was not run: its classes run fully slim on every whiteboard climb since story 1932
- **Spec:** [Each test group says what its simulator needs](../superpowers/specs/2026-12-10-simulator-needs-design.md)
- **Issues:** bead `context-grabber-c7wt`

#### Use Case:
- **As Igor,** running the suites, the nightly ladder, the store walk and the recipes on build lanes
- **I want to** have each boot its simulator with only what its own classes or smoke sections declare
- **so that** no caller holds the whole keep-list on a simulator that doesn't need it

#### Acceptance Criteria:
- **Scenario:** Every other caller declares its needs
- **Given:** the chat or whiteboard suite, the nightly ladder, the store walk, `just native-test-sim`, `just native-sim-health` or the contracts
- **When:** it boots its simulator
- **Then:** the simulator runs with what that caller's classes or smoke sections declare: the whiteboard suite and the contracts fully slim, the chat suite with Widgets (its widget class), the Health recipe with Health, a smoke of the timer alone fully slim and one of every section with Health, iCloud and Widgets

---

### User Story 1939:

- **Summary:** Hot reload's simulator keeps the whole keep-list, declared in the needs list as its own group
- **Status:** implemented in 7d5eeb3a0, with its test in 53e577e52; verified on the host (`scripts/native/test-hot.sh`: hot reload asks the needs list for its group and boots with the kit it names, in `just test`), 2026-12-10
- **Spec:** [Each test group says what its simulator needs](../superpowers/specs/2026-12-10-simulator-needs-design.md)
- **Issues:** bead `context-grabber-c7wt`

#### Use Case:
- **As Igor,** trying a change by hand on a hot-reloaded simulator
- **I want to** have it keep every service the app can reach
- **so that** whatever I tap works as on a stock simulator, though slim is now the default

#### Acceptance Criteria:
- **Scenario:** Hot reload
- **Given:** `just hot` starts the app on a simulator for a person to use
- **When:** it boots the simulator
- **Then:** the simulator keeps story 1627's whole keep-list, declared in the needs list as hot reload's own group

---

### User Story 1933:

- **Summary:** A UI test that shows a system service fails the host rung until its group declares that service
- **Status:** implemented in cebeb85b; verified by `scripts/native/test-sim-needs.sh` (host: an unlisted gallery class, a wrong profile, a gone class, an unknown profile, a profile outside the kit and an unknown category each fail; a `slim:<service>` review waives only that service, and a bare `slim` line fails; the real list passes, 8 groups needing a service and 1 reviewed slim), 2026-12-10; 7d5eeb3a0 (bead context-grabber-c7wt): a line for a smoke section the smoke doesn't have, or a bare `@smoke`, fails naming the smoke's sections, verified by the same script, 2026-12-10
- **Spec:** [Each test group says what its simulator needs](../superpowers/specs/2026-12-10-simulator-needs-design.md)
- **Issues:** bead `context-grabber-w29m`, bead `context-grabber-c7wt` (the smoke's sections)

#### Use Case:
- **As** an agent adding a UI test
- **I want to** be told when my test opens the widget gallery, Health's sheet, the photo picker or iCloud without saying so
- **so that** it doesn't land on a fully slim simulator and fail there for a reason nobody can see

#### Acceptance Criteria:
- **Scenario:** A new class opens the widget gallery unlisted
- **Given:** a UI test taps SpringBoard's *Add Widget* and has no line in `scripts/native/sim-needs.txt`
- **When:** `just test` runs `sim-needs.py check`
- **Then:** it fails, naming the class, the sign and the service, and how to list it (or review it as `slim:<service>`)

- **Scenario:** A class reviewed as not needing one service shows another
- **Given:** a class is listed as `slim:health <Class>` (it shows Health's sheet but passes fully slim) and later taps *Add Widget*
- **When:** `just test` runs the check
- **Then:** it fails for the widget gallery: a review waives only the service it names, and a bare `slim <Class>` line is refused

- **Scenario:** The list or a profile goes stale
- **Given:** a listed class is deleted, a line names a profile that doesn't exist, or a profile keeps a service outside the keep-list or names a category simslim doesn't know
- **When:** `just test` runs the check
- **Then:** it fails and names the line or the file

- **Scenario:** A smoke section that doesn't exist
- **Given:** a line in `scripts/native/sim-needs.txt` for a smoke section the smoke doesn't have
- **When:** the host rung runs the needs check
- **Then:** it fails, naming the line and the smoke's sections

---

### User Story 1623:

- **Summary:** The web board asks the app's own rules how much room a reply of Larry's opens when kept over ink written since its picture, and where a text of his set on ink lands
- **Status:** implemented in ee948947 and 21039401 (where a text of his set on ink lands; on the Cockpit 4,055 text landings agree but for two classes counted apart: the Cockpit lands a text a full half line under the writing above where the app lands half of that, and a few whole-line 32-bit ties); verified by `just wasm-test` (157 checks, a hand-worked late room among them), the Linux rung (894 tests) and the Cockpit's comparison (recorded, 60 seeded and its five real boards: 9,732 keeps, 3,034 opening room, 0 differences), 2026-11-23. On the Mac, `just native-test` passes (SwiftLint, swift-format, host tests), 2026-11-23.
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md), The interface, version 8
- **Issues:** bead `context-grabber-edl`

#### Use Case:
- **As Igor,** keeping Larry's replies on the Cockpit's web ink board after I have written more
- **I want to** have the web board ask the app's own rules how far my newer writing moves out from under his marks
- **so that** a kept reply makes the same room on the web as on the iPad

#### Acceptance Criteria:
- **Scenario:** A late reply's room through the module
- **Given:** the module built by `just wasm` with an outline of two lines, one written after the picture and one before
- **When:** `just wasm-test` asks for the room a mark over the newer line opens, with the picture taken before it and after it, and for a mark on clear paper; and where a text set on the newer line and one on clear paper land
- **Then:** over the newer line the room is two lines from that line's top, so it is half a line under the mark; with the picture after it, and on clear paper, there is none; with no `seen` it says so; the text on the line lands where it is and the line goes down two lines, the one on clear paper sits on nothing; with no box it says so

---

### User Story 1625:

- **Summary:** A SwiftUI preview renders to a picture from the command line, with no Xcode window
- **Status:** implemented in 82665bcd; verified by `scripts/native/test-render-preview.sh` (host) and a real render of a temporary preview from a treehouse slot and a worktree (the same 1033x1500 picture; 35-105 s cold, about 0.5 s warm), 2026-11-24
- **Issues:** bead `context-grabber-7xme`

#### Use Case:
- **As** an agent working on Grabber's screens on the Mac
- **I want to** render a view's preview to a PNG with one command
- **so that** I can look at a screen without opening Xcode or booting the app

#### Acceptance Criteria:
- **Scenario:** One preview, one command
- **Given:** a Swift file under the app with a preview, on a Mac where Xcode's headless tool service may serve the checkout's folder
- **When:** `just render-preview <file> [out.png]` runs
- **Then:** the preview renders on the iPad simulator and its picture lands at the given path, the time taken is printed, and nothing opens on the screen; a file that isn't there, or a folder Xcode hasn't been allowed to serve, stops with a message saying what to do

---

### User Story 1967:

- **Summary:** The ladder renders each changed view's previews to pictures before the simulator, and names the folder
- **Status:** implemented in 5ef48db7d, d32962363, 1ea043f51, 344d9033 and c738ae4c (bead context-grabber-iugn); verified on the Mac, 2026-12-13, by a real climb on a one-line padding change to `CounterWeekGraph.swift` from a pool slot (rung 1.7 rendered both previews, 86 s then 5 s, into `native/Build/logs/previews/<run id>/`, and skipped the simulator; Xcode's previews simulator slimmed after the render, 388 launchd jobs to 218, renders unchanged), and on the host rung by `scripts/native/test-previews.py` (which previews a changed view renders: its own file's, its `+Preview` sibling's, the previews folder's for the fixtures) and `scripts/native/test-ladder-map.sh` (the dry run names each preview; a climb renders in a build lane to `previews/<run id>/` under the log folder and names it; a preview that won't render stops the climb on rung 1.7; `LADDER_PREVIEWS=0` leaves the rung out). Regression fixtures also cover missing or stale PNGs, exit 75 when Xcode's preview service times out, and planner failure even if it returned part of a plan
- **Issues:** bead context-grabber-iugn (Igor, 2026-12-14: "let's use previews whenever we can")
- **Spec:** [Previews first](../superpowers/specs/2026-12-14-previews-first-design.md), The previews rung

#### Use Case:
- **As** an agent changing one of Grabber's screens on the Mac
- **I want to** have the test ladder render the changed views' previews to pictures on a rung before the simulator
- **so that** I see what the change looks like in seconds, without running the simulator tests

#### Acceptance Criteria:
- **Scenario:** A changed view with two previews
- **Given:** the branch changes a SwiftUI view whose file has two `#Preview`s
- **When:** `just test-ladder` climbs
- **Then:** after the Mac rung, rung 1.7 renders both previews to PNGs under the run's log folder and prints each one's time and the folder. A preview that won't render stops the climb there. If Xcode's preview service times out or closes before answering, the rung is unavailable. A view with no preview skips the rung, saying so, and climbs to the simulator as before. If planning fails, the ladder reports the error and stops.

---

### User Story 1968:

- **Summary:** A change the previews fully show skips the simulator; anything a still picture can't show still runs it
- **Status:** implemented in 5ef48db7d, a0b724a8c, 344d9033 and c738ae4c (bead context-grabber-iugn); measured on the Mac, 2026-12-13, on a one-line padding change to `CounterWeekGraph.swift` from one pool slot: before, rung 2 took 485 s (compile 49 s, `DailyStripUITests` 65 s, the whole smoke 345 s); after, rung 1.7 took 92 s and rung 2 was skipped, the shared rungs unchanged (lint 1 s, host 282 s, Mac 45 s). Verified on the host rung by `scripts/native/test-previews.py` (against a base, a padding or a comment is covered; a gesture, a button, a line inside a button's action, a helper outside every view's body or a new file isn't, naming the line) and `scripts/native/test-ladder-map.sh` (a covered view alone skips rung 2 with no class or smoke and still builds for the Mac; beside another app file, with `--all`, `--full` or `--rung 2` the simulator runs). Regression fixtures also cover a view referenced only through its static helper and edits to hit-testing modifiers. Commit 822ec4b77 added control and deferred-content rules (bead context-grabber-h0vg), verified on the host rung by `scripts/native/test-previews.py`
- **Issues:** beads context-grabber-iugn and context-grabber-h0vg
- **Spec:** [Previews first](../superpowers/specs/2026-12-14-previews-first-design.md), When the simulator is skipped

#### Use Case:
- **As Igor,** waiting on the ladder for a change that only moves a padding
- **I want to** have the simulator skipped when the changed views' previews show the whole change
- **so that** a look-only change costs a render, not a simulator boot and its UI tests, while navigation, gestures and services still get the simulator

#### Acceptance Criteria:
- **Scenario:** The simulator runs when the previews cannot cover the change
- **Given:** the branch changes a view that has a preview
- **When:** the ladder climbs
- **Then:** a normal climb with only a padding change renders the previews, builds for the Mac and says why it skipped the simulator when a preview constructs the changed view. A view reached only through a static helper, deferred destination or deferred contents still needs the simulator, including when a local builder supplies that content. A link or menu's visible label still counts. A change to a gesture, a button or its style, a drag source, a drop target, where taps land, an accessibility identifier, an animation or another app file also keeps its mapped simulator checks. With `--all`, `--full` or `--rung 2`, the simulator selection follows the same rules as before previews were added.

---

### User Story 1972:

- **Summary:** A wedged simulator service costs the ladder minutes, not hours, and says so
- **Status:** implemented in daa51bcf and 624c8e4e (a lane boot stops on a timed-out inventory or shutdown before any boot or prune; a hot-Mac cleanup reports success only after its shutdown completes; a timed-out wait after slimming fails with exit 124). Verified on the host rung by `scripts/native/test-ladder-map.sh` (a stalled fresh shutdown fails its step and the ladder continues with a responsive iPad; a stalled boot stops the rung with exit 124), plus the sim-slim, build-lane, sim-lane and hot-reload checks. On the simulator rung, `WhiteboardPasteUITests` passed with the fresh-boot step taking 0 s.
- **Issues:** bead `context-grabber-cd3c.1` (the store walk of 2026-12-13: `simctl shutdown` of the iPad sat 2 h, until the rung's 240 min limit killed it, and no whiteboard, iPad or contract class ran); bead `context-grabber-8qtw` (its spinning-simulator detection, at the moment a call times out)

#### Use Case:
- **As Igor,** whose walks and climbs share one CoreSimulatorService that can wedge
- **I want to** bound the ladder's direct shutdowns and device-ordering inventory, the lane's shutdowns, boot and booted-device inventory, and the boot wait after slimming
- **so that** a stalled call ends in minutes and the agent reading the log can see which simulator was involved and whether any simulator processes were spinning

#### Acceptance Criteria:
- **Scenario:** A simulator call stalls during the rung
- **Given:** CoreSimulatorService does not answer the fresh shutdown before `WhiteboardPasteUITests` or a simulator boot request
- **When:** the call reaches its time limit during the simulator rung
- **Then:** the call stops and a copyable problem names the simulator, says the service looks wedged and lists any simulator processes at 50% CPU or more. The service stays running. A fresh shutdown times out after 2 minutes and marks the rung failed while the ladder proceeds to the next iPad step. A boot times out after 10 minutes and stops the rung with exit 124.

---

### User Story 1969:

- **Summary:** `just test` fails a SwiftUI view the branch changes when it has no Debug-only, offline preview
- **Status:** implemented in 822ec4b77 (bead context-grabber-ladz), first fixing bead context-grabber-h0vg for story 1968 (a button style, a drag or a drop target is a control change; a view built only behind a tap isn't shown; `scripts/native/test-previews.py`); verified on the host rung, 2026-12-14, by `just test` (every check but the known `test-span.py` flake, bead context-grabber-q184) and `scripts/native/test-previews.py` (a changed view with no preview fails naming the file; its `+Preview` sibling, or a reviewed listing with its reason, passes; a preview outside `#if DEBUG`, one reaching a real web address, one making the whole `AppModel`, a view showing a `BugProblemView` with no error-named preview, a listing with no reason and a listed file that is gone each fail; in a throwaway repository, main itself passes and a committed or untracked view with no preview fails)
- **Issues:** bead context-grabber-ladz (Igor, 2026-12-14: "let's use previews whenever we can")
- **Spec:** [Previews first](../superpowers/specs/2026-12-14-previews-first-design.md), A changed view has its previews

#### Use Case:
- **As Igor,** reviewing what agents change on Grabber's screens
- **I want to** have the gate fail a changed view that has no preview on fixture data
- **so that** every screen an agent touches can be looked at as a picture, healthy and broken, without the app or the network

#### Acceptance Criteria:
- **Scenario:** A branch changes a view with no preview
- **Given:** the branch changes a SwiftUI view file under the app whose file and `+Preview` sibling hold no `#Preview`, and the reviewed list doesn't name it
- **When:** `just test` runs
- **Then:** it fails, naming the file and saying to add a preview on the preview fixtures or list it with its reason; it fails too for a preview outside `#if DEBUG`, one that reaches a real web address or makes the whole app model, and a view that shows the copyable error with no error-state preview; views the branch doesn't change are never checked

---

### User Story 1970:

- **Summary:** The main screens have previews on fixture data, healthy and broken, for a UI review
- **Status:** implemented on branch `native/preview-gallery-l4ly` (bead context-grabber-l4ly); verified on the Mac, 2026-12-13, by `just preview-gallery` from a pool slot: all 32 previews rendered (Home's launchers and its problem, Settings' rows and Tracing, Today's cards and Health unavailable, Places' two days and a failed import, a chat thread and the same with no Cockpit, the card's deal, stack drill and missing stack, the Gym Timer's accessory log that can't be read (story 194's previews of each mode landed on main meanwhile and are kept), Breathe's setup and ring styles, the board's two problem rows, and the earlier chat, decision, tiles and Updates previews), looked at on the contact sheet; the healthy chat thread shows its three messages from a device copy the preview writes first (the stand-in's answer lands after the snapshot), and the no-Cockpit one the same with its problem above. Rebased 2026-12-14 onto main's split chat views: the thread previews moved beside `ChatThreadView`, and main's own chat and Gym previews were kept; the rebased branch passes lint, `previews.py check`, `test-previews.py` and `test-preview-gallery.sh` on the host rung. On the rebased branch, 2026-12-14, Xcode 27.3: `just preview-gallery` rendered all 64 previews in the app (these and every other lane's) in 228 s, no two pictures alike, each new screen looked at on the contact sheet (`~/tmp/agent/previews/gallery-3`), re-rendered 2026-12-14
- **Issues:** bead context-grabber-l4ly (Igor, 2026-12-14: "let's use previews whenever we can")
- **Spec:** [Previews first](../superpowers/specs/2026-12-14-previews-first-design.md), Previews of the main screens

#### Use Case:
- **As** a UI reviewer of Grabber's screens
- **I want to** see each main screen as a picture on fixture data, with its error state shown on purpose
- **so that** I can judge a screen change without the app, the network or a simulator session, and tell "looks broken" from "is broken"

#### Acceptance Criteria:
- **Scenario:** Rendering the main screens
- **Given:** the app's Debug build on the Mac
- **When:** each main screen's previews render
- **Then:** Home, Today, Places, the chat list and thread, the card and its drill, the Gym Timer, Breathe, Settings and the board's problem row each come out as a picture on fixture data, each screen that can show an error has a preview showing it named so, and none reaches the network, Health, location or iCloud

---

### User Story 1971:

- **Summary:** One command renders every preview to a folder with a contact sheet, the fast path for a UI review
- **Status:** implemented on branch `native/preview-gallery-l4ly` (bead context-grabber-l4ly); verified by `scripts/native/test-preview-gallery.sh` on the host rung (every preview asked for once in a build lane, the folder's pictures, `index.tsv`, `index.html` and contact sheet, a failing preview listed and failing the run, the filter) and on the Mac, 2026-12-13, by a real run: 32 of 32 previews in 220 s into `~/tmp/agent/previews/gallery-1`; a stale picture from Xcode (an earlier preview's, returned for a later one of the same file) is caught by the preview's name and rendered again after reopening the project, reproduced and verified on the Gym Timer's previews 2026-12-14; on Xcode 27.3 (2026-12-14) snapshots are named with a slug, the device and a stamp, and the guard reads both forms (`scripts/native/test-render-preview.sh`); the rebased branch's gallery rendered 64 of 64 in 228 s with no duplicate picture
- **Issues:** bead context-grabber-l4ly
- **Spec:** [Previews first](../superpowers/specs/2026-12-14-previews-first-design.md), The preview gallery

#### Use Case:
- **As** a UI reviewer
- **I want to** run one command that renders every preview in the app into a folder with a contact sheet
- **so that** I review every screen at a glance instead of rendering them one at a time

#### Acceptance Criteria:
- **Scenario:** A gallery run
- **Given:** the app's previews on the Mac
- **When:** `just preview-gallery` runs
- **Then:** every preview renders in one build lane into a folder with a page naming each picture and a contact sheet, the folder is printed, and a preview that won't render is listed with its error while the rest still render and the run fails at the end, and each picture is the preview it is named for, never a copy of another

---

### User Story 1622:

- **Summary:** The web board asks the app's own rules what Larry's batch of board changes does
- **Status:** implemented in 67d04b51 (the batch read and planned, `bw_ops_plan`) and 5c1afd32 (spec, story and wasm-test checks); verified by `just wasm-test` (hand-worked batch: a refusal, the names used, a whole-line make-room, a group moved whole, a missing name, a text on clear paper) and the Cockpit's comparison (35 batches against its old JavaScript port: 29 the same, 6 differing by this app's rules, each named), 2026-11-23. On the Mac, `just native-test` passes (SwiftLint, swift-format, 979 host tests), 2026-11-23.
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md), The interface, version 7
- **Issues:** Cockpit bead `cockpit-ang` (ops lane, slice 2)

#### Use Case:
- **As Igor,** letting Larry change my Cockpit web ink board as he changes the iPad's
- **I want to** have the web board read his batch and work out each move, erase, group and text with the app's own rules
- **so that** his changes land the same way on the web as on the iPad

#### Acceptance Criteria:
- **Scenario:** Larry's batch through the module
- **Given:** the module built by `just wasm`
- **When:** `just wasm-test` sends a batch with an unknown op, then a make-room, a move of a grouped stroke with a missing name and a text, on a small board
- **Then:** the first is refused as `unknown_op`; the make-room opens whole lines; the group moves whole, the missing name is listed and the text stays where he put it

- **Scenario:** Connectors and controls on the web board
- **Given:** a web board with named boxes and existing ink
- **When:** Larry connects from a point inside a box, moves a box into a connector's route, or sets and removes controls in a batch
- **Then:** the connector attaches to the box by name and routes around boxes in its way, and the Cockpit receives the control changes in batch order

- **Scenario:** A text name is reused
- **Given:** the Cockpit measures each showing ghost and each new text where it appears in the batch
- **When:** Larry replaces a text with another one of the same name
- **Then:** each operation places the text and makes room using that instance's dimensions

---

### User Story 1621:

- **Summary:** The web board asks the app's own rules where a connector's shaft runs
- **Status:** implemented in e3a1668f; verified by `just wasm-test` (148 checks, a hand-worked straight route and one elbow round a box among them), the Linux rung (894 tests) and the Cockpit's comparison (60 seeded layouts, 3,432 routes, 548 with an elbow, 0 differences), 2026-11-23. Owed on the Mac: `just native-test` (SwiftLint and the Mac's swift-format)
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md), The interface, version 6
- **Issues:** bead `context-grabber-edl`

#### Use Case:
- **As Igor,** linking things with connectors on the Cockpit's web ink board as well as on the iPad
- **I want to** have the web board ask the app's own rules how a connector routes around what is in the way
- **so that** an arrow takes the same path on the web as on the iPad

#### Acceptance Criteria:
- **Scenario:** A connector's route through the module
- **Given:** the module built by `just wasm`
- **When:** `just wasm-test` asks for the route between two boxes with nothing between them, then with a box across the straight line, then with no boxes
- **Then:** the first is straight from one's right to the other's left; the second goes across then down to the far box's top, clear of the box in the way; the third says it has no boxes

---

### User Story 1620:

- **Summary:** The web board asks the app's own rules what a Pencil hold picks up and what a finger hold offers
- **Status:** implemented in ada3676b; verified by `just wasm-test` (145 checks, a hand-worked board of a header, a word, a far stroke, a group and a kept text among them), the Linux rung (894 tests) and the Cockpit's comparison (every recorded board and 60 seeded ones, 40,498 Pencil holds and 42,038 finger holds: 0 differences; where its own older pick goes another way than the app, counted apart), 2026-11-23. Owed on the Mac: `just native-test` (SwiftLint and the Mac's swift-format)
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md), The interface, version 5
- **Issues:** bead `context-grabber-edl`

#### Use Case:
- **As Igor,** holding the Pencil or a finger on writing on the Cockpit's web ink board as well as on the iPad
- **I want to** have the web board ask the app's own rules what the hold is on and which rows its menu offers
- **so that** a hold picks up the same word, and the menu offers Select and Delete, as on the iPad

#### Acceptance Criteria:
- **Scenario:** Holds through the module
- **Given:** the module built by `just wasm` with an outline loaded (a header, a line of two strokes a little apart and one far off, a group of Larry's, a kept text)
- **When:** `just wasm-test` asks what a Pencil picks up on each, and what a finger hold offers on a word, the header, the group, blank paper and the margin
- **Then:** the near strokes come as one word and the far one alone, the kept text whole from inside it, the header its row, nothing off ink; the menus offer Select and Delete then the line's rows on a word and the group (no Make header on the group), Select without Delete on the header with Not a header, the line's rows on paper, and the outline beside a header in the margin; with no outline each says so

---

### User Story 1512:

- **Summary:** The web board asks the app's own rules what an underline or a # written in ink makes, and what Fold all and Collapse to a level fold
- **Status:** implemented in 28991f72 and adb683ed (a fold plan with an unreadable request or level says so; a fold left from an Undo that does not fold again is not listed); verified by `just wasm-test` (a hand-worked underline header, and Fold all and Collapse to 1 and 2 over a header with a deeper one inside it, among its checks), and by the Cockpit's comparison with its own rules (every recorded board and 60 seeded ones: 9,246 strokes read for headers, underlines, #s, ## and writing joining a header, and 320 Fold all and Collapse plans, 0 differences; one rule apart, counted: the app reads every grouped stroke as not his writing, the Cockpit only Larry's groups, and only the web lets him group his own writing), 2026-11-23. Owed on the Mac: `just native-test` (SwiftLint and the Mac's swift-format)
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md), The interface, version 4
- **Issues:** bead `context-grabber-edl`

#### Use Case:
- **As Igor,** writing headers in ink and folding them on the Cockpit's web ink board as well as on the iPad
- **I want to** have the web board ask the app's own rules which strokes make a header and which headers Fold all and Collapse fold
- **so that** a header I underline or mark with a # on the web is the header the iPad would make, and folding the board looks the same on both

#### Acceptance Criteria:
- **Scenario:** Headers and folding through the module
- **Given:** the module built by `just wasm` with an outline loaded (a line of two words with a flat stroke under it; then two headers, one over two lines and one over an indented line)
- **When:** `just wasm-test` asks what the underline, a word and a missing stroke make, and asks for Fold all and Collapse to levels 1 and 2
- **Then:** the underline makes its line header `H` with itself as the mark, the word and the missing stroke make nothing, the loaded outline is unchanged; Fold all and both collapses fold the lower header's line first and then the upper header's two lines with the rest sliding up 120; with no outline each says so

---

### User Story 1511:

- **Summary:** A build on Igor's device that isn't the one we installed is named, with both builds
- **Status:** implemented in 4639bc68; verified on the host rung (`just test`): `scripts/native/test-device-build-check.sh` (a mismatch named with both builds and exit 1, a match, no session yet after an install, a build posted over the air, nothing recorded; `just deploy` with a fake deploy-all records the device that took the build, not the one that refused, and checks its next session). Run on the real ledger and logs of 2026-11-22 it reported both devices MISMATCH: no network install had been recorded since 11-21. Not yet run after a real install. Fixed for plain `just deploy` (hb5y): the same test runs deploy.sh with no options under /bin/bash 3.2 and checks deploy-all gets only the app's name. Amended in 5ad2d4c6 (bead `context-grabber-9e5c`): deploy's wait for each device's session is timed by uptime; verified on the host by `scripts/native/test-device-build-check.sh` (a faked 600 s sleep per poll: it checks on until the session comes, where the old wait stopped after the first pull; a device that never reports still ends unknown)
- **Issues:** bead `context-grabber-hb5y` (2026-11-24: plain `just deploy`, no options, failed under macOS bash 3.2 with `args[@]: unbound variable` before it installed anything); bead `context-grabber-yfsz` part 1 (2026-11-22: an agent told Larry the iPad was on b3e9de18 while its board posts and session log said 5569178f, installed around 22:57 by an install nobody recorded); bead `context-grabber-9e5c` (2026-12-10, found in the srvp sweep: the wait read wall time, so a Mac asleep ended it at wake)
- **Spec:** [Knowing which build is on Igor's devices](../superpowers/specs/2026-11-22-device-build-check-design.md)

#### Use Case:
- **As Igor,** asking agents what's on my iPad
- **I want to** have every install recorded and checked against the build my device reports
- **so that** nobody points me at a feature that isn't on my device, or misses one that is

#### Acceptance Criteria:
- **Scenario:** The device runs another build than the last install
- **Given:** an install of one commit to the iPad, recorded by `just deploy`, `just native-run-device` or `just ota`
- **When:** the iPad's newest session after it names another commit, and `just device-build-check` runs (on its own, or after `just deploy`)
- **Then:** it says MISMATCH with both commits and their times, and exits 1

---

### User Story 1513:

- **Summary:** The web board asks the app's own rules where a paste lands and how much room a drop opens
- **Status:** implemented in 9810a283, and 50e9918b makes the rules ask their own `CGRect.overlaps` (boxes that only touch do not overlap, as Apple answers `intersects`; Foundation on Linux and WASI says they do); verified by `just wasm-test` (120 checks, a hand-worked paste and drop among them), the Linux rung (`just test-linux`, 894 tests, `BoardRectOverlapTests` among them) and the Cockpit's paste comparison (0 differences, none left on touching), 2026-11-23. Owed on the Mac: `just native-test` (SwiftLint and the Mac's swift-format)
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md), The interface, version 3
- **Issues:** bead `context-grabber-edl`

#### Use Case:
- **As Igor,** pasting text and dragging writing around on the Cockpit's web ink board as well as on the iPad
- **I want to** have the web board ask the app's own rules where a paste lands and how far a drop pushes the writing below
- **so that** a paste or a drop lands on the web exactly where it would on the iPad

#### Acceptance Criteria:
- **Scenario:** A paste and a drop through the module
- **Given:** the module built by `just wasm` with a board loaded (a line of writing, a kept text, two strokes grouped)
- **When:** `just wasm-test` asks where a paste lands in a clear view and in views too small to hold it, and what a drop on the line, on clear paper and back on its own line opens
- **Then:** the paste lands on the clear patch nearest the view's middle on the 20-point grid; with none, under the writing above the view's middle, with room opened only when the blank paper there is short, in whole lines; the drop on the line pushes it down one line from the clear line at the drop's top, and the other two open nothing; with nothing loaded each says so

---

### User Story 1514:

- **Summary:** A simulator test run with a failed try keeps the session logs its app wrote, beside the run's log
- **Status:** implemented on branch `native/keep-session-logs-7un4`; verified on the host rung by `scripts/native/test-xcodebuild-log.sh` (a fake xcodebuild on a named simulator whose case fails while the app writes a session log: the log is kept in `<run>.session-logs/` and named on screen, an older log in the container isn't taken, and a passed run keeps none)
- **Issues:** bead `context-grabber-7un4` (`WhiteboardPaperGhostsUITests.testASmallLabelKeptStaysOnTheCanvasAndInThePicture` failed once on 2026-11-24 with the pasted ink and then the kept label never drawn, both on the screenshots; the app's session log of that run was gone by the time it was looked for, cleared by the next run's install)

#### Use Case:
- **As Igor,** chasing a UI test that failed once on the simulator
- **I want to** have the session log the app wrote during that run kept with the run's log and screenshots
- **so that** the board's own events say what happened, instead of a guess from the pixels

#### Acceptance Criteria:
- **Scenario:** A failed try on the simulator
- **Given:** a UI test run on a simulator in which a try fails, and the app wrote a session log during the run
- **When:** the run ends
- **Then:** the session logs the app wrote during the run are copied beside the run's log and the run says where they are; logs from before the run aren't copied, and a run with no failed try copies nothing

---

### User Story 1508:

- **Summary:** The web board asks the app's own outline which row of writing a tap is on and what folding a header does
- **Status:** implemented in 2314e279; verified by the Linux rung (`just test-linux`: ContextCore's 890 tests, the cross-builds and the app compile, every portable script check) and `just wasm-test` (113 checks, the hand-worked outline among them), 2026-11-22. The Cockpit's side compares it with its own rules on every recorded board and 150 seeded random boards with no difference. Owed on the Mac: `just native-test` (SwiftLint and the Mac's swift-format)
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md), The interface, version 2
- **Issues:** bead `context-grabber-edl`

#### Use Case:
- **As Igor,** writing headers and folding them on the Cockpit's web ink board as well as on the iPad
- **I want to** have the web board ask the app's own outline which row a tap is on and what a fold tucks away
- **so that** a header made or folded on the web lands exactly where it would on the iPad

#### Acceptance Criteria:
- **Scenario:** Rows and folds from the module's outline
- **Given:** the module built by `just wasm`, and a board's outline (its writing with real points, its kept texts as boxes, its groups and headers) sent to it
- **When:** `just wasm-test` asks which row heights are on and what folding a header would do, adds new writing, and sends ink it can't read
- **Then:** the row is the header's on a header's line, the line's strokes in board order elsewhere, none on blank paper; the fold names what it tucks away, how far the rest slides, how many lines it hides and where its section ended, and leaves the outline as it was; new writing goes in at the end; ink with no id or no points is refused saying why; and with nothing loaded each question says so

---

### User Story 1507:

- **Summary:** A time limit that can't be found stops the rung instead of running it with none
- **Status:** implemented in e701ccf2; verified on the host rung (`just test`): the ladder's map self-test (a missing time limit stops rung 1.5, exit 2, nothing built; that case fails against the ladder before this change, which ran the rung with no limit)
- **Issues:** bead `context-grabber-xmwp`

#### Use Case:
- **As Igor,** trusting that no rung can hold a build lane for hours
- **I want to** have a rung refuse to start when its time limit is missing
- **so that** a broken path shows up at once instead of as a hang nothing stops

#### Acceptance Criteria:
- **Scenario:** A time limit that can't be found
- **Given:** `LADDER_TIME_LIMIT` names a time limit that doesn't exist
- **When:** a rung would run
- **Then:** the rung doesn't start, and the ladder says which time limit is missing, instead of running with none

---

### User Story 1506:

- **Summary:** A rung that hangs is stopped at its limit, with everything it started, and frees its build lane
- **Status:** implemented in e701ccf2; verified on the host rung (`just test`): `scripts/native/test-time-limit.sh` (a hang and the child it started stopped in seconds with exit 124, a command that ignores TERM stopped by the KILL, a finished command's status kept)
- **Issues:** bead `context-grabber-xmwp`

#### Use Case:
- **As Igor,** with agents sharing the Mac's build lanes
- **I want to** have every Mac and simulator rung stopped when it runs past its minutes
- **so that** a hung build or test frees its lane for the next agent instead of holding it for hours

#### Acceptance Criteria:
- **Scenario:** A rung that hangs
- **Given:** a Mac or simulator rung in its build lane
- **When:** it runs past the rung's minutes
- **Then:** it and everything it started are stopped, the lane is free, and the ladder says the rung ran past its limit (exit 124)

---

### User Story 1505:

- **Summary:** A Mac or simulator rung gets its time limit from this repo, so a Mac without mac-driver still has one
- **Status:** implemented in e701ccf2; verified on the host rung (`just test`): `scripts/native/test-time-limit.sh` (the repo's own time limit, needing no `~/gits/mac-driver`: a hang stopped with exit 124, a finished command's status kept, bad calls refused, the lane count unchanged past it)
- **Issues:** bead `context-grabber-xmwp` (2026-11-21: every Mac and simulator rung printed "no …/mac-driver/bin/time-limit: rung N runs with no time limit, and a hang holds the build lock", because `~/gits/mac-driver` wasn't checked out); bead `context-grabber-qwrk` (2026-12-08: the self-test timed the hang's stop against 20 s and it took 49 s under load; it now asks that the limit, not an outer guard, stopped it)

#### Use Case:
- **As Igor,** with agents running the ladder on any Mac, mac-driver checked out or not
- **I want to** have every Mac and simulator rung run under its time limit
- **so that** a hung build or test can be stopped whether or not mac-driver is on that Mac

#### Acceptance Criteria:
- **Scenario:** A Mac without mac-driver
- **Given:** `~/gits/mac-driver` isn't checked out
- **When:** a rung runs
- **Then:** it still has its time limit, from the repo's own `scripts/native/time-limit.sh`

---

### User Story 1504:

- **Summary:** A UI test waits for something to go away without its own loop
- **Status:** implemented in 2261718a: `disappears(within:)` replaces the Connect and cheat-sheet tests' own loops, verified on the iPad simulator (rung 2, both classes pass)
- **Issues:** bead `context-grabber-u76`

#### Use Case:
- **As Igor,** waiting on a test run
- **I want to** have a UI test move on as soon as a button or sheet it is waiting on has gone
- **so that** no test writes its own loop to check that something has gone

#### Acceptance Criteria:
- **Scenario:** The thing goes away
- **Given:** a UI test is waiting for a button or sheet to go away
- **When:** it goes
- **Then:** the test moves on in well under a second

---

### User Story 1503:

- **Summary:** The Cockpit's web board runs the app's own board rules, built as WebAssembly
- **Status:** implemented in 4dfdaec2, 3f12df04, 65a97722, bb54eb09, 76bdc64e, f0c2cce0 and 5d0f079d; verified by the Linux rung (just test-linux: ContextCore's tests under Linux Swift, 2,405 passed; the board's rules built for WASI with the Swift 6.4.2 wasm SDK and `just wasm-test` passing under node), the Mac's host tests and lint (just native-test, 2026-11-22), the Mac build (just native-build-mac) and the iPad simulator (rung 2: WhiteboardTurnUITests, WhiteboardQuestionUITests, CockpitBackUITests, the nine chat classes and the whiteboard classes from Connect to Listening pass; WhiteboardLarryWaitUITests fails on main too, bead context-grabber-5ulm). The web board itself is not yet on the Cockpit.
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md)

#### Use Case:
- **As Igor,** drawing on the Cockpit's web ink board as well as on the iPad
- **I want to** have the web board ask the app's own board rules where a cut lands, not a copy of them in JavaScript
- **so that** a board answers the same on the web as on the iPad, and a rule fixed once is fixed in both

#### Acceptance Criteria:
- **Scenario:** The recorded sessions through the WebAssembly module
- **Given:** the board's rules built as WebAssembly by `just wasm`, and the Cockpit's recorded board sessions vendored in the repo
- **When:** `just wasm-test` loads the module under node and replays each session, then loads each session's last board whole and again in two halves
- **Then:** every session replays as the app's own replay test expects (contract 1, no mismatch but ops-move's known one, each turn's hint the end of the recorded one), the board answers every cut the same whole or in halves, a cut with nothing loaded is NaN with a reason, and the one 32-bit midpoint case answers as pinned

---

### User Story 1516:

- **Summary:** Simulator scripts started by hand take the first free build lane
- **Status:** implemented in [49957cd5](https://github.com/idvorkin/context-grabber/commit/49957cd5a6c07231a0300429cc1464413422c050). Verified on the host by `scripts/native/test-sim-lane.sh` with a script started outside any lane. The Mac's screen was locked, so there was no simulator run.
- **Issues:** bead context-grabber-w7nl (2026-11-22 ~21:20: a dead-code lane's timer smoke, run outside any lane, went to lane 1's iPad while lane 1 ran the whiteboard suite on it: three smoke failures, each different, and the suite's own run spoiled)

#### Use Case:
- **As Igor,** with several agents running simulator checks on one Mac at once
- **I want to** have the smoke and UI suite scripts take a lane when I start them directly
- **so that** I can run them by hand while other jobs use their own simulators

#### Acceptance Criteria:
- **Scenario:** A simulator script started by hand
- **Given:** no build lane is held
- **When:** I start the smoke, chat UI or whiteboard UI script directly with a model name or a lane simulator's UUID
- **Then:** it announces that it is taking a lane and runs on the first free lane's simulator for that model

---

### User Story 1517:

- **Summary:** Booting or testing on a build lane's simulator requires its lane
- **Status:** implemented in [49957cd5](https://github.com/idvorkin/context-grabber/commit/49957cd5a6c07231a0300429cc1464413422c050), with case-insensitive UUID matching in [b905f89f](https://github.com/idvorkin/context-grabber/commit/b905f89fece3aed49d94c46ef8134f611273f85a). Verified on the host by `scripts/native/test-sim-lane.sh` with simulated boot and test commands refused with exit 64. Both UUID spellings were verified with lane 1's lock held.
- **Issues:** bead context-grabber-w7nl

#### Use Case:
- **As Igor,** sharing the Mac with other simulator jobs
- **I want to** have boot and test commands refused outside the simulator's owning lane
- **so that** a command started by hand cannot interrupt another job's tests

#### Acceptance Criteria:
- **Scenario:** Another lane's simulator
- **Given:** a command holds build lane 2 or holds no lane
- **When:** it targets lane 1's simulator for booting or testing, by name or by UUID in any letter case
- **Then:** it exits 64 before booting or running Xcode, and the message names the simulator and its lane and explains how to run the command

---

### User Story 1518:

- **Summary:** Simulator operations that require no build lane still run
- **Status:** implemented in [49957cd5](https://github.com/idvorkin/context-grabber/commit/49957cd5a6c07231a0300429cc1464413422c050). Verified on the host by `scripts/native/test-sim-lane.sh` with a simulator build command and an unowned simulator accepted by the guard.
- **Issues:** bead context-grabber-w7nl

#### Use Case:
- **As Igor,** building for the simulator or testing on a device outside the build lanes
- **I want to** run those operations without taking a lane
- **so that** they can run while the build lanes are occupied

#### Acceptance Criteria:
- **Scenario:** A build, or a simulator of no lane
- **Given:** no build lane is held
- **When:** I build for a lane's simulator or run tests on a simulator no lane owns
- **Then:** the command proceeds without requiring a build lane

---

### User Story 1519:

- **Summary:** Right before merging, ContextCore is compiled the way an archive compiles it
- **Status:** implemented in 5e3718a8, 9b62205d; verified on the host rung by scripts/native/test-release-check.sh in `just test`, and a real Release build of ContextCore (scripts/native/release-check.sh) on this branch
- **Issues:** bead context-grabber-6ocd
- **Spec:** [Story ID reservations](../superpowers/specs/2026-11-22-story-id-reservations-design.md), *The pre-merge check*

#### Use Case:
- **As Igor,** waiting for main's build to reach /builds and TestFlight
- **I want to** have the agent compile the shared core with the optimizer on before it merges a change to it
- **so that** a compiler crash only an optimized build hits stops the PR, instead of the next `just ota` after the merge

#### Acceptance Criteria:
- **Scenario:** A branch that changes the shared core
- **Given:** a PR that changes ContextCore has passed the pipeline
- **When:** the agent runs `just pre-merge` immediately before `gh pr merge`
- **Then:** if ContextCore's Release build fails, pre-merge ends with a FAIL line naming the Release build and a nonzero exit

---

### User Story 1628:

- **Summary:** The store is walked on the Mac: every implemented story's named check runs again
- **Status:** implemented in 92ed7fbd, 0c95fab8 (the whiteboard and chat suite scripts read from the simulator rung); verified by a full walk of main on this Mac (scripts/native/walk.py, `just walk`); 3aa85361 (the phone's simulator by default, `stages` as the skill's list, a killed rung read killed, an unrun class's own reason) verified on the host rung by scripts/native/test-walk.py in `just test`, through the skill's real judge
- **Issues:** Igor 2026-11-24, "Drive build and walk store tonight"; bead `context-grabber-cd3c.4` (the walk of 2026-12-13: the iPhone's classes ran on the iPad unless named, the skill's judge crashed on `stages`, and the classes a killed rung never reached read "a mic test on a locked Mac")
- **Spec:** [The store walk on the Mac](../superpowers/specs/2026-11-24-store-walk-design.md)

#### Use Case:
- **As Igor,** wanting to know which features still work as their stories say
- **I want to** have the Mac run every check the stories name, once, and report per story
- **so that** a feature that quietly broke, or a story whose test is gone, shows up as a red I can act on

#### Acceptance Criteria:
- **Scenario:** A Mac store walk reports the checks it reached
- **Given:** a previous walk and no simulator override
- **When:** the agent runs `just walk`
- **Then:** the phone's classes run on the iPhone 17 and the iPad's on the iPad simulator, a red class is reported and the remaining classes still run, and if the simulator times out the report shows where it stopped, preserves completed results and recorded skips, marks unfinished checks killed, exits 2 and keeps the previous walk as the baseline

---

### User Story 1626:

- **Summary:** Every UI test runs once a day while the Mac is idle
- **Status:** implemented in d5f3ea25 and 238a7d3e; verified on the host by `scripts/native/test-nightly-ladder.sh` in `just test`, with every Mac reading stood in for. The schedule is installed by hand (`just nightly-install`).
- **Issues:** bead context-grabber-3rk (Igor approved the daily run, 2026-11-12)

#### Use Case:
- **As Igor,** whose changes each run only the UI test classes they touch
- **I want to** have the whole ladder, every UI test class, run once a day on main when the Mac isn't working
- **so that** a test no recent change picked still runs daily, without slowing anyone's day

#### Acceptance Criteria:
- **Scenario:** The Mac is idle in the night
- **Given:** it is between 1 and 6 in the morning, the Mac is on AC power, its CPU is under 30% busy, no build lane is held, and the full ladder hasn't run today
- **When:** the scheduled check runs
- **Then:** the full ladder climbs on a fresh copy of main, once that day; if anything fails, the failures are written beside the day's log and the run ends with a failure (a checkout that can't reach main writes its reason there and leaves the day to the next check); at any other time it says why it waited and starts nothing

---

### User Story 1629:

- **Summary:** Right before merging, the app is compiled with the branch merged onto main as it is now
- **Status:** implemented in 3f20a7d4; verified on the host rung by scripts/native/test-merged-tip-check.sh in `just test`, and a real run (scripts/native/merged-tip-check.sh) that caught main's MessageBubble `group:` break of 2026-11-24
- **Issues:** #1459 and #1465 broke main's Debug build together, 2026-11-24
- **Spec:** [Story ID reservations](../superpowers/specs/2026-11-22-story-id-reservations-design.md), *The pre-merge check*

#### Use Case:
- **As Igor,** with many agents merging into main at once
- **I want to** have the agent compile the app on its branch merged onto main as main is right now, before it merges
- **so that** two PRs that each pass alone can't land minutes apart and leave main unable to build for every lane and device install

#### Acceptance Criteria:
- **Scenario:** Two branches that only break the build together
- **Given:** one PR changed a view's parameters and merged, and another PR that calls the old way passed its pipeline before that merge
- **When:** the agent runs `just pre-merge` on the second PR immediately before `gh pr merge`
- **Then:** pre-merge ends with a FAIL line naming the compile error and a nonzero exit, and the PR doesn't merge

---

### User Story 1634:

- **Summary:** Every build installed on a device is also on the Cockpit's /builds page, so the page is never behind the devices
- **Status:** implemented in 8db79dfa with BugKit's `ota-upload.sh` (bug-kit bead `bug-a5y`, its PR not merged yet; the hook does nothing until it is in `~/gits/bug-kit`); verified on the host by bug-kit's tests of the uploader and of `deploy-all.sh` with fake Xcode tools, a slow copy and a `tee` pipe; the uploader itself published `audio-debugger-89c1cabb.ipa` and `magic-monitor-2c84beaf.ipa` to /builds on 2026-11-25. The cable hook in `native-run-device` is unverified until the bug-kit PR lands: nothing here ran it, not even a dry run of the uploader against the Debug bundle, and no install was run (an install restarts the app on Igor's devices)
- **Why:** Igor, 2026-11-25 (via Larry): "Why new builds not uploaded", and "And any other updated apps": /builds had only the 06:40 build while newer ones went straight to his devices.
- **Issues:** bead `context-grabber-59m0` (bug-kit `bug-a5y`)
- **Spec:** [Development builds over the air](../superpowers/specs/2026-11-22-ota-builds-design.md), *Every install lands on /builds*

#### Use Case:
- **As Igor,** installing from the Cockpit's /builds page when the Mac can't reach the iPad
- **I want to** find there the build the devices last got
- **so that** the page is never behind what is installed, without anyone remembering to run `just ota`

#### Acceptance Criteria:
- **Scenario:** A network install
- **Given:** BugKit's `ota-upload.sh` is in `~/gits/bug-kit` and BugKit's config names the builds folder
- **When:** `just deploy` installs a commit on one device or more
- **Then:** that installed bundle is copied to /builds as `grabber-<first 8 of the commit>.ipa` in the background, the deploy goes on to its build check without waiting, and its outcome is a line in `~/tmp/agent/notes/ota-uploads.log`

---

### User Story 1635:

- **Summary:** A cable install lands on /builds too
- **Status:** implemented in 8db79dfa with BugKit's `ota-upload.sh` (bug-kit bead `bug-a5y`, its PR not merged yet); unverified here until that PR lands
- **Why:** see story 1634
- **Issues:** bead `context-grabber-59m0` (bug-kit `bug-a5y`)
- **Spec:** [Development builds over the air](../superpowers/specs/2026-11-22-ota-builds-design.md), *Every install lands on /builds*

#### Use Case:
- **As Igor,** installing from the Cockpit's /builds page when the Mac can't reach the iPad
- **I want to** find there the build I just installed over the cable
- **so that** the cable install, which doesn't go through `just deploy`, keeps the page current as well

#### Acceptance Criteria:
- **Scenario:** A cable install
- **Given:** BugKit's `ota-upload.sh` is in `~/gits/bug-kit` and BugKit's config names the builds folder
- **When:** `just native-run-device` installs on the phone or the iPad
- **Then:** the installed bundle is copied to /builds as `grabber-<first 8 of the commit>.ipa` in the background, before the launch, which doesn't wait for it

---

### User Story 1636:

- **Summary:** A commit already on /builds is touched, not copied again
- **Status:** implemented in 8db79dfa with BugKit's `ota-upload.sh` (bug-kit bead `bug-a5y`, its PR not merged yet); unverified here until that PR lands
- **Why:** see story 1634
- **Issues:** bead `context-grabber-59m0` (bug-kit `bug-a5y`)
- **Spec:** [Development builds over the air](../superpowers/specs/2026-11-22-ota-builds-design.md), *Every install lands on /builds*

#### Use Case:
- **As Igor,** installing from the Cockpit's /builds page when the Mac can't reach the iPad
- **I want to** see a reinstalled build as the newest on the page
- **so that** the page shows what the devices last got without a second copy of the same ipa

#### Acceptance Criteria:
- **Scenario:** Already on the page
- **Given:** /builds already has the installed commit's ipa
- **When:** an install finishes
- **Then:** that ipa is touched rather than copied, so it shows as the newest

---

### User Story 1637:

- **Summary:** An uncommitted build goes up under a -dirty name
- **Status:** implemented in 8db79dfa with BugKit's `ota-upload.sh` (bug-kit bead `bug-a5y`, its PR not merged yet); unverified here until that PR lands
- **Why:** see story 1634
- **Issues:** bead `context-grabber-59m0` (bug-kit `bug-a5y`)
- **Spec:** [Development builds over the air](../superpowers/specs/2026-11-22-ota-builds-design.md), *Every install lands on /builds*

#### Use Case:
- **As Igor,** installing from the Cockpit's /builds page when the Mac can't reach the iPad
- **I want to** tell a build made from uncommitted changes from the commit it started at
- **so that** a clean commit's ipa on the page is never replaced by a different build

#### Acceptance Criteria:
- **Scenario:** Uncommitted
- **Given:** the installed build was made from uncommitted changes
- **When:** an install finishes
- **Then:** it goes up as `grabber-<commit>-dirty.ipa`, never under the clean name

---

### User Story 1639:

- **Summary:** An unreachable Cockpit never fails an install
- **Status:** implemented in 8db79dfa with BugKit's `ota-upload.sh` (bug-kit bead `bug-a5y`, its PR not merged yet); unverified here until that PR lands
- **Why:** see story 1634
- **Issues:** bead `context-grabber-59m0` (bug-kit `bug-a5y`)
- **Spec:** [Development builds over the air](../superpowers/specs/2026-11-22-ota-builds-design.md), *Every install lands on /builds*

#### Use Case:
- **As Igor,** installing from the Cockpit's /builds page when the Mac can't reach the iPad
- **I want to** have the install and launch succeed even when /builds can't be reached
- **so that** a copy that fails costs nothing but a line in the log

#### Acceptance Criteria:
- **Scenario:** The Cockpit is unreachable
- **Given:** the copy to /builds fails
- **When:** an install finishes
- **Then:** the install and the launch still succeed, nothing on the page is replaced, and `~/tmp/agent/notes/ota-uploads.log` says the copy failed

---

### User Story 1638:

- **Summary:** A story's link, or a Status line's plain sha, naming a commit the pipeline's rebase replaced is renamed before the merge, not sent to review
- **Status:** implemented in [88bec8be](https://github.com/idvorkin/context-grabber/commit/88bec8be), [612fb481](https://github.com/idvorkin/context-grabber/commit/612fb481); verified on the host rung by `scripts/native/test-story-commits.sh` in `just test`, on a throwaway repository with a bare origin: a branch rebased onto a moved main passes with a note; with the local branch behind the force-pushed one and a file staged, pre-merge renames the link, pushes a commit that changes only the story and leaves the checkout as it was; a detached HEAD at the pushed head renames and pushes to that one branch, which the later steps still judge; and a second run has nothing to rename. A Status line's plain sha in [3bb1fa79](https://github.com/idvorkin/context-grabber/commit/3bb1fa79) (bead context-grabber-fhb9), verified on the host rung by the same test: a plain sha the rebase replaced passes with a note and pre-merge renames and pushes it, leaving ids and hex that match no branch commit alone; with #1679's commits in the clone, it renames c91a83f55 to 3f6e2e83b
- **Issues:** bead context-grabber-zisx, bead context-grabber-fhb9 (a plain-text sha, #1679), bead context-grabber-6ruy (its host check made a commit whose first 9 hex digits were all digits about one run in 70, which by design isn't read as a sha, and failed; the check now uses a sha with a letter and a digit in it)

#### Use Case:
- **As Igor,** with agents that write a story's Status before the pipeline rebases their branch onto a moving main
- **I want to** have a link to a commit the rebase replaced pass the checks and be renamed to the rebased commit right before the merge
- **so that** a rebase no longer costs a review round (#1492, #1498, #1501, #1509 and #1510 each spent one on 2026-11-25), and main still links only commits it has

#### Acceptance Criteria:
- **Scenario:** The branch was rebased after its Status was written
- **Given:** a story links a commit the rebase replaced, or a Status line names one in plain text ("in c91a83f55 (bead …)", which the rebase made 3f6e2e83b), and one commit on the branch carries the same change
- **When:** the host checks run, then `just pre-merge` runs, even from a checkout still behind the rebased branch or on a detached HEAD at its pushed head
- **Then:** the checks pass with a note naming the rebased commit, and pre-merge renames the link or the plain sha on the branch as pushed, pushes that docs-only commit to the branch without touching the checkout and goes on; a link no branch commit matches still fails as before, and a plain sha no branch commit matches is left as it is, since main already carries such shas from before this check

---

### User Story 1900:

- **Summary:** With an App Store Connect key, an over-the-air or TestFlight build signs on a locked Mac
- **Status:** implemented in [595901d9](https://github.com/idvorkin/context-grabber/commit/595901d9), [569bd5e4](https://github.com/idvorkin/context-grabber/commit/569bd5e4), [92475105](https://github.com/idvorkin/context-grabber/commit/92475105), [6e0d4e51](https://github.com/idvorkin/context-grabber/commit/6e0d4e51), [9d52eacf](https://github.com/idvorkin/context-grabber/commit/9d52eacf), [b3fcc01d](https://github.com/idvorkin/context-grabber/commit/b3fcc01d); verified on the host rung by `scripts/native/test-ota.sh` (with a key the export passes all three key flags, the plan names the key, and its ids and path are never printed) and `scripts/native/test-testflight.sh` (with a key, from the environment, the ignored local file, or a worktree's main checkout, the plan names the key and never prints it; a real `--export-only` run against stand-in build tools passes all three flags on both the archive and the export, and a real `--archive-only` run passes them on the archive and runs no App Store export). Proved on the real Mac 2026-12-01 (15:04:59Z): with the screen locked, a keyed development export succeeded with a signed .ipa, and the account was still there after the unlock; BugKit 0.3.21 lets the keyed build start locked and ignores the `Failed to load credentials` line xcodebuild logs for it. `scripts/native/test-testflight.sh` also loads the key under macOS's /bin/bash 3.2.
- **Issues:** Igor, 2026-11-30/12-01: /builds waited all day on a locked Mac; "Let's figure out how to get lock screen signing working".

#### Use Case:
- **As Igor,** who leaves the Mac locked while agents keep building
- **I want to** have `just ota` and `just testflight` sign with an App Store Connect key instead of Xcode's Apple ID
- **so that** new builds reach /builds and TestFlight without me unlocking the Mac

#### Acceptance Criteria:
- **Scenario:** A key is set up
- **Given:** `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_PATH` in the environment or the ignored local file (in a pool slot or other worktree, the main checkout's copy when the slot has none), the key file readable and outside the repository
- **When:** `just ota` or `just testflight` runs, locked or not
- **Then:** every `xcodebuild` that updates provisioning passes the key, the plan says it provisions with the App Store Connect key, the key's ids and path are never printed, and BugKit's guard starts it without waiting for an unlock

### User Story 1904:

- **Summary:** An over-the-air build signs with a Developer-role App Store Connect key, archiving only (story 1900)
- **Status:** implemented in [b3fcc01d](https://github.com/idvorkin/context-grabber/commit/b3fcc01d); verified on the host rung by `scripts/native/test-testflight.sh` (a real `--archive-only` run against stand-in build tools passes all three key flags on the archive and runs no export) and `scripts/native/test-ota.sh` (ota only ever asks testflight for `--archive-only`)
- **Issues:** Igor, 2026-12-01: the first keyed `just ota` on a locked Mac failed in the App Store export (Cloud signing permission error, No signing certificate iOS Distribution, exit 70)

#### Use Case:
- **As Igor,** whose App Store Connect key has the Developer role
- **I want** `just ota` to archive with the key and export development-signed, never making the App Store export
- **so that** a locked Mac still publishes to /builds without a key that can use cloud distribution signing

#### Acceptance Criteria:
- **Scenario:** An over-the-air build with a Developer-role key
- **Given:** a key set up as in story 1900 that can provision but not use cloud distribution signing (Developer role)
- **When:** `just ota` runs
- **Then:** it archives only and exports development-signed, never making the App Store export, so it publishes to /builds; `just testflight`'s App Store export still needs a key whose role allows cloud distribution signing

### User Story 1902:

- **Summary:** Without a usable App Store Connect key, an over-the-air build provisions with Xcode's Apple ID as before
- **Status:** implemented in [595901d9](https://github.com/idvorkin/context-grabber/commit/595901d9), [569bd5e4](https://github.com/idvorkin/context-grabber/commit/569bd5e4); verified on the host rung by `scripts/native/test-ota.sh` (no key: the export runs with no key flags and the plan names Xcode's Apple ID) and `scripts/native/test-testflight.sh` (export only, no key or an unreadable key file: the plan names Xcode's Apple ID)
- **Issues:** Igor, 2026-12-01: lock screen signing (story 1900) must leave a Mac without the key exactly as it was

#### Use Case:
- **As Igor,** on a Mac that has no App Store Connect key set up, or a broken one
- **I want** `just ota` and `just testflight --export-only` to build exactly as they did before the key existed
- **so that** the key is opt-in and a missing or unreadable one never breaks a build

#### Acceptance Criteria:
- **Scenario:** No key, or an unusable one
- **Given:** any of `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_PATH` is missing, or the key file can't be read or sits inside the repository
- **When:** `just ota` or `just testflight --export-only` runs
- **Then:** no key flags come from the recipe, and the plan says it provisions with Xcode's Apple ID unless BugKit's guard finds the Mac-wide key in `~/.config/bug-kit/asc-key.local`; with neither key, a locked Mac waits for an unlock as today

### User Story 1973:

- **Summary:** With an App Store Connect key, a cable or network install signs without Xcode's Apple ID
- **Status:** implemented in 0d68ba9df, 5530aa794, 1bacd7019 (BugKit 0.4.14, bug-kit story 029); verified on the host rung by `scripts/native/test-hot-delivery.sh` (the cable build carries the key right after `-allowProvisioningUpdates` and never prints it; without a key, no key flags) and `scripts/native/test-device-build-check.sh` (deploy hands a usable key to deploy-all in the environment and never prints it; an unreadable key passes none), and on the Mac rung (`just native-build-mac` with BugKit 0.4.14). On the real Mac, 2026-12-14, with Xcode's account list empty: a keyed incremental iPad build of main through the guard succeeded (07:20 UTC-8, cached profiles, unified log showing no account or data-protection keychain read); and `BUILD_LANES=4 just deploy --only ipad` from this branch, with the Mac locked, had BugKit's guard add the key and start at once ("building with the App Store Connect key, not Xcode's Apple ID"), no key value in the output; that run stopped at xcodebuild's destination check because the iPad had gone unavailable
- **Issues:** bead `context-grabber-re6v`; Igor, 2026-12-14: "just use the OTA path and be done". Xcode's account keeps being wiped on the Mac (bug-kit #50, #53; the Mac has saved no app preferences since 12-02), and every install stopped on it
- **Spec:** [Development builds over the air](../superpowers/specs/2026-11-22-ota-builds-design.md), Every install signs with the App Store Connect key

#### Use Case:
- **As Igor,** whose Mac keeps losing Xcode's Apple ID
- **I want** `just native-run-device` and `just deploy` to sign with the App Store Connect key that `just ota` uses
- **so that** new builds reach my phone and iPad without anyone signing in to Xcode again

#### Acceptance Criteria:
- **Scenario:** A key is set up
- **Given:** the key set up as in story 1900, and Xcode's account list empty
- **When:** `just native-run-device` or `just deploy` runs
- **Then:** its build carries the key right after `-allowProvisioningUpdates` and builds incrementally (no archive), the key's ids and path are never printed, and it installs and launches as before

- **Scenario:** No key, or an unusable one
- **Given:** any of the three values missing, or the key file unreadable or inside the repository
- **When:** `just native-run-device` or `just deploy` runs
- **Then:** the recipe adds no key flags and the plan says Xcode's Apple ID unless BugKit's guard finds the Mac-wide key in `~/.config/bug-kit/asc-key.local`, which the guard may still add; with neither key, the build signs with Xcode's Apple ID exactly as before

### User Story 1901:

- **Summary:** A lane that can't lease a slot stops instead of working in the main checkout
- **Status:** implemented in [c859630f](https://github.com/idvorkin/context-grabber/commit/c859630f), [6db78535](https://github.com/idvorkin/context-grabber/commit/6db78535); verified on the host rung by `scripts/native/test-lease-slot.sh` in `just test`, on a throwaway repository with a linked worktree and a stand-in treehouse: a free slot prints its path; a full pool past the wait, an empty answer and the main checkout each print nothing and fail; a slot that frees up within the wait is leased on a retry; a lease that fails twice in a row while a slot is available, or with no treehouse, fails at once, while a slot returned between a failed lease and the status check is leased on the next try; and `build-lane.sh run` and `host-lane.sh run`, each run for real with a stand-in lockf, refuse a command in the main checkout on a branch (and from its subdirectory) without running it, while from main, from a slot or outside a repository the command runs. Amended in [d53a4f90](https://github.com/idvorkin/context-grabber/commit/d53a4f90) (bead `context-grabber-srvp`): "fails at once" is exit 70 with no retrying line, never under 30 s of wall time; the host check moves the wall clock on 600 s during it, and failed so with the old bound. Amended in 5ad2d4c6 (bead `context-grabber-9e5c`): the wait for a free slot is timed by uptime; verified on the host by `scripts/native/test-lease-slot.sh` (a faked 600 s sleep per poll: leased when a slot frees, where the old wait gave up with 75; a full pool still ends with 75)
- **Issues:** bead context-grabber-8w8c; bead `context-grabber-srvp` (2026-12-10: wall-clock speed bounds in the host checks failed under load); bead `context-grabber-9e5c` (2026-12-10, found in the srvp sweep: the wait read wall time, so a Mac asleep ended it at wake)

#### Use Case:
- **As Igor,** running a dozen agent lanes that each lease a treehouse slot for their branch
- **I want** a lease that fails, because every slot is leased, to stop the lane, and branch work refused in the main checkout
- **so that** a lane never checks out, resets or rebases its branch in `~/gits/context-grabber` (it happened twice on 2026-11-26, and both lanes put main back by hand)

#### Acceptance Criteria:
- **Scenario:** Every slot is leased, or the lease lands in the main checkout
- **Given:** a lane leases its slot with `scripts/native/lease-slot.sh <branch>`, and the build and host lanes run its commands
- **When:** no slot frees up before the wait ends, the lease returns nothing, or the path it returns is the main checkout; or a build or host lane is asked to run from the main checkout while it's on a branch other than main, or a detached HEAD
- **Then:** `lease-slot.sh` prints nothing and exits non-zero with a message saying why, and the lane run refuses with a message naming the main checkout and saying to lease a slot; a run from the main checkout on main, such as the lead's `just deploy`, and any run from a slot go ahead as before

### User Story 1915:

- **Summary:** Pulling the logs with nothing named reads only the phone
- **Status:** implemented in [51bf8ffbf](https://github.com/idvorkin/context-grabber/commit/51bf8ffbf) and [450b7e9ec](https://github.com/idvorkin/context-grabber/commit/450b7e9ec); verified on the host rung: `scripts/native/test-pull-logs.sh` (a fake devicectl; the old script read all three devices) and `test-device-build-check.sh`. Not run on a real device
- **Issues:** bead context-grabber-0um2 (since #1616 `just pull-logs` ignored `DEVICE`, read a paired iPad unasked, and a spare iPhone listed first took the phone's folder). Igor, 2026-12-02 (igor2-88g.2014, .2017), for Think a Card: the iPad is read only when asked for, into its own folder

#### Use Case:
- **As Igor,** with an iPhone, an iPad and sometimes a spare phone paired with the Mac
- **I want** `just pull-logs` to read only my phone when it's told nothing
- **so that** another device's logs never pass for my phone's, and my iPad is left alone

#### Acceptance Criteria:
- **Scenario:** Nothing is named
- **Given:** a phone, an iPad and a spare iPhone are paired
- **When:** `just pull-logs` runs
- **Then:** only the phone is read, into `phone/`

### User Story 1916:

- **Summary:** Pulling a named device's logs reads only that device
- **Status:** implemented in [51bf8ffbf](https://github.com/idvorkin/context-grabber/commit/51bf8ffbf) and [450b7e9ec](https://github.com/idvorkin/context-grabber/commit/450b7e9ec); verified on the host rung: `scripts/native/test-pull-logs.sh` (a fake devicectl; the old script read all three devices) and `test-device-build-check.sh`. Not run on a real device
- **Issues:** bead context-grabber-0um2 (since #1616 `just pull-logs` ignored `DEVICE`, read a paired iPad unasked, and a spare iPhone listed first took the phone's folder). Igor, 2026-12-02 (igor2-88g.2014, .2017), for Think a Card: the iPad is read only when asked for, into its own folder

#### Use Case:
- **As Igor,** with an iPhone, an iPad and sometimes a spare phone paired with the Mac
- **I want** to name the device whose logs I want
- **so that** its logs land in the right folder and no other device is touched

#### Acceptance Criteria:
- **Scenario:** A device is named
- **Given:** a phone, an iPad and a spare iPhone are paired
- **When:** `just pull-logs ipad` or `DEVICE=<id> just pull-logs` runs
- **Then:** only that device is read, into `phone/` or `ipad/` by its kind; naming one both ways is refused

### User Story 1917:

- **Summary:** Logs and crashes come even when the device has no bug report
- **Status:** implemented in [51bf8ffbf](https://github.com/idvorkin/context-grabber/commit/51bf8ffbf) and [450b7e9ec](https://github.com/idvorkin/context-grabber/commit/450b7e9ec); verified on the host rung: `scripts/native/test-pull-logs.sh` (a fake devicectl; the old script read all three devices) and `test-device-build-check.sh`. Not run on a real device
- **Issues:** bead context-grabber-0um2 (since #1616 `just pull-logs` ignored `DEVICE`, read a paired iPad unasked, and a spare iPhone listed first took the phone's folder). Igor, 2026-12-02 (igor2-88g.2014, .2017), for Think a Card: the iPad is read only when asked for, into its own folder

#### Use Case:
- **As Igor,** with an iPhone, an iPad and sometimes a spare phone paired with the Mac
- **I want** the logs of a device that has never filed a report
- **so that** a crash or a quiet bug can still be looked into

#### Acceptance Criteria:
- **Scenario:** No report yet
- **Given:** a reachable phone with logs and crash files and no bug report
- **When:** `just pull-logs` runs
- **Then:** its logs and crash files are copied

### User Story 1918:

- **Summary:** Old files on the Mac never pass for this pull's
- **Status:** implemented in [51bf8ffbf](https://github.com/idvorkin/context-grabber/commit/51bf8ffbf), [450b7e9ec](https://github.com/idvorkin/context-grabber/commit/450b7e9ec) and [b99cef4cb](https://github.com/idvorkin/context-grabber/commit/b99cef4cb); verified on the host rung: `scripts/native/test-pull-logs.sh` (a fake devicectl; the old script read all three devices) and `test-device-build-check.sh`. Not run on a real device
- **Issues:** bead context-grabber-0um2 (since #1616 `just pull-logs` ignored `DEVICE`, read a paired iPad unasked, and a spare iPhone listed first took the phone's folder). Igor, 2026-12-02 (igor2-88g.2014, .2017), for Think a Card: the iPad is read only when asked for, into its own folder

#### Use Case:
- **As Igor,** with an iPhone, an iPad and sometimes a spare phone paired with the Mac
- **I want** a pull to show only what it copied
- **so that** I'm never told about an old report or an old log as if it were new

#### Acceptance Criteria:
- **Scenario:** An old pull's files are still there
- **Given:** files from an earlier pull, and a phone with no report file or that can't be reached
- **When:** `just pull-logs` runs
- **Then:** the old report isn't listed, the old logs and crash files stay on the Mac but aren't counted, and a phone that can't be reached is named as that

### User Story 1919:

- **Summary:** The check after an install reads only the devices that took the build
- **Status:** implemented in [51bf8ffbf](https://github.com/idvorkin/context-grabber/commit/51bf8ffbf), [450b7e9ec](https://github.com/idvorkin/context-grabber/commit/450b7e9ec) and [b99cef4cb](https://github.com/idvorkin/context-grabber/commit/b99cef4cb); verified on the host rung: `scripts/native/test-pull-logs.sh` (a fake devicectl; the old script read all three devices) and `test-device-build-check.sh`. Not run on a real device
- **Issues:** bead context-grabber-0um2 (since #1616 `just pull-logs` ignored `DEVICE`, read a paired iPad unasked, and a spare iPhone listed first took the phone's folder). Igor, 2026-12-02 (igor2-88g.2014, .2017), for Think a Card: the iPad is read only when asked for, into its own folder

#### Use Case:
- **As Igor,** with an iPhone, an iPad and sometimes a spare phone paired with the Mac
- **I want** `just deploy` to check the device it just installed on
- **so that** it never waits on, or reads, another device

#### Acceptance Criteria:
- **Scenario:** An install on one device
- **Given:** `DEVICE` names the phone in the shell
- **When:** `just deploy --only ipad` installs on the iPad
- **Then:** its check pulls the iPad's logs and no other device's; if it ends without a MATCH, the last pull's error is shown, with no device id

---

### User Story 1920:

- **Summary:** Tracing goes to my Cockpit's collector unless I change it
- **Status:** implemented in [022ef45a0](https://github.com/idvorkin/context-grabber/commit/022ef45a0) and [d7499ca5f](https://github.com/idvorkin/context-grabber/commit/d7499ca5f) with BugKit 0.4.1's tracing; a simulator or Mac build sending only to a test's collector in [6b5566126](https://github.com/idvorkin/context-grabber/commit/6b5566126); the default became the Cockpit's host on port 8318 in [2ad0b37cf](https://github.com/idvorkin/context-grabber/commit/2ad0b37cf) (bead context-grabber-9q7x; until 2026-12-04 Igor's own builds carried an address from a private file, now removed). Host: `TraceSettingTests` (only https or this device counts, a test build ignores the saved and default address); the default address moved into BugKit 0.4.3's TraceCollector (bead context-grabber-jh9z, no behaviour change), whose `bug-kit:TraceCollectorTests` hold the port-8318 cases. The iPad simulator's launches name their collector through a test hook, so the default at the next launch is still to check on the phone.
- **Spec:** [Tracing](../superpowers/specs/2026-12-03-tracing-design.md)

#### Use Case:
- **As someone** who wants slow steps found and fixed
- **I want to** have the app's steps go to the collector on my own Cockpit's machine without setting anything
- **so that** slow steps show up while I can still point tracing elsewhere or turn it off

#### Acceptance Criteria:
- **Scenario:** Tracing goes to my Cockpit's collector by default
- **Given:** no tracing address is saved and the app has a Cockpit address
- **When:** I open the app and send a message
- **Then:** the steps go to the Cockpit's host on port 8318, and Settings shows that address and *On*

- **Scenario:** A test build never sends to my collector
- **Given:** a simulator or Mac build, with a saved or default tracing address
- **When:** a launch names no collector for the test
- **Then:** no request goes to a collector, and a launch that names one sends only there

---

### User Story 1910:

- **Summary:** An address I set or clear wins over the Cockpit default
- **Status:** implemented in [2ad0b37cf](https://github.com/idvorkin/context-grabber/commit/2ad0b37cf) (bead context-grabber-9q7x). Host: `bug-kit:TraceCollectorTests` since BugKit 0.4.3 (a saved address wins over the default, a cleared address stays cleared; bead context-grabber-jh9z, no behaviour change). The saved setting at the next launch is still to check on the phone.
- **Spec:** [Tracing](../superpowers/specs/2026-12-03-tracing-design.md)

#### Use Case:
- **As someone** who wants slow steps found and fixed
- **I want to** have the address I typed, or my clearing it, win over the Cockpit default
- **so that** I can point tracing elsewhere or turn it off

#### Acceptance Criteria:
- **Scenario:** An address I set or clear wins
- **Given:** I typed another collector address, or cleared it
- **When:** I open the app and send a message
- **Then:** the steps go only to the address I typed, or, cleared, to no collector

---

### User Story 1911:

- **Summary:** No Cockpit address means no tracing
- **Status:** implemented in [2ad0b37cf](https://github.com/idvorkin/context-grabber/commit/2ad0b37cf) (bead context-grabber-9q7x). Host: `bug-kit:TraceCollectorTests` since BugKit 0.4.3 (an empty, invalid or non-https Cockpit gives no default address; bead context-grabber-jh9z, no behaviour change).
- **Spec:** [Tracing](../superpowers/specs/2026-12-03-tracing-design.md)

#### Use Case:
- **As someone** who wants slow steps found and fixed
- **I want to** have tracing off when the app has no Cockpit to derive a collector from
- **so that** the app never sends my steps to a guessed address

#### Acceptance Criteria:
- **Scenario:** No Cockpit, no tracing
- **Given:** no tracing address is saved and the app has no Cockpit address
- **When:** I open the app and send a message
- **Then:** no request goes to a collector

---

### User Story 1921:

- **Summary:** A step I wait for shows in the trace viewer
- **Status:** implemented in [022ef45a0](https://github.com/idvorkin/context-grabber/commit/022ef45a0) and [d7499ca5f](https://github.com/idvorkin/context-grabber/commit/d7499ca5f) with BugKit 0.4.1's tracing; only the list reads Igor waits for timed in [6b5566126](https://github.com/idvorkin/context-grabber/commit/6b5566126), the watch's failed read logged once a spell in [bc619252a](https://github.com/idvorkin/context-grabber/commit/bc619252a). iPad simulator, 2026-12-03, against Jaeger 2.23.0: one launch made app.launch, the chat list read chat.list and a sent message chat.send with the Cockpit's 200 and its size; the fake Cockpit got `traceparent` on GET /chat and POST /chat and on nothing else (`/asks`). Host: `TraceSettingTests` (a send under a Cockpit at a sub-path is timed; only launch, open, pull and retry list reads are timed). Larry's collector and the phone are still to check.
- **Spec:** [Tracing](../superpowers/specs/2026-12-03-tracing-design.md)

#### Use Case:
- **As someone** who wants slow steps found and fixed
- **I want to** have the steps I wait for show in the trace viewer
- **so that** the slow one can be found and fixed

#### Acceptance Criteria:
- **Scenario:** A step I wait for shows in the trace viewer
- **Given:** a tracing address is set
- **When:** I send a message and the Cockpit answers
- **Then:** one send step goes to the collector with its time and the Cockpit's answer code

- **Scenario:** Only a list read I wait for is timed
- **Given:** a tracing address is set
- **When:** the list is read after a send, on coming back to the app, for the watch or in the background
- **Then:** no list step goes to the collector, and a failed read is in the session log

---

### User Story 1922:

- **Summary:** A trace carries nothing I wrote
- **Status:** implemented in [022ef45a0](https://github.com/idvorkin/context-grabber/commit/022ef45a0) and [d7499ca5f](https://github.com/idvorkin/context-grabber/commit/d7499ca5f) with BugKit 0.4.1's tracing. iPad simulator, 2026-12-03: the traces Jaeger kept held only the method, route, status and size, and none of the message's words. BugKit's own check refuses text made while the app runs.
- **Spec:** [Tracing](../superpowers/specs/2026-12-03-tracing-design.md)

#### Use Case:
- **As someone** who wants slow steps found and fixed
- **I want to** have traces carry nothing I wrote
- **so that** my words stay private

#### Acceptance Criteria:
- **Scenario:** A trace carries nothing I wrote
- **Given:** a tracing address is set
- **When:** I send a message with a file
- **Then:** what goes to the collector holds none of the message's words, the file's name or the thread's key

---

### User Story 1923:

- **Summary:** A collector out of reach changes nothing
- **Status:** implemented in [022ef45a0](https://github.com/idvorkin/context-grabber/commit/022ef45a0) and [d7499ca5f](https://github.com/idvorkin/context-grabber/commit/d7499ca5f) with BugKit 0.4.1's tracing. iPad simulator, 2026-12-03: with a collector that refused, and one that took the connection and never answered, the message was sent, no error event was logged and no report was made. The phone is still to check.
- **Spec:** [Tracing](../superpowers/specs/2026-12-03-tracing-design.md)

#### Use Case:
- **As someone** who wants slow steps found and fixed
- **I want to** have the app work the same when the collector is out of reach
- **so that** tracing never gets in my way

#### Acceptance Criteria:
- **Scenario:** A collector out of reach changes nothing
- **Given:** a tracing address is set and the collector does not answer
- **When:** I send a message
- **Then:** the message goes as it does without tracing, and no error or report appears

### User Story 1905:

- **Summary:** A saved view edit shows in the running simulator app in about two seconds
- **Status:** implemented in [c0d6d2cb](https://github.com/idvorkin/context-grabber/commit/c0d6d2cb), [7d276dba](https://github.com/idvorkin/context-grabber/commit/7d276dba), [669581d96](https://github.com/idvorkin/context-grabber/commit/669581d96), [d8b3e8b96](https://github.com/idvorkin/context-grabber/commit/d8b3e8b96), [08e596b4](https://github.com/idvorkin/context-grabber/commit/08e596b4) (the host check's waits); verified on the host rung by `scripts/native/test-hot.sh`; on the iPhone 17 simulator (2026-12-04, each case a fresh session): a plain edit, a ContextCore edit, an untouched App file, two files together, an enum case and a new generic each 0 with the screen already changed; edit to screen median 1.93 s over 8 runs
- **Issues:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025), bead context-grabber-8eyz; bead context-grabber-bxdi (a file moved between ContextCore's modules); bead context-grabber-4ytu (its host check gave a session 30 s to say ready, and a first session under load took longer: the waits are now a hang guard, and a session that ends without ready fails at once)

#### Use Case:
- **As Igor,** whose agents check screens in the simulator
- **I want** to see an edit in the app that is already running
- **so that** a look at a screen costs two seconds, not fifteen

#### Acceptance Criteria:
- **Scenario:** An edit that can reload
- **Given:** `just hot` is up and a view in the app is edited
- **When:** `just hot-wait` runs
- **Then:** it exits 0 once the redrawn screen is displayed, naming the files; with several files saved together, only when
  each one's own last save is displayed

### User Story 1906:

- **Summary:** An edit that does not compile says where
- **Status:** implemented in [c0d6d2cb](https://github.com/idvorkin/context-grabber/commit/c0d6d2cb), [7d276dba](https://github.com/idvorkin/context-grabber/commit/7d276dba); verified on the host rung by `scripts/native/test-hot.sh`; on the iPhone 17 simulator (2026-12-04, each case a fresh session): a compile error 1 with file:line
- **Issues:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025), bead context-grabber-8eyz

#### Use Case:
- **As Igor,** whose agents check screens in the simulator
- **I want** the file, the line and the error
- **so that** an agent fixes it without reading a build log

#### Acceptance Criteria:
- **Scenario:** An edit with an error
- **Given:** `just hot` is up and a file no longer compiles
- **When:** `just hot-wait` runs
- **Then:** it exits 1 with each error as file:line, and the app keeps running what it had

### User Story 1907:

- **Summary:** An edit hot reload cannot show asks for a rebuild
- **Status:** implemented in [c0d6d2cb](https://github.com/idvorkin/context-grabber/commit/c0d6d2cb), [7d276dba](https://github.com/idvorkin/context-grabber/commit/7d276dba); verified on the host rung by `scripts/native/test-hot.sh`; on the iPhone 17 simulator (2026-12-04, each case a fresh session): a class that grew after a warm edit, one save, 3 "a type's layout changed", the app alive
- **Issues:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025), bead context-grabber-8eyz

#### Use Case:
- **As Igor,** whose agents check screens in the simulator
- **I want** to be told when the running app cannot take an edit
- **so that** a screen is never trusted that does not have it

#### Acceptance Criteria:
- **Scenario:** A class that grew, a new or removed file, nothing replaced, or no screen to show it
- **Given:** `just hot` is up and such an edit is saved
- **When:** `just hot-wait` runs
- **Then:** it exits 3 and says which file needs a rebuild and why; after a class that grew, so does every later edit

### User Story 1908:

- **Summary:** Ending hot reload leaves nothing of it running or installed
- **Status:** implemented in [c0d6d2cb](https://github.com/idvorkin/context-grabber/commit/c0d6d2cb), [7d276dba](https://github.com/idvorkin/context-grabber/commit/7d276dba); verified on the host rung by `scripts/native/test-hot.sh`; on the iPhone 17 simulator (2026-12-04, each case a fresh session): stop during the build 0 with nothing left running and the normal app still installed; stop after a session put the normal app back over the hot one, a marker in its data kept
- **Issues:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025), bead context-grabber-8eyz

#### Use Case:
- **As Igor,** whose agents check screens in the simulator
- **I want** one command to end it
- **so that** the build lane and the simulator go back to the other lanes

#### Acceptance Criteria:
- **Scenario:** Stopping
- **Given:** `just hot` is building, warming up or up
- **When:** `just hot-stop` runs
- **Then:** when it returns the app and the session are gone, the normal app is back with its data, and it exits 0; with no
  normal app to put back, or anything else left, it says so and exits 1, and it never erases data

### User Story 1909:

- **Summary:** No device or upload build carries hot reload
- **Status:** implemented in [c0d6d2cb](https://github.com/idvorkin/context-grabber/commit/c0d6d2cb), [3fef390d](https://github.com/idvorkin/context-grabber/commit/3fef390d), [7d276dba](https://github.com/idvorkin/context-grabber/commit/7d276dba); verified on the host rung by `scripts/native/test-hot.sh` and `scripts/native/test-hot-delivery.sh` (deploy's `deploy-all.sh` is a stand-in there); the check on the hot app (fails) and normal Debug and Release simulator builds (pass); `just hot-package-check` 19 of 19 on build 4391's development package; the device build's phase on unsigned generic iOS builds (`just hot-device-check`: plain passes, hot-linked fails naming all five bundles). No signed device build, install, upload or TestFlight run was made. Amended in [d53a4f90](https://github.com/idvorkin/context-grabber/commit/d53a4f90) (bead `context-grabber-srvp`): the delivery check waits up to 300 s for the upload, a guard only a hang reaches, not 5 s; with the stand-in upload slowed by 7 s the old wait failed and the new one passes
- **Issues:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025), bead context-grabber-8eyz; bead `context-grabber-srvp` (2026-12-10: wall-clock speed bounds in the host checks failed under load)

#### Use Case:
- **As Igor,** whose phone runs what the Mac builds
- **I want** every build for a device or an upload checked for hot reload before it goes anywhere
- **so that** a tool for looking never ships

#### Acceptance Criteria:
- **Scenario:** A build that carries it
- **Given:** an app linked for hot reload, carrying its library, or that can't be checked
- **When:** `just ota`, `just testflight`, `just deploy` or `just native-run-device` has built it
- **Then:** the check fails and names what it found, and nothing is installed, exported, copied or uploaded

### User Story 1925:

- **Summary:** A second hot reload session in one checkout is refused
- **Status:** implemented in [7d276dba](https://github.com/idvorkin/context-grabber/commit/7d276dba), [c0d6d2cb3](https://github.com/idvorkin/context-grabber/commit/c0d6d2cb3); verified on the host rung by `scripts/native/test-hot.sh` (a second start refused during the build and while up, on stand-ins for Xcode and the simulator)
- **Issues:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025), bead context-grabber-8eyz

#### Use Case:
- **As Igor,** whose agents share one checkout's simulator lanes
- **I want** only one hot reload session in a checkout at a time
- **so that** two sessions never fight over one app, its logs and its simulator

#### Acceptance Criteria:
- **Scenario:** A second start
- **Given:** `just hot` is building or up
- **When:** `just hot` runs again in that checkout
- **Then:** it is refused

### User Story 1926:

- **Summary:** No account credential from the hot build reaches a log or the screen
- **Status:** implemented in [7d276dba](https://github.com/idvorkin/context-grabber/commit/7d276dba); verified on the host rung by `scripts/native/test-hot.sh` (a fake token printed by a stand-in Xcode on a build that passes, fails or is stopped is on no log and not on the screen; the logs are 0600); on the iPhone 17 simulator (2026-12-04): the hot build's logs 0600
- **Issues:** Igor, 2026-12-03 (Cockpit thread igor2-88g.2025), bead context-grabber-8eyz

#### Use Case:
- **As Igor,** whose Mac's Xcode is signed into his Apple account
- **I want** the hot build's output kept free of account tokens
- **so that** a log an agent reads or shares never carries them

#### Acceptance Criteria:
- **Scenario:** An account credential in a build's output
- **Given:** Xcode prints an account token during the hot build
- **When:** the build passes, fails or is stopped
- **Then:** the token is in no hot reload log and not on the screen, and only the owner can read the logs

### User Story 1927:

- **Summary:** A bead's steps are one trace in the trace viewer
- **Status:** implemented in [63c4f3a14](https://github.com/idvorkin/context-grabber/commit/63c4f3a14) and [2d418aa07](https://github.com/idvorkin/context-grabber/commit/2d418aa07); host: `scripts/native/test-span.py` (the trace id from the bead, the parent from `SPAN_PARENT` or the bead's top span, a nested wrap under its parent). On this Mac, 2026-12-04: `just native-lint` wrapped for the bead landed in its trace in the trace viewer, its host slot's span under it and it under the bead's top span. Larry's Linux and wasm spans in the same trace are his to show
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor via Larry, 2026-12-04 07:04, bead context-grabber-30h7

#### Use Case:
- **As Igor,** who wants to see where a feature's time goes
- **I want** every step for one bead, on the Mac and on Larry's machine, in one trace, nested as they ran
- **so that** I can watch a feature go from request through review, builds and tests to merge and install

#### Acceptance Criteria:
- **Scenario:** Steps for one bead on two machines
- **Given:** a collector is set and a bead is named
- **When:** a step runs on the Mac, another runs inside it, and a third runs on another machine for the same bead
- **Then:** all three are in that bead's trace, the inner one under the step it ran in and the others under the bead's top span

### User Story 1928:

- **Summary:** A traced step ends as it would untraced
- **Status:** implemented in [63c4f3a14](https://github.com/idvorkin/context-grabber/commit/63c4f3a14) and [2d418aa07](https://github.com/idvorkin/context-grabber/commit/2d418aa07), then [85b721fe5](https://github.com/idvorkin/context-grabber/commit/85b721fe5) and [a5ffbe325](https://github.com/idvorkin/context-grabber/commit/a5ffbe325) (bead context-grabber-qzxq); host: `scripts/native/test-span.py` (output and exit code through with the collector up, refusing, or 30 s slow, which the wrapper doesn't wait for; a stopped command, stopped once it is running, exits 143; 200 runs 40 at a time on the Mac, 2026-12-08: the old check failed 14, the new none)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor via Larry, 2026-12-04 07:04, bead context-grabber-30h7; bead context-grabber-qzxq (its host check's slow-collector request, still asleep when the wrapper had given up on it, landed in a later check under load and wrote to a closed socket; the check's collector now keeps each request to the check it arrived in; and its stop check came 0.5 s in, before the wrapper had set its signal handlers, which it set only after starting the command: the wrapper now sets them first, and the check stops it once the command is running)

#### Use Case:
- **As an agent** running a build lane
- **I want** a traced step's output and exit code unchanged, whatever the collector does
- **so that** tracing never fails or stalls a build, a test or a merge

#### Acceptance Criteria:
- **Scenario:** The collector is down or slow
- **Given:** a bead is named and the collector refuses or never answers
- **When:** a step runs and exits with any code
- **Then:** its output and exit code are the step's own, and it ends within about 2 seconds of the step

### User Story 1914:

- **Summary:** A traced step stopped as it starts still stops its command
- **Status:** implemented in [a5ffbe325](https://github.com/idvorkin/context-grabber/commit/a5ffbe325) (bead context-grabber-qzxq: the wrapper sets its signal handlers before it starts the command); host: `scripts/native/test-span.py`'s stop check, which stops the wrapper once its command is running (exit 143); the moment before the command is running has no deterministic host check (split from story 1928, bead context-grabber-u74d)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** bead context-grabber-qzxq; bead context-grabber-u74d

#### Use Case:
- **As an agent** running a build lane
- **I want** a traced step stopped at any moment to stop its command and exit as the command did
- **so that** stopping a build or a test never leaves its command running or reports the wrong exit

#### Acceptance Criteria:
- **Scenario:** The step is stopped as it starts
- **Given:** a bead is named, so the step runs traced
- **When:** the step is stopped as it starts, before its command is running
- **Then:** the command is stopped too, and the wrapper exits as the command did

### User Story 1929:

- **Summary:** Nothing is traced without a bead
- **Status:** implemented in [63c4f3a14](https://github.com/idvorkin/context-grabber/commit/63c4f3a14) and [2d418aa07](https://github.com/idvorkin/context-grabber/commit/2d418aa07); host: `scripts/native/test-span.py` (no bead or no collector: nothing sent, the command exec'd as is)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor via Larry, 2026-12-04 07:04, bead context-grabber-30h7

#### Use Case:
- **As Igor,** whose repo is public and whose gate runs the same recipes
- **I want** steps run without a bead, or on a machine with no collector set, to send nothing
- **so that** only the work I asked to watch reaches the collector, and its address never enters the repo

#### Acceptance Criteria:
- **Scenario:** A step with no bead named
- **Given:** a collector is set
- **When:** a step runs with no bead named
- **Then:** nothing is sent and the step runs as it would unwrapped

### User Story 1947:

- **Summary:** After a merge, its bead's trace shows where the PR's minutes went
- **Status:** implemented in [77f1c3354](https://github.com/idvorkin/context-grabber/commit/77f1c3354); host: `scripts/native/test-span.py` (a fixture run reported as nested steps, rounds, agent turns, the test command, parked spells and the merge, once, with no intent text; `--wait` sends once the run ends). On this Mac, 2026-12-13: the runs since 12-10 backfilled, e.g. bead context-grabber-riki's (PR #1779) trace in the viewer with its three review rounds, test command and turns, parked spells, CI and installs
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 ("yes, both"), bead context-grabber-vlnk

#### Use Case:
- **As Igor,** who wants to know why a PR takes 25 minutes
- **I want** each merged PR's pipeline run in its bead's trace: every step, every review round, every agent turn and
  every spell parked on a decision, timed as they ran
- **so that** I can see whether review, the test command, the test turn, the document step or waiting on me ate the time

#### Acceptance Criteria:
- **Scenario:** A PR merges after a two-round review
- **Given:** a collector is set and the pipeline run for a branch ending in a known bead had two review rounds, a test
  command then a test turn, and a parked wait between the rounds
- **When:** the merge check runs and the run then ends
- **Then:** the bead's trace holds the run, its steps, both rounds, each agent turn, the test command and the parked
  wait, each under the one it ran in and each once, even when the merge check runs twice
- **And:** no span carries the intent, findings, prompts or diffs

### User Story 1948:

- **Summary:** A step finds its bead from the branch or the pipeline run
- **Status:** implemented in [77f1c3354](https://github.com/idvorkin/context-grabber/commit/77f1c3354); host: `scripts/native/test-span.py` (the branch's tail known to bd, a pipeline checkout's run's intent, nothing on main, a host slot traced with no `BEAD`)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** bead context-grabber-vlnk (no spans reached the store from 2026-12-10 10:41: the bead was only ever named
  by hand, `export BEAD=…`, and from that day the lanes stopped naming it)

#### Use Case:
- **As Igor,** watching the trace viewer
- **I want** a lane's builds and host tests traced to the bead its branch is for, with no one naming the bead
- **so that** the traces don't stop when an agent forgets a line

#### Acceptance Criteria:
- **Scenario:** No bead named
- **Given:** a collector is set and no bead is named
- **When:** a host slot's job runs on a branch ending in a bead the tracker knows, or in the gate's checkout of a run
  whose intent names a bead
- **Then:** its span is in that bead's trace
- **And:** on main, or on a branch with no bead in its name or its run's intent, nothing is sent

### User Story 1949:

- **Summary:** The gate's own checkouts find the collector
- **Status:** implemented in [77f1c3354](https://github.com/idvorkin/context-grabber/commit/77f1c3354); host: `scripts/native/test-span.py` (span.py in a fixture pipeline checkout sends to the main checkout's collector)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** bead context-grabber-vlnk (the pipeline's checkouts under its own folder found no collector file, so its
  test step's host slots sent nothing)

#### Use Case:
- **As Igor,** whose gate runs `just test` in its own checkout of the branch
- **I want** that checkout to find the collector the main checkout names
- **so that** the gate's host tests land in the bead's trace like a lane's

#### Acceptance Criteria:
- **Scenario:** A step in the gate's checkout
- **Given:** the main checkout names a collector and the gate's checkout has no collector file of its own
- **When:** a step there sends a span
- **Then:** it goes to the main checkout's collector

### User Story 1950:

- **Summary:** An install lands in the trace of every PR it brought to the device
- **Status:** implemented in [77f1c3354](https://github.com/idvorkin/context-grabber/commit/77f1c3354); host: `scripts/native/test-span.py` (two merges since the device's last install: one moment in each PR's trace; with `BEAD`, one in its). On this Mac, 2026-12-13: the 16:13 phone and iPad installs of 457ad9a46 landed in context-grabber-riki's trace; changed in [bc049201b](https://github.com/idvorkin/context-grabber/commit/bc049201b): an install is its own trace (story 1962)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (merges and installs in the same tool, so lead time reads there), bead context-grabber-vlnk

#### Use Case:
- **As Igor,** reading lead time in the trace viewer
- **I want** each install on a device to show in the trace of every PR it carried there
- **so that** one trace runs from a feature's first step to the moment it reached my phone

#### Acceptance Criteria:
- **Scenario:** An install of main after two merges
- **Given:** a collector is set, no bead is named, and two PRs merged since that device's previous install
- **When:** the install is recorded
- **Then:** the install is its own trace (story 1962), with one span for each PR, tagged with the PR and linked to
  its trace (its bead's, else its repo and branch's)
- **And:** a PR's own trace ends at its merge

### User Story 1952:

- **Summary:** An agent turn in the trace shows its tool calls and the model's time between them
- **Status:** implemented in [662b03135](https://github.com/idvorkin/context-grabber/commit/662b03135); host: `scripts/native/test-span.py` (fixture codex and claude transcripts: tool calls by program, model time between, the fallback named, no argument sent). On this Mac, 2026-12-13: PR #1779's run in context-grabber-riki's trace, no gap over 15 s inside a step; then [e2394b814](https://github.com/idvorkin/context-grabber/commit/e2394b814) (bead context-grabber-wj0u; host: an argv list and a continued command name only their programs)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the first traces were too coarse and too generically named), bead context-grabber-ctcr; bead context-grabber-wj0u (an argv-list or continued command put an argument in a tool call's name)

#### Use Case:
- **As Igor,** looking at a 20-minute review round
- **I want** each agent turn broken into its tool calls and thinking time, with a quota fallback plain
- **so that** no stretch over about 15 seconds is a mystery

#### Acceptance Criteria:
- **Scenario:** A codex turn that ran commands, and a codex turn that failed and fell back to claude
- **Given:** the agents' transcripts are on the Mac
- **When:** the run is reported
- **Then:** each turn holds its tool calls, named by the programs they ran, and the model's time between them
- **And:** the failed turn's name says it fell back to claude, and claude's says it was the fallback
- **And:** no command argument, prompt or finding text is in any span

### User Story 1953:

- **Summary:** Every span in a run's trace is named for what it was
- **Status:** implemented in [662b03135](https://github.com/idvorkin/context-grabber/commit/662b03135); host: `scripts/native/test-span.py` (the run, rounds, parked spells, test command, CI and merge by name). On this Mac, 2026-12-13: PR #1779's run in the viewer; then [e2394b814](https://github.com/idvorkin/context-grabber/commit/e2394b814) (bead context-grabber-v9id; host: a PR newer than the cache keeps its title)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the first traces were too coarse and too generically named), bead context-grabber-ctcr; bead context-grabber-v9id (a PR opened after the hour's title cache was named for its branch)

#### Use Case:
- **As Igor,** reading the waterfall
- **I want** the run named for its PR, rounds for their fixes, parked spells for their gate, findings and who answered
- **so that** the trace reads without clicking each span

#### Acceptance Criteria:
- **Scenario:** A run with two review rounds, a test command, a fallback and a CI wait
- **Given:** the run's PR has a title
- **When:** the run is reported
- **Then:** the run is "#<n> <title>", the rounds say how many findings they fixed and left, each parked spell names
  its gate, its findings' severities, the answer and who gave it, the test command its check count, and CI what it
  waited on
- **And:** step, round and gate are tags too, so a search still finds them

### User Story 1954:

- **Summary:** Every repo's past pipeline runs are in the trace store, once
- **Status:** implemented in [662b03135](https://github.com/idvorkin/context-grabber/commit/662b03135); host: `scripts/native/test-span.py` (two repos, a second backfill sends nothing); then [7a6fb9c3b](https://github.com/idvorkin/context-grabber/commit/7a6fb9c3b) (bead context-grabber-yg5d: each transcript parsed once, about 70 runs a minute on this Mac, 2026-12-13, against about one before)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the first traces were too coarse and too generically named), bead context-grabber-ctcr; bead context-grabber-yg5d (the backfill took about a minute a run)

#### Use Case:
- **As Igor,** who wants to look back right away
- **I want** every run the gate still remembers, in every repo, sent once
- **so that** I can compare PRs across my apps without waiting for new ones

#### Acceptance Criteria:
- **Scenario:** A backfill run twice
- **Given:** the gate holds ended runs in two repos, one with no bead
- **When:** the backfill runs, then runs again
- **Then:** each run is sent once, under its bead's trace or one named for its repo and branch, with a count per repo
- **And:** the second backfill sends nothing

### User Story 1955:

- **Summary:** A host slot's span names its check and its wait for a slot
- **Status:** implemented in [662b03135](https://github.com/idvorkin/context-grabber/commit/662b03135); host: `scripts/native/test-span.py` (a slot held by another job: the wait, then "host slot: true")
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the first traces were too coarse and too generically named), bead context-grabber-ctcr

#### Use Case:
- **As Igor,** looking at `just test` inside a pipeline run
- **I want** each check's span named for what it ran, after the time it waited for a host slot
- **so that** I can tell slow checks from a busy Mac

#### Acceptance Criteria:
- **Scenario:** A check waits for a busy slot
- **Given:** a bead is found and every host slot is busy
- **When:** a check takes a slot once one frees
- **Then:** a "waiting for a host slot" span covers the wait, and the check's span is named "host slot: <what it ran>"

### User Story 1958:

- **Summary:** A PR's trace says its verdict, and work, waiting and idle draw in different colours
- **Status:** implemented in [bc049201b](https://github.com/idvorkin/context-grabber/commit/bc049201b); host: `scripts/native/test-span.py` (services by kind and the verdict as the run's name; on this Mac, 2026-12-13, a dry run of PR #1779 read "3h33 = 32m work + 1h54 merge wait + 56m idle + 10m gates")
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the design review: 183 of PR #1779's 214 minutes were waiting, drawn as work), bead context-grabber-19i4

#### Use Case:
- **As Igor,** opening a slow PR's trace
- **I want** the run named with where its time went, and waiting, idle and work in their own colours
- **so that** I see the answer before I click anything

#### Acceptance Criteria:
- **Scenario:** A PR's trace says its verdict, and work, waiting and idle draw in different colours
- **Given:** PR #1779's run, 214 minutes with a long merge wait and the Mac asleep
- **When:** its run is reported
- **Then:** the run's name is "#1779 <title> · <total> = <work> work + <merge wait> merge wait + <idle> idle + <gates> gates"
- **And:** gates, the merge wait and queues are in the wait service, sleeps and silences in idle, agent calls in codex or claude, commands and checks in check

### User Story 1959:

- **Summary:** An agent call shows each model call with its tokens and each command with its exit code
- **Status:** implemented in [bc049201b](https://github.com/idvorkin/context-grabber/commit/bc049201b); host: `scripts/native/test-span.py` (a chat span per model call with its tokens, an execute_tool span per command with its exit code, from fixture codex and claude transcripts); [8b9e9bebd](https://github.com/idvorkin/context-grabber/commit/8b9e9bebd): parallel tool calls in one codex response are one model call with one usage record
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the design review: 183 of PR #1779's 214 minutes were waiting, drawn as work), bead context-grabber-19i4

#### Use Case:
- **As Igor,** looking inside a review round
- **I want** one span per model call with its model and tokens, and one per command with its exit code
- **so that** I can see which turn burned the tokens and which command failed

#### Acceptance Criteria:
- **Scenario:** An agent call shows each model call with its tokens and each command with its exit code
- **Given:** a codex call that ran an exec script of three commands, and a claude call with two replies
- **When:** the run is reported
- **Then:** the codex call holds `chat <model> #n` spans with input, output and cache-read tokens, and one `execute_tool` span per command with its exit code
- **And:** a command that exited non-zero is red, and no argument, prompt or output text is in any span

### User Story 1960:

- **Summary:** Each check of `just test` is its own span, after its wait for a slot
- **Status:** implemented in [bc049201b](https://github.com/idvorkin/context-grabber/commit/bc049201b); host: `scripts/native/test-span.py` (the gate-checkout parent for live checks, queue spans before slot jobs; test-host-lane.sh, test-build-lane.sh and test-host-checks.sh pass); [8b9e9bebd](https://github.com/idvorkin/context-grabber/commit/8b9e9bebd): a check run after a round or turn of its step finished nests under the step; its host-slot wait case made event-ordered in 1f0e0e063 (bead context-grabber-q184), passing on the host rung 2026-12-14
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the design review: 183 of PR #1779's 214 minutes were waiting, drawn as work), bead context-grabber-19i4; bead context-grabber-q184 (the host-slot wait case failed under load: 0.3 s of slack on the 5 s threshold)

#### Use Case:
- **As Igor,** asking why the test step took four minutes
- **I want** each check as its own span under the test command, and the wait for a slot or lane as its own span before the job
- **so that** I can tell a slow check from a busy Mac

#### Acceptance Criteria:
- **Scenario:** Each check of `just test` is its own span, after its wait for a slot
- **Given:** the gate runs `just test` in its checkout of a run, with a bead found
- **When:** each check takes a host slot
- **Then:** each check is a span named for what it ran, under the report's "just test" span, in the check service
- **And:** a job that waited for a slot or lane has a "queue: host slot" or "queue: build lane" span before it, in the wait service

### User Story 1961:

- **Summary:** A wait or an idle stretch says what it waited for and why
- **Status:** implemented in [bc049201b](https://github.com/idvorkin/context-grabber/commit/bc049201b); host: `scripts/native/test-span.py` (a fixture power log's lid-closed sleep inside a codex call, gates with finding ids, severities and who answered); [8b9e9bebd](https://github.com/idvorkin/context-grabber/commit/8b9e9bebd): a power-log line's own offset read, so a sleep logged in another time zone lands on its real time
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the design review: 183 of PR #1779's 214 minutes were waiting, drawn as work), bead context-grabber-19i4

#### Use Case:
- **As Igor,** seeing an hour of nothing in a review
- **I want** each gate to say its findings and who answered, and each silence to say whether the Mac slept
- **so that** a closed lid and a slow agent look different

#### Acceptance Criteria:
- **Scenario:** A wait or an idle stretch says what it waited for and why
- **Given:** a codex call 45 minutes long while the Mac's power log shows it asleep with the lid closed
- **When:** the run is reported
- **Then:** "Mac asleep 42m (lid closed)" covers the sleep, the agent's silence before it is "codex silent", and the model gets only its last minute
- **And:** a gate says "gate: fix 5 of 7 (agent)", with the finding ids, severities and who answered as tags, and CI's step says it waited for the merge

### User Story 1962:

- **Summary:** An install is its own trace, linked to every PR it brought
- **Status:** implemented in [bc049201b](https://github.com/idvorkin/context-grabber/commit/bc049201b); host: `scripts/native/test-span.py` (an install as its own trace in the device service, a span per PR linked to its trace)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the design review: 183 of PR #1779's 214 minutes were waiting, drawn as work), bead context-grabber-19i4

#### Use Case:
- **As Igor,** reading lead time to the phone
- **I want** an install as its own short trace linked to each PR's
- **so that** a PR's trace ends at its merge and still leads to the phone

#### Acceptance Criteria:
- **Scenario:** An install is its own trace, linked to every PR it brought
- **Given:** two PRs merged since the phone's last install
- **When:** the install is recorded
- **Then:** one trace "phone ← <sha> (2 PRs)" in the device service holds a span per PR, tagged with the PR and linked to its trace
- **And:** a search for pr=<n> finds both the PR's run and the install

### User Story 1978:

- **Summary:** A merged PR's run reaches the trace viewer even when its slot is returned at once
- **Status:** implemented in [19f7ce15c](https://github.com/idvorkin/context-grabber/commit/19f7ce15c); host: `scripts/native/test-span.py` (a branch's report sweeps other repos' unsent runs oldest first and once; reports and sweeps at once send each run once; a waiting report, started as `just pre-merge` starts it, leaves the slot for the main checkout and its caller's process group and then runs the main checkout's week page; the log has each state, each run sent with its trace, a failed send, a stop by signal), `just test` 57 checks passed; on this Mac, 2026-12-14, the cause watched live (gym-timer's reporter stopped by its slot's return 13 s before its run ended)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** the deploy-UX review, 2026-12-14 (D1: all 921 sent runs came from one backfill; #1793-#1799 had no
  trace), bead context-grabber-r7pk

#### Use Case:
- **As Igor,** opening a PR I merged this morning in the trace viewer
- **I want** its run there, every time, and a log that says why when it isn't
- **so that** the install's link to the PR lands on its run and lead time reads from merge to device

#### Acceptance Criteria:
- **Scenario:** The lane returns its slot right after the merge
- **Given:** `just pre-merge` started the report, waiting for the run to end
- **When:** the lane merges and returns the pool slot before the run ends
- **Then:** the report keeps waiting outside the slot and sends the run once it ends
- **And:** the report log says where it started, each state it saw and what it sent, with the trace

### User Story 1986:

- **Summary:** A run whose report was stopped or couldn't send reaches the trace viewer with a later report
- **Status:** implemented in [19f7ce15c](https://github.com/idvorkin/context-grabber/commit/19f7ce15c); host: `scripts/native/test-span.py` (a branch's report sweeps other repos' unsent runs oldest first and once; a branch with a newer run still going is left to its own report; reports and sweeps at once send each run, and a bead's top span, once; the top span goes with the branch's newest run and ends where it ends, whatever order the runs are sent in; the window is when a run ended; a failed send and a stop by signal are in the log); then [c168a1015](https://github.com/idvorkin/context-grabber/commit/c168a1015) (a failed or cancelled run owns the top span only once its PR is merged or closed; host: test-span.py's cancel-then-rerun checks); then [46f5ef6b2](https://github.com/idvorkin/context-grabber/commit/46f5ef6b2) (a completed run owns it whatever PR state the daemon recorded; host: test-span.py's completed run whose PR is still recorded open)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** the deploy-UX review, 2026-12-14 (D1: #1793-#1799 had no trace), bead context-grabber-r7pk; review of
  #1859 (sweep-claims-top-span-before-rerun: a run cancelled before its rerun took the top span), bead context-grabber-iccs

#### Use Case:
- **As Igor,** looking for a run whose report was stopped or whose send failed
- **I want** the next report to send it
- **so that** no merged PR is missing from the trace viewer for good

#### Acceptance Criteria:
- **Scenario:** A report that was stopped or couldn't send
- **Given:** a run that ended in the last two days, in any repo, was never sent, and its branch has no newer run still going
- **When:** any later report runs
- **Then:** it sends that run too, oldest first, and only once even when reports run at the same moment
- **And:** a failed send or a stop by a signal is in the log, and nothing is printed
- **And:** a run cancelled before its rerun is sent without the bead's top span; the rerun that merges carries it,
  from the first run's start to its own end
- **And:** a completed run carries the top span even when its PR merges after the run ends

### User Story 1980:

- **Summary:** An offer, a failure and a re-install each read as what they were
- **Status:** implemented in [7614b508e](https://github.com/idvorkin/context-grabber/commit/7614b508e); host: `scripts/native/test-span.py` (an offer named and tagged offer with no PR rows and not resetting the previous install, a FAILED trace red with error.type, a re-install a new trace), `test-device-build-check.sh` (a locked device's failed attempt, an install that never finished a failed attempt with error timeout)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** the deploy-UX review, 2026-12-14 (D2 an offer drawn as an install, D3 failures emit nothing, D4 a
  re-install collides into one trace), bead context-grabber-bt1g

#### Use Case:
- **As Igor,** asking what is on my iPad and which installs failed
- **I want** offers, failures and repeated installs each shown as themselves
- **so that** the newest install trace for a device is what it really runs

#### Acceptance Criteria:
- **Scenario:** An over-the-air offer, then a network install
- **Given:** the phone's last install was A, a build of B was then offered over the air
- **When:** B is installed over the network
- **Then:** the offer is one trace "offered … · not installed" of kind offer with no PR rows
- **And:** the install lists every PR merged since A, as if the offer hadn't happened
- **Scenario:** A deploy that fails
- **Given:** the device is locked (or the build fails, or no Apple account, or the upload of an offer fails)
- **When:** the deploy or the offer stops
- **Then:** a red trace "FAILED …" or "OFFER FAILED …" carries one word for why
- **Scenario:** The same commit installed twice
- **When:** a commit already installed on the phone is installed again later
- **Then:** the second install is a trace of its own

### User Story 1981:

- **Summary:** An install's trace says how fresh it is and leads to the right PR
- **Status:** implemented in [7614b508e](https://github.com/idvorkin/context-grabber/commit/7614b508e); host: `scripts/native/test-span.py` (the name with PRs and the oldest wait, the 92 s duration with build, install and app-reported rows to scale, the tags, PR rows linked to each PR's run span, the merge's sha and installs link)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** the deploy-UX review, 2026-12-14 (D5 the commit 9 or 40 characters, D6 no app, version or build, D9
  anonymous links and #1794 opening #1792's trace; names cut, every bar 0 long), bead context-grabber-bt1g

#### Use Case:
- **As Igor,** asking "is my fix on my phone, and how long did it take"
- **I want** each install named for the device, app, commit, PRs and their wait, drawn to scale, with links to each PR's run
- **so that** the list answers it without opening a trace

#### Acceptance Criteria:
- **Scenario:** An install that brought two PRs
- **Given:** PRs #7 and #8 merged since the phone's last install
- **When:** the deploy installs and the app's session names the build
- **Then:** the trace is "phone Grabber <sha8> · 2 PRs #7–#8 · oldest waited <wait>", lasting from the deploy's start to its end
- **And:** it holds "#7 · merged <wait> before" and "#8 …", each linked to that PR's run, then build, install and "app reported <sha8> (MATCH)" rows to scale
- **And:** every row carries the app, the full and short commit, version, build, outcome and the merge-to-device seconds; none carries a bead, step or attempt
- **And:** the PR's merge moment carries its merge commit and a link to the search for its installs

### User Story 1982:

- **Summary:** Every deploy attempt is kept with its evidence
- **Status:** implemented in [7614b508e](https://github.com/idvorkin/context-grabber/commit/7614b508e); host: `scripts/native/test-device-build-check.sh` (the attempts log: a confirmed install with its launch and check line, a failed device with its reason and no ledger row, an unconfirmed one with the pull's error, one device's pull error kept on its own row and not the other's)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** the deploy-UX review, 2026-12-14 (D8: no phone install confirmed by the phone since 12-11, and the
  deploy's launch and pull results were only ever printed), bead context-grabber-bt1g

#### Use Case:
- **As an agent** asked why the phone hasn't reported a build
- **I want** each attempt's launch, check and pull error kept on the Mac
- **so that** "the pull fails" and "the app never launched" are told apart from evidence, not guessed

#### Acceptance Criteria:
- **Scenario:** A deploy the phone doesn't confirm
- **Given:** the install succeeds and the app's launch is refused while the phone is locked, or the log pull fails
- **When:** the deploy's check ends
- **Then:** the attempts log holds the device, outcome unconfirmed, the launch result, the check's line and the pull's error
- **And:** a device deploy-all couldn't install is a failed attempt with its reason, and is not in the ledger

### User Story 1963:

- **Summary:** The trace store holds only real, well-formed spans
- **Status:** implemented in [bc049201b](https://github.com/idvorkin/context-grabber/commit/bc049201b); host: `scripts/native/test-span.py` (a covered fallback not an error, the gate's active_ms, a model always named, no orphan or backwards span, a run the first report sent skipped); then [ca86143b8](https://github.com/idvorkin/context-grabber/commit/ca86143b8) (a yes/no tag is a boolValue; host: test-span.py's lid-closed check, which fails on the old value())
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor, 2026-12-13 (the design review: 183 of PR #1779's 214 minutes were waiting, drawn as work), bead context-grabber-19i4;
  2026-12-14, the first after-merge sweep: 32 of 124 runs refused with HTTP 400 for a yes/no tag sent as a number, bead context-grabber-72ql

#### Use Case:
- **As Igor,** trusting the viewer
- **I want** no test data, no span ending before it starts, no fallback marked as an error, and codex's model named
- **so that** a red span means something failed

#### Acceptance Criteria:
- **Scenario:** The trace store holds only real, well-formed spans
- **Given:** a codex call that failed and fell back to claude, a merge moment, and a lane test run with a bead found
- **When:** they are reported or run
- **Then:** the fallen-back call is not an error (fallback=yes), the moment lasts a millisecond, the codex spans name their model, and the test's fake jobs send nothing
- **And:** an agent call's active_ms is the gate's own figure, with idle_ms the rest of its wall time
- **And:** a yes/no tag (a sleep with the lid closed) is sent as a yes/no, so the collector accepts the run

### User Story 1966:

- **Summary:** A trace leaves out what passed in under 5 seconds, and keeps the checks where they ran
- **Status:** implemented in [9e8f06388](https://github.com/idvorkin/context-grabber/commit/9e8f06388); host: `scripts/native/test-span.py` (a short run counted on its parent, a failed one kept, a report folded with no gap, a check's fixture never reaching the collector); test-host-lane.sh, test-host-checks.sh, test-build-lane.sh pass; then [7d5113be4](https://github.com/idvorkin/context-grabber/commit/7d5113be4) (a short command with a result but no exit code in a successful call folds; host: test-span.py's RUN7, which fails on the old code; on this Mac, 2026-12-13, j29i's own run reports 123 spans, 7 under 5 s, against 213 and 103); then [3d6903442](https://github.com/idvorkin/context-grabber/commit/3d6903442) (one "just test" span opens before swift-format and SwiftLint; host: test-span.py's just test checks, a lint failure's included, which fail on the old test-select.py; on this Mac, 2026-12-13, n0rd's own `just test` sent one "just test" span starting before the lint, 18 check rows and 39 short ones counted under it, none on the bead's top span)
- **Spec:** [Pipeline spans](../superpowers/specs/2026-12-04-pipeline-spans-design.md)
- **Issues:** Igor via the lead, 2026-12-13 (trace of #1788: 224 of 272 spans under 5 s, 18 checks under the bead's top
  span instead of the test step, and a test's fake ladder runs and deploy in the real store), bead context-grabber-j29i;
  j29i's review round 2 (swift-format and SwiftLint ran before the "just test" span opened, so their spans landed on the
  bead's top span), bead context-grabber-n0rd

#### Use Case:
- **As Igor,** reading a PR's waterfall
- **I want** rows only for what took 5 seconds or more or failed, checks under the test that ran them, and no fixtures
- **so that** the trace is short enough to read and only says true things

#### Acceptance Criteria:
- **Scenario:** A run with many short calls and a `just test` whose checks run fixtures
- **Given:** a collector is set and a bead is found
- **When:** the steps run and the run is reported
- **Then:** a passed step under 5 s is a count on its parent, short neighbours lasting 5 s together are one "quick
  steps" span, and failed or unconfirmed calls remain visible
- **And:** a short command whose result has no exit code, in an agent call that succeeded, folds like a passed one
- **And:** folding keeps the rows needed to explain gaps over 15 s, and queue spans appear once the wait reaches 5 s
- **And:** each check or its count is under the "just test" span that ran it, even for a run under 5 s, and a check's
  own fixtures send nothing
- **And:** swift-format and SwiftLint are checks too: in a lane's own `just test` (or `--full`) one "just test" span
  opens before them and covers every host check, and in the gate they sit under the report's "just test" span

### User Story 1956:

- **Summary:** The Mac stays awake while a pipeline run runs
- **Status:** implemented in [f5c93f93c](https://github.com/idvorkin/context-grabber/commit/f5c93f93c); host: `scripts/native/test-keep-awake.sh` (a fixture run held and let go, a parked-a-day and a merge-waiting run hold nothing, a killed watcher leaves no hold). On this Mac, 2026-12-13: the watcher against the real database held caffeinate (`pmset -g assertions`: PreventUserIdleSystemSleep and PreventSystemSleep) and let go when stopped
- **Spec:** [Keep the Mac awake](../superpowers/specs/2026-12-13-keep-awake-design.md)
- **Issues:** Igor, 2026-12-13 (28 of 113 pipeline hours stalled, the largest the Mac asleep), bead context-grabber-1rit

#### Use Case:
- **As Igor,** who closes nothing and walks away while the gate reviews
- **I want** the Mac kept from sleeping while any pipeline run is at work, and let go after
- **so that** a ten-minute review doesn't take an hour because the Mac slept through it

#### Acceptance Criteria:
- **Scenario:** A run starts and ends
- **Given:** the keep-awake watcher is installed
- **When:** a pipeline run starts, then ends
- **Then:** the Mac is held awake from within half a minute of its start until within half a minute of its end
- **And:** the log says when it held and when it let go, and a stopped watcher leaves no hold behind
- **And:** a run only waiting for its merge, or parked on a decision for over half an hour, holds nothing

### User Story 1957:

- **Summary:** A build lane or host slot job keeps the Mac awake for its own life
- **Status:** implemented in [f5c93f93c](https://github.com/idvorkin/context-grabber/commit/f5c93f93c); host: `scripts/native/test-keep-awake.sh` (a host slot's and a build lane's job held and let go)
- **Spec:** [Keep the Mac awake](../superpowers/specs/2026-12-13-keep-awake-design.md)
- **Issues:** Igor, 2026-12-13 (28 of 113 pipeline hours stalled, the largest the Mac asleep), bead context-grabber-1rit

#### Use Case:
- **As an agent** building in a lane
- **I want** the Mac held awake while my job waits for a lane and runs
- **so that** a build or a test isn't stretched by the Mac sleeping

#### Acceptance Criteria:
- **Scenario:** A host slot's job and a build lane's job
- **Given:** a lane or slot job starts
- **When:** it waits, runs and ends
- **Then:** the Mac is held awake from its start until it ends, then let go

### User Story 1983:

- **Summary:** One page says what is installed on each device, per app, and whether the device confirmed it
- **Status:** implemented in [66f8c854d](https://github.com/idvorkin/context-grabber/commit/66f8c854d); host: `scripts/native/test-devices-page.py` (the phone's real install confirmed by its session, PRs behind main, an offer pending not installed, a tapped offer as the build running, a session on another build not confirmed, a fake commit left out and never compared against, unrecorded apps say so, merge-to-device waits and median, failed attempts and uploads); on this Mac, 2026-12-14, built from the real ledger at phone width
- **Spec:** [On my devices](../superpowers/specs/2026-12-14-on-my-devices-design.md)
- **Issues:** Igor, 2026-12-14, approving the deploy-UX review (section 5), bead context-grabber-sgu4

#### Use Case:
- **As Igor,** on my phone, wondering whether my fix is on my phone and what my iPad runs
- **I want** one page with each device's build per app, how far behind main, whether it's confirmed, and what failed
- **so that** I don't have to search traces or ask an agent

#### Acceptance Criteria:
- **Scenario:** The phone installed and confirmed, the iPad offered a newer build
- **Given:** the phone's newest session names its last install, and an over-the-air offer came after the iPad's last install
- **When:** the page is built after a merge
- **Then:** the phone reads "confirmed running" with the PRs it is behind, and the iPad its real build with the offer pending
- **And:** an app with no recorded install says when it was last recorded, and a test's fake commit is never shown
- **And:** the week's installs list the PRs each brought and their waits, and failed attempts and uploads are listed with why
- **And:** a JSON beside it carries the headline for a Cockpit tile
- **And:** once the iPad's newest session runs the offered build, the iPad shows that build, confirmed and counted from for PRs behind, and the offer is no longer pending; a device whose newest session runs another build than its install reads "recorded, not confirmed"

### User Story 1984:

- **Summary:** The week page shows the median time from merge to the phone
- **Status:** implemented in [66f8c854d](https://github.com/idvorkin/context-grabber/commit/66f8c854d); host: `scripts/native/test-devices-page.py` (the week page's Median merge to phone tile, its link and JSON number), `scripts/native/test-pipeline-week.py`
- **Spec:** [On my devices](../superpowers/specs/2026-12-14-on-my-devices-design.md)
- **Issues:** Igor, 2026-12-14, bead context-grabber-sgu4

#### Use Case:
- **As Igor,** reading the pipeline week
- **I want** the median merge-to-phone time beside merge times, and a link to what is on my devices
- **so that** "merged" and "on my phone" read together

#### Acceptance Criteria:
- **Scenario:** A week with phone installs
- **When:** the week page is built
- **Then:** a "Median merge to phone" tile shows the week's median and links to On my devices, and its JSON carries the number

### User Story 1964:

- **Summary:** One page says where a week of PRs went and whether it is getting faster
- **Status:** implemented in [cebb89372](https://github.com/idvorkin/context-grabber/commit/cebb89372). Host rung on that commit used `scripts/native/test-pipeline-week.py` with a fixture fortnight in two repos. On the Mac, 2026-12-13, the real records gave 130 PRs in 7 repos, with a median of 28 min to merge and 19 min of work. [647ee8759](https://github.com/idvorkin/context-grabber/commit/647ee8759) corrected how zero active time is counted.
- **Spec:** [The pipeline week](../superpowers/specs/2026-12-13-pipeline-week-design.md)
- **Issues:** Igor, 2026-12-13 (a weekly page and a Cockpit tile), bead context-grabber-t2ea

#### Use Case:
- **As Igor,** who merges a hundred PRs a week across seven apps
- **I want** a page with the week's median time to merge against work, where the hours went, a 14-day trend and the
  slowest PRs with links to their traces
- **so that** I can see what to fix in the pipeline without opening a single trace

#### Acceptance Criteria:
- **Scenario:** A week of merged runs
- **Given:** the gate's records hold merged runs over the last fortnight, in two repos
- **When:** the page is built
- **Then:** it shows the weekly summary and fortnight trend described in the spec, with repo medians and the slowest
  PRs listed first and linked to their traces
- **And:** the weekly PR totals use only completed merges from the last seven days

### User Story 1965:

- **Summary:** The Cockpit has the week's headline numbers for a tile
- **Status:** implemented in [cebb89372](https://github.com/idvorkin/context-grabber/commit/cebb89372). On the Mac, 2026-12-13, a manual publish from that commit copied both files to the Cockpit. [647ee8759](https://github.com/idvorkin/context-grabber/commit/647ee8759) made each local file replacement atomic. Larry owns serving the files and building the tile.
- **Spec:** [The pipeline week](../superpowers/specs/2026-12-13-pipeline-week-design.md)
- **Issues:** Igor, 2026-12-13 (a weekly page and a Cockpit tile), bead context-grabber-t2ea

#### Use Case:
- **As Igor,** glancing at the Cockpit
- **I want** the week's headline numbers on a tile that opens the page
- **so that** I see if the pipeline got slower without looking for it

#### Acceptance Criteria:
- **Scenario:** The weekly report is published
- **Given:** the Cockpit is reachable
- **When:** the report refreshes after the pipeline run report or I publish it by hand
- **Then:** a small JSON file with the same headline numbers as the page sits beside it in the Cockpit's data folder

---

### User Story 1912:

- **Summary:** Each UI test's session log names the test that launched the app
- **Status:** implemented in 04a7cbfa on branch `native/ui-test-name-q3fy`; verified on rung 2 (iPad Pro 11-inch (M5) simulator): `WhiteboardTurnUITests/testTheBarNamesItsButtonsAndHasNoHole` and the Board Lab's `WhiteboardTitleRenameUITests/testAnotherDevicesBoardHasAPlainName` each left a session log whose `session_start` named it in `ui_test`; host rung `just test` green
- **Issues:** bead `context-grabber-q3fy` (2026-11-24: a simulator's logs held every test's sessions, so the session log of `WhiteboardDropRoomUITests`' failing try couldn't be told from its class's other tests)

#### Use Case:
- **As Igor,** reading the session logs a failed simulator run kept (story 1514)
- **I want to** see in each log which UI test launched the app
- **so that** I can tell the case's logs from those of other tests in its class

#### Acceptance Criteria:
- **Scenario:** A UI test launches the app
- **Given:** any UI test in either UI test bundle (the app's and the Board Lab's)
- **When:** it launches the app
- **Then:** that launch's session log opens with a `session_start` line whose `ui_test` field is the test's class and name, as `Class/testName`

- Reusing a running app (story 672) keeps the log's original test name. A relaunch records the test that relaunched it.
- Phone, Mac, and simulator launches outside UI tests, including smoke runs and launch hooks, have no `ui_test` field.

---

### User Story 1913:

- **Summary:** A failing host test run names the failing test and its assertion
- **Status:** implemented in [fc0d98d3](https://github.com/idvorkin/context-grabber/commit/fc0d98d3); verified on the host rung (`just test`, `scripts/native/test-host-test-summary.sh` on a real failing run: the old tail hid its assertion, the summary names the test and ends on the assertion)
- **Issues:** bead `context-grabber-h0ma` (2026-11-30, the #1563 lane: the host rung kept only the last 20 lines of `swift test`, so a failing case's line was cut off and the run showed only exit 1)

#### Use Case:
- **As** an agent or Igor whose `just test` just failed on the host rung
- **I want to** see which tests failed and the assertion lines that say why
- **so that** I can fix the failure without rerunning the suite to find it

#### Acceptance Criteria:
- **Scenario:** One assertion fails among thousands of passing tests
- **Given:** ContextCore's host tests, with one test failing in a bundle followed by other bundles' passing totals
- **When:** `just native-test-host` runs
- **Then:** the XCTest check fails and its output block shows each test bundle's totals, the failing test's name and assertion line, and the path to the whole log (`native/Build/logs/host-tests.log`)

- A passing XCTest summary prints only the bundles' totals. A compile error, a crashing test or a link failure shows its error line, colour or not, with where the whole output was kept; a run with no test totals at all also shows its last lines.

---

### User Story 1930:

- **Summary:** The Mac's host checks catch a board file that would break the WebAssembly build with a full Foundation import
- **Status:** implemented in [f7312d23](https://github.com/idvorkin/context-grabber/commit/f7312d23c); verified on the host rung (`just test`, `scripts/native/test-wasm-imports.sh`: a fixture package's plain and `#if canImport` Foundation imports fail, the guarded one passes) and on the real package with BoardPlaybackTicker.swift put back as it was before #1728: the check failed naming that file and Foundation, and passed again once restored
- **Issues:** bead `context-grabber-nidy` (2026-12-09: BoardPlaybackTicker.swift imported Foundation unguarded, main 4d92b0cec built on the Mac and broke only Larry's wasm build; fixed in #1728)
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md)

#### Use Case:
- **As** an agent changing the board's rules on the Mac, which cannot build WebAssembly
- **I want to** have `just test` fail when a file the WebAssembly build compiles imports full Foundation
- **so that** main never goes red on Larry's Linux machine for a mistake the Mac could have seen

#### Acceptance Criteria:
- **Scenario:** A board file imports Foundation unguarded
- **Given:** a source in one of the targets the WebAssembly build compiles on the slim Foundation alone (ChatWireKit, BoardCore, BoardWasm), with a plain `import Foundation`, as BoardPlaybackTicker.swift had before #1728
- **When:** `just test` runs on the Mac
- **Then:** the check fails, naming the file and the module it imports

- The check reads the package to find the targets built with the slim-Foundation setting in the WebAssembly release build.
- `#if FOUNDATION_ESSENTIALS_ONLY` / `import FoundationEssentials` / `#else` / `import Foundation` / `#endif` passes. `#if canImport(Foundation)` still exposes the import to WebAssembly. Only `#if` branches active for that target in the release build count.

---

### User Story 1931:

- **Summary:** `just wasm-test` fails loudly when it could not run, unless a skip is asked for
- **Status:** implemented in [f7312d23](https://github.com/idvorkin/context-grabber/commit/f7312d23c); host check `scripts/native/test-board-wasm-skip.sh` exercises `just wasm-test` with a fake Swift toolchain that lists no wasm SDK or fails to start. It checks for a visible skip and exit 3 by default, and exit 0 with `WASM_TEST_SKIP_OK=1`.
- **Issues:** bead `context-grabber-nidy` (Larry, 2026-12-09: with no wasm SDK found, `just wasm-test` said skip and exited 0, so an earlier "pass" was a skip)
- **Spec:** [The board's rules on the web](../superpowers/specs/2026-11-22-board-rules-on-the-web-design.md)

#### Use Case:
- **As** Larry or a nightly run reporting the WebAssembly test's result
- **I want to** have a run that found no WebAssembly toolchain fail, saying it skipped
- **so that** a skip is never reported as a pass

#### Acceptance Criteria:
- **Scenario:** No WebAssembly toolchain
- **Given:** a machine where the wasm Swift SDK isn't found
- **When:** `just wasm-test` runs
- **Then:** it prints SKIP and the reason, and exits nonzero

- With `WASM_TEST_SKIP_OK=1`, the command still prints SKIP and exits 0.

---

### User Story 1934:

- **Summary:** A lane never shuts down another app's simulator, and counts it toward the booted total
- **Status:** implemented in 6b5ae9d8 (bead `context-grabber-si98`); verified on the host by `scripts/native/test-build-lane.sh` (`sim-boot.sh` leaves a simulator of no lane booted on one lane or several, and counts it toward the lane count) and `just test`; BugKit's side (`with-simulator.sh`, bug-kit PR #180) verified live on this Mac beside four booted lane simulators
- **Issues:** bead `context-grabber-si98`; BugKit bead `bug-9b5` (the shared rule, `with-simulator.sh`); exercise-analyzer `ea-0gr`, magic-monitor-native `mmn-5vb` (2026-12-10: with the lanes' simulators always booted, Exercise Analyzer and Magic Monitor could never run a simulator check here, and `sim-boot.sh` shut down `magic-monitor-ipad` mid-run: "Domain is tearing down")
- **Spec:** [Grabber Native](../superpowers/specs/2026-10-04-swift-native-app-design.md), build lanes

#### Use Case:
- **As Igor,** running this app's lanes beside Exercise Analyzer's and Magic Monitor's simulator checks on one Mac
- **I want to** have this app's lanes leave the other apps' simulators alone while keeping the booted count within the Mac's memory
- **so that** the other apps' checks run while this one's lanes keep their simulators booted, and nobody's run dies under it

#### Acceptance Criteria:
- **Scenario:** Another app's simulator is booted
- **Given:** `magic-monitor-ipad`, a simulator of no lane, booted and in use by Magic Monitor's check
- **When:** a lane job boots its own simulator, on a Mac with one lane or several
- **Then:** `magic-monitor-ipad` stays booted, and it counts toward the booted total when idle lanes are trimmed

---

### User Story 1935:

- **Summary:** A lane job holds its simulators' shared locks while it runs
- **Status:** implemented in 6b5ae9d8 (bead `context-grabber-si98`); verified on the host by `scripts/native/test-build-lane.sh` (a lane job holds its iPhone's and iPad's shared locks, one lane or several, whether they are named or given as a udid, and the contract tests' iPad; it exits 75 naming the simulator when another run holds one) and live (a lane job holds its simulator's lock)
- **Issues:** bead `context-grabber-si98`; BugKit bead `bug-9b5` (the shared rule, `with-simulator.sh`); exercise-analyzer `ea-0gr`, magic-monitor-native `mmn-5vb` (2026-12-10: with the lanes' simulators always booted, Exercise Analyzer and Magic Monitor could never run a simulator check here, and `sim-boot.sh` shut down `magic-monitor-ipad` mid-run: "Domain is tearing down")
- **Spec:** [Grabber Native](../superpowers/specs/2026-10-04-swift-native-app-design.md), build lanes

#### Use Case:
- **As Igor,** running this app's lanes beside the other apps' simulator checks
- **I want to** have a lane's simulators marked in use, by BugKit's shared lock, for as long as its job runs
- **so that** another app making room shuts down only an idle lane's simulator, never one a job is using

#### Acceptance Criteria:
- **Scenario:** A lane holds its simulators while it runs
- **Given:** a job running in lane 2
- **When:** another app's check needs room and finds the Mac at its booted cap
- **Then:** lane 2's simulators are held (their shared locks, `sim-<name>.lock`, are held for the job), so they are never shut down under it

---

### User Story 1936:

- **Summary:** Two apps count and boot simulators one at a time
- **Status:** implemented in 6b5ae9d8 (bead `context-grabber-si98`); verified on the host by `scripts/native/test-build-lane.sh` (`sim-boot.sh` boots under `sim-gate.lock`, and exits 75 booting nothing when the gate stays held past its wait)
- **Issues:** bead `context-grabber-si98`; BugKit bead `bug-9b5` (the shared rule, `with-simulator.sh`); exercise-analyzer `ea-0gr`, magic-monitor-native `mmn-5vb` (2026-12-10: with the lanes' simulators always booted, Exercise Analyzer and Magic Monitor could never run a simulator check here, and `sim-boot.sh` shut down `magic-monitor-ipad` mid-run: "Domain is tearing down")
- **Spec:** [Grabber Native](../superpowers/specs/2026-10-04-swift-native-app-design.md), build lanes

#### Use Case:
- **As Igor,** running this app's lanes beside the other apps' simulator checks
- **I want to** have each app count the booted simulators and boot its own under one shared gate
- **so that** two apps never both take the last room and push the Mac past its memory

#### Acceptance Criteria:
- **Scenario:** Two apps boot at once
- **Given:** a lane job and another app's check, both about to boot a simulator
- **When:** both count the booted simulators
- **Then:** they take turns under the shared gate lock (`sim-gate.lock`), so each sees the other's boot, and one that waits past its limit boots nothing and exits 75

---

### User Story 1988:

- **Summary:** ContextCore's build names a data race as a warning, before Swift 6 makes it an error
- **Status:** implemented in [5f0d46851](https://github.com/idvorkin/context-grabber/commit/5f0d46851) (bead `context-grabber-q9cp`); verified on the host by `swift build --target ContextCore` (2 warnings left, both filed on bead `context-grabber-wg3r`) and ContextCore's host tests
- **Issues:** bead `context-grabber-q9cp` (Fable review 2026-12-14 #8: the package and the app built in Swift 5 mode with no concurrency checking, beside 27 `@unchecked Sendable`); the chat wire, the board and the app stay unchecked for now, their warnings counted per file on bead `context-grabber-wg3r`
- **Spec:** [Grabber Native](../superpowers/specs/2026-10-04-swift-native-app-design.md)

#### Use Case:
- **As Igor,** with agents writing the shared code that the app, the widgets and the share card all run
- **I want to** have the build point at code that could race between threads
- **so that** a race is fixed while it is one warning, not found as a crash on the phone or as hundreds of errors on the day the app moves to Swift 6

#### Acceptance Criteria:
- **Scenario:** A race in ContextCore
- **Given:** ContextCore code that shares mutable state across threads or tasks without a guarantee
- **When:** ContextCore builds on the host or in the app
- **Then:** the build warns, naming the line, and still succeeds: the check is a warning, never an error, until a later change says otherwise

---

### User Story 1987:

- **Summary:** The audio floor's order is pinned by host tests, outside AppModel: a call starting while chat dictates
- **Status:** implemented in afc80eab and f692f3f3 (bead `context-grabber-4gg7`); verified by AudioArbiterTests on the host (swapping the call's two steps turned 6 of 15 AudioArbiterTests red), just test, the Mac build, and the simulator rung (LinksUITests, HomeTodayCardUITests, MetricDetailUITests and the full smoke); the phone not yet
- **Issues:** bead `context-grabber-4gg7` (the 2026-12-14 review's fix #7, finding A4; Igor approved it 2026-12-14)
- **Spec:** [one microphone, one holder](../superpowers/specs/2026-11-10-microphone-floor-design.md), Order; plan: [AppModel's audio arbiter and link runner](../superpowers/plans/2026-12-14-appmodel-audio-and-links-plan.md)

#### Use Case:
- **As Igor,** whose calls, Gym Timer, dictation and card voice share one audio session
- **I want to** have the order in which the app pauses, stops and hands over the audio and microphone checked by host tests, not only by ear on the phone
- **so that** a change to the app's wiring can't silently reorder who gives way, and the mirror, the strip and the reporter are never nil

#### Acceptance Criteria:
- **Scenario:** A call starts while chat's dictation records
- **Given:** chat's dictation holds the microphone and the eulogy song is playing
- **When:** a call starts
- **Then:** the song pauses first, then the call takes the microphone (`mic_floor` `taken`) and chat's dictation stops

---

### User Story 1989:

- **Summary:** A call starting while the report dictates keeps the microphone, pinned by host tests
- **Status:** implemented in afc80eab and f692f3f3 (bead `context-grabber-4gg7`); verified by AudioArbiterTests on the host (swapping the call's two steps turned 6 of 15 AudioArbiterTests red), just test, the Mac build, and the simulator rung (LinksUITests, HomeTodayCardUITests, MetricDetailUITests and the full smoke); the phone not yet
- **Issues:** bead `context-grabber-4gg7` (the 2026-12-14 review's fix #7, finding A4; Igor approved it 2026-12-14)
- **Spec:** [one microphone, one holder](../superpowers/specs/2026-11-10-microphone-floor-design.md), Order; plan: [AppModel's audio arbiter and link runner](../superpowers/plans/2026-12-14-appmodel-audio-and-links-plan.md)

#### Use Case:
- **As Igor,** whose calls, Gym Timer, dictation and card voice share one audio session
- **I want to** have the order in which the app pauses, stops and hands over the audio and microphone checked by host tests, not only by ear on the phone
- **so that** a change to the app's wiring can't silently reorder who gives way, and the mirror, the strip and the reporter are never nil

#### Acceptance Criteria:
- **Scenario:** A call starts while the report dictates
- **Given:** the report's dictation holds the microphone
- **When:** a call starts
- **Then:** the dictation stops with `call_started` after chat's yield, and the call keeps the microphone when that stop hands it back, with no `released` logged

---

### User Story 1990:

- **Summary:** A call going live takes the microphone before the Gym Timer goes silent, pinned by host tests (its end, letting go before they may sound again, is pinned too)
- **Status:** implemented in afc80eab and f692f3f3 (bead `context-grabber-4gg7`); verified by AudioArbiterTests on the host (swapping the call's two steps turned 6 of 15 AudioArbiterTests red), just test, the Mac build, and the simulator rung (LinksUITests, HomeTodayCardUITests, MetricDetailUITests and the full smoke); the phone not yet
- **Issues:** bead `context-grabber-4gg7` (the 2026-12-14 review's fix #7, finding A4; Igor approved it 2026-12-14)
- **Spec:** [one microphone, one holder](../superpowers/specs/2026-11-10-microphone-floor-design.md), Order; plan: [AppModel's audio arbiter and link runner](../superpowers/plans/2026-12-14-appmodel-audio-and-links-plan.md)

#### Use Case:
- **As Igor,** whose calls, Gym Timer, dictation and card voice share one audio session
- **I want to** have the order in which the app pauses, stops and hands over the audio and microphone checked by host tests, not only by ear on the phone
- **so that** a change to the app's wiring can't silently reorder who gives way, and the mirror, the strip and the reporter are never nil

#### Acceptance Criteria:
- **Scenario:** A call goes live during a workout
- **Given:** the Gym Timer is running
- **When:** the call goes live
- **Then:** the microphone is taken before the Gym Timer and breathing go silent

---

### User Story 1991:

- **Summary:** A link waits for a cover to go down before it opens its screen, pinned by host tests outside AppModel
- **Status:** implemented in afc80eab and f692f3f3 (bead `context-grabber-4gg7`); verified by LinkRunnerTests on the host, just test, the Mac build, and the simulator rung (LinksUITests, HomeTodayCardUITests, MetricDetailUITests and the full smoke); the phone not yet
- **Issues:** bead `context-grabber-4gg7` (the 2026-12-14 review's fix #7, finding A4; Igor approved it 2026-12-14)
- **Spec:** [one microphone, one holder](../superpowers/specs/2026-11-10-microphone-floor-design.md), Order; plan: [AppModel's audio arbiter and link runner](../superpowers/plans/2026-12-14-appmodel-audio-and-links-plan.md)

#### Use Case:
- **As Igor,** opening a link while the Gym Timer covers home
- **I want to** have the link's wait for the cover and its effects checked by host tests, not only on the phone
- **so that** a change to the app's wiring can't open the screen under a cover or drop the `links` `settled` line

#### Acceptance Criteria:
- **Scenario:** A link waits for a cover to go down
- **Given:** the Gym Timer covers home
- **When:** a link to Places arrives
- **Then:** the `links` `settled` line is written before Places comes up

---

### User Story 1992:

- **Summary:** The chat suite starts without the Inbox fixtures an earlier launch left
- **Status:** implemented in [9ccc81e27](https://github.com/idvorkin/context-grabber/commit/9ccc81e27) (bead `context-grabber-e1bz`); verified on the host by `scripts/native/test-forget-inbox-fixtures.sh` (a fake simctl) and on lane 2's simulator: `test-chat-ui.sh` printed *fixture Inbox items removed: 3*, and the Inbox lost exactly its three `fixture-` items, its 17 others untouched; the suite then passed (109 tests, 0 failures, 6 skipped, among them `ChatNewThreadUITests.testTheVoiceButtonOpensANewChatWithItsMicTapped` for the locked screen; both `ChatArchiveUITests` swipe tests passed) and the Inbox held no `fixture-` item afterwards; the ladder's chat step too since [3738c7feb](https://github.com/idvorkin/context-grabber/commit/3738c7feb) (bead `context-grabber-esxq`), verified on lane 1's iPhone 17 simulator: three fixtures written by a `GRABBER_INBOX_FIXTURE` launch, then `test-ladder.sh --changed native/UITests/ChatArchiveUITests.swift --rung 2` printed *fixture Inbox items removed: 3*, its 7 chat-list tests passed and no `fixture-` item was left
- **Issues:** bead `context-grabber-e1bz`; bead `context-grabber-esxq` (the ladder's chat step ran the selected chat classes without it); found by bead `context-grabber-q6ly` (PR #1826): lanes 1 and 2 held `GRABBER_INBOX_FIXTURE` items, and their *Not sent yet* section pushed the chat list's rows under the floating voice and + buttons, breaking the archive swipe
- **Spec:** [Grabber Native](../superpowers/specs/2026-10-04-swift-native-app-design.md), the chat suite

#### Use Case:
- **As Igor,** running the chat UI suite on a lane's simulator that earlier runs used
- **I want** the suite to remove the Inbox fixture items those runs left, and nothing else
- **so that** a layout-sensitive chat test never depends on what the simulator went through before

#### Acceptance Criteria:
- **Scenario:** Fixture items are left on the simulator
- **Given:** the simulator's Inbox holds items a `GRABBER_INBOX_FIXTURE` launch wrote (ids starting `fixture-`), beside real ones
- **When:** the chat suite runs, or the ladder's chat step runs the chat classes a change selects
- **Then:** before its tests, with the app stopped, the fixture items and what lies beside them are removed and the count is printed; every other item stays, as does a file named like a fixture whose id says otherwise

- **Scenario:** A fresh simulator
- **Given:** the app was never installed, or its Inbox was never written
- **When:** the chat suite runs
- **Then:** nothing is removed and the suite goes on; an installed app with no App Group is said, and the suite still runs

---

### User Story 1993:

- **Summary:** The widgets carry only the code they run, not the whiteboard
- **Status:** implemented in [f0f3a9984](https://github.com/idvorkin/context-grabber/commit/f0f3a9984) (bead `context-grabber-ohxd`); verified on the host (ContextCore's tests), the Mac build, a Release iOS build (the widget extension 13.4 MB to 3.9 MB, no BoardCore symbols) and the simulator: `LarryWidgetUITests`, `TodaysHandUITests`, `UsageTileUITests` and the call smoke's Live Activity
- **Issues:** bead `context-grabber-ohxd` (Fable review 2026-12-14 #9: the widget extension linked all of ContextCore, the whiteboard's code included, 13.4 MB in Release); the share card's half is bead `context-grabber-njom`, which needs Igor
- **Spec:** [Grabber Native](../superpowers/specs/2026-10-04-swift-native-app-design.md); plan [ExtensionCore](../superpowers/plans/2026-12-14-extension-core-plan.md)

#### Use Case:
- **As Igor,** with widgets, a Live Activity and a lock-screen card on the phone
- **I want to** have the widget extension hold only what its cards draw
- **so that** it stays well inside a widget's memory, and a phone build stops linking the whole app's shared code a second time for it

#### Acceptance Criteria:
- **Scenario:** A Release build of the widgets
- **Given:** the home and lock widgets, the Larry widget and the Live Activity, drawing as before
- **When:** the app is built for release
- **Then:** the widget extension contains none of the whiteboard's code and is smaller than before, and every widget and the Live Activity render as they did

---

### User Story 1985:

- **Summary:** The same job has the same recipe name in every one of Igor's apps
- **Status:** implemented in [5396b780](https://github.com/idvorkin/context-grabber/commit/5396b780) (bead `context-grabber-56um`, spec [2026-12-14-recipe-vocabulary-design.md](../superpowers/specs/2026-12-14-recipe-vocabulary-design.md)); `just fmt`, `just lint`, `just test-full`, `just test-sim` and `just device [phone|ipad|<udid>]` take over from `native-format`, `native-test`, `native-test-sim` and `native-run-device`, which print their new name for one release. verified on the Mac's host rung (rungs 0 and 1): `just --list`, `just --dry-run` of each new and old name, `just native-format` printing its rename to stderr, `DEVICE=<id> just --evaluate native_device`, `test-hot-delivery.sh` (the cable install through `just device`), `test-sim-lane.sh`, `test-walk.py`, `test-test-select.py`, `test-span.py` and `just test`; no simulator or device run, since only names moved

#### Use Case:
- **As Igor,** or an agent working across his apps
- **I want to** type the same `just` recipe for the same job in every app (`fmt`, `lint`, `test`, `test-full`, `build`, `test-sim`, `device`, `deploy`, `ota`, `pull-logs`, `bugs-check`, `pre-merge`), as the shared vocabulary ([chop-conventions ios-codev recipes.md](https://github.com/idvorkin/chop-conventions/blob/main/skills/ios-codev/recipes.md)) names them
- **so that** moving between apps costs no lookup, and scripts and docs can name one recipe for all of them

#### Acceptance Criteria:
- **Scenario:** A shared name
- **Given:** a job the vocabulary names (format, lint, the whole host rung, the simulator smoke, one device)
- **When:** Igor runs its shared name
- **Then:** it does what the old Context Grabber recipe did, with the same steps, locks and deploys record

- **Scenario:** One device by name
- **Given:** the phone's id and the iPad's id in their local files
- **When:** Igor runs `just device`, `just device ipad` or `just device <udid>`
- **Then:** this checkout is built, installed and launched on that device and recorded as a cable install, and a missing id stops with how to name it

- **Scenario:** An old name
- **Given:** `just native-test-sim` (or another retired name) typed from memory, a doc or a script, before 2027-01-14
- **When:** it runs
- **Then:** one line says "renamed to just test-sim", and the new recipe runs with the same arguments and exit status
