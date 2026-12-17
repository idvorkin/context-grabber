# Test architecture

The rule: every question is answered on the cheapest rung that can answer it, and a change is not "done" until the
rung that can see it has seen it. Say which rung you used. The rungs are ordered by cost, and the split follows the
code: `native/ContextCore` is platform-free and runs on the host; what needs the app or a device capability goes
higher. (The React Native app this replaced, and its jest and
Maestro rungs, were removed 2026-10-17; [design spec](superpowers/specs/2026-10-04-swift-native-app-design.md).)

| Rung | What runs | Command | Time | Answers |
|---|---|---|---|---|
| 0 Lint | swift-format's lint over touched Swift files on the ladder's map, then SwiftLint over its configured paths (no force unwrap, cast or try, no implicitly unwrapped optional, unless a `swiftlint:disable:next` line gives the reason) | `just native-lint-touched` (`just fmt` fixes the layout) | ~2 s | the layout (`native/.swift-format`) of what changed; a new `!` or `try!` |
| 1L Linux | off the Mac, the first rung: `ContextCore`'s XCTest under Linux Swift; the package and its tests cross-built for macOS, iOS and the simulator; the app's own sources (App and Shared, the widgets, the share extension, the UI tests) compiled for iOS against the real BugKit and ThinkACard pins; the [portable script checks](#off-the-mac-just-test-linux) | `just test-linux` | tests ~10 s once built; ~4 min with the cross-builds | the package's portable logic and script checks, plus type, concurrency and API errors in the app code it compiles. No app is linked, signed or launched, and Catalyst-only code isn't compiled |
| 1 Host | `ContextCore` XCTest (`native/ContextCore`, the platform-free package) and the [script checks](#the-host-rungs-script-checks). `just board-test [Class]` builds and runs the board's bundle alone, a few seconds an edit (Mac only). `just test-full` lints its configured Swift paths and runs rung 1. `just test`, what the gate runs, runs only the checks the branch's change needs and says which and why (story 1951: [the map](#the-host-rungs-script-checks)); `just test --full` runs them all | `just native-test-host` | varies with load ([measured run](stories/11-building-and-testing.md#user-story-1940)) | everything pure: what a log line can carry, log retention; each ported module's logic |
| 1.5 Mac | the Catalyst build, ad hoc; once open, driven by the same launch hooks (`open --env`), judged from the session log in its sandbox folder; `GRABBER_BUG=<note>` saves a report whose picture is the screen. It reaches Igor's real Cockpit unless named, so a test launch must name the stand-in or nowhere (`https://no-address.invalid`) on every route: `COCKPIT=` sets all three, and a hook-driven `open --env` launch sets `GRABBER_CHAT_URL`, `GRABBER_COCKPIT_URL` and `GRABBER_USAGE_URL` itself. Naming only the chat address leaves the page and the usage strip on the real Cockpit. A launch named anywhere but the real Cockpit has its own outbox (`Inbox-test`, beside `Inbox`), so what it leaves waiting stays among test launches | `just native-build-mac`; `just native-run-mac` opens it, `COCKPIT=<url>` to name a Cockpit | ~5 min | code under `#if targetEnvironment(macCatalyst)`, which the host cannot compile; with `native-run-mac`, it opens and every screen comes up. What a mouse can draw, what iCloud does and the keys (Enter sends, #683) on a Mac still take a person: `MacKeysUITests` presses them but waits for a signed run, as the ad hoc test runner refuses to load it |
| 1.7 Previews | each changed SwiftUI view's `#Preview`s rendered to PNG through Xcode's tool service, in a build lane (stories 1967, 1968) | `just test-ladder` (`just render-preview <file>` for one) | a cold build for previews first, then about a second a preview | how a view looks on fixture data; a change its previews fully show needs no simulator ([below](#climbing-just-test-ladder)) |
| 2 Simulator | the build with its UI tests; the UI test classes the change touches; `just test-sim`'s smoke, the app driven by launch hooks and judged from its session log; the areas' whole suites (`scripts/native/test-chat-ui.sh`, `test-whiteboard-ui.sh`) | `just test-ladder` for the build, the touched classes and then the smoke's touched sections on the same build and boot (story 755; `LADDER_SMOKE=0` leaves the smoke out), `--full` for the suites; `just test-sim` for the smoke alone | build ~5 min; a class ~30 s a test; smoke ~1 min; the whiteboard's suite ~18 min on one boot (an estimate from the 7 Nov per-class times, until the Mac times it; ~28 min with two boots before) | a real view, gesture or system service: it installs and launches, the log's first line names the build, a report is stored with its screenshot, no `error` event; the timer's and breathing's cues and Live Activity events, the card's deal and count |
| 3 Phone | Grabber Native on the iPhone | `just device`, then `just pull-logs` | minutes + a person | the shake, and everything the phone-only rows below list |

## The host rung's script checks

`just native-test-host` passes ContextCore's XCTest and the script checks to `scripts/native/host-checks.sh`, one
command per line. Each check runs in a [host slot](#climbing-just-test-ladder), and the runner queues
the slowest checks from the last run first. It keeps timings in `native/Build/logs/host-check-times.tsv` by default.
`HOST_CHECK_JOBS` defaults to the host slot count. Set it to `1` to run one check at a time in this invocation.
When a check ends, the runner prints its result and duration with its full output, including any slot wait message.
The runner finishes all checks and fails if any failed, listing failures at the end. Cancelling it stops its checks
and their descendants, including processes that ignore the initial stop signal (stories 1940–1942). Put each new
check on its own line here and in the recipe.

`just test` (the gate's command) doesn't run all of them: `scripts/native/test-select.py` diffs the branch against
`git merge-base HEAD origin/main` (commits, edits and untracked files) and runs the checks its map gives each changed
file, printing every file's rule, the checks it chose and the ones it left out. Anything under `scripts/`, the
justfile, `.no-mistakes.yaml`, `native/project.yml`, the lint configs, a path no rule covers, an empty change (main
itself) or `just test --full` (or `TEST_SELECT=full`) runs everything, as `just test-full` does; so do the ladder's
host rung and the nightly ladder. A new check that reads the app's or ContextCore's sources goes in the map's rule for
them too, or a change there won't run it until the full run does (story 1951). `scripts/native/test-testing-lists.sh` fails when the lists disagree
(story 1502).

- `scripts/native/test-host-checks.sh`: the host runner on stand-in checks (stories 1940–1942)
- `scripts/native/test-signing-guard.sh`: the device build's signing path with fakes (BugKit's screen-lock guard and "No Accounts", bug-kit#53), with the guard's App Store Connect key lookup off so the Mac's own key can't skip the locked-Mac wait, then a locked Mac with a fake key building at once, a case that prints a skip line when the guard predates bug-kit story 029 (the BugKit pinned under `native/Build`) or the temp folder is inside a Git checkout (bead `context-grabber-of3e`)
- `scripts/native/test-breath-clips.py`: the breathing clips, each ending in silence, not on a click (#279)
- `scripts/native/test-tile-art.sh`: the asset catalog compiled with actool with every home tile's art present and square (#304, #299)
- `scripts/native/test-host-test-summary.sh`: the host tests' summary on a real failing run: each bundle's totals, then every failing test's name and its assertion lines last, and where the whole output was kept (`native/Build/logs/host-tests.log`); a passing run prints only the totals, and a compile error or a crash shows its line, coloured as swift test writes it (story 1913, context-grabber-h0ma)
- `scripts/native/test-ladder-map.sh`: the ladder's own map, which rungs and UI test classes a change gets, from the real script's dry run (story 683)
- `scripts/native/test-nightly-ladder.sh`: the daily full ladder waits outside its hours, on battery, on a busy CPU or a held build lane, runs once a day, and leaves a failed run's failures (story 1626)
- `scripts/native/test-build-lane.sh`: the build lanes, their locks and simulators, sim-boot and the xcodebuild wait per lane (story 785, #954)
- `scripts/native/test-time-limit.sh`: the repo's own rung time limit, a hang and everything it started stopped (exit 124), a finished command's status kept, the lane count past it unchanged (stories 1505, 1506)
- `scripts/native/test-sim-lane.sh` checks simulator lane selection and refusals, including UUID case, the default lane for Health access and smoke, and the slim after the boot, fully slim when the caller names no profile (stories 1516, 1517, 1518, 1627 and 1932, beads context-grabber-w7nl and context-grabber-c7wt).
- `scripts/native/test-host-lane.sh`: the host slots, six jobs on four, the wait, a killed holder (stories 795, 797, 798)
- `scripts/native/test-install-exercise-analyzer.sh`: the ladder installs Exercise Analyzer's simulator build (its repo's `just build-sim` product, or `EXERCISE_ANALYZER_APP`) before `ExerciseAnalyzerLinkUITests`; with none on the Mac it installs nothing and exits 3, naming the file it looked for and how to build it (the ladder then leaves the class out), and a failed install fails the step (stories 1632 and 1633, context-grabber-3hj9.3)
- `scripts/native/test-lane-env.sh`: the build, simulator and host lane self-tests pass with a caller's `SIM` and lane settings set (story 785, context-grabber-2l07)
- `scripts/native/test-sim-needs.sh`: a UI test class that shows a system service (the widget gallery, Health's access sheet, the photo picker, iCloud) is listed in `scripts/native/sim-needs.txt` with a profile that keeps it, or reviewed as not needing that one service (`slim:<service> <Class>`, which waives only that service; a bare `slim <Class>` fails); a gone class, an unknown profile, a profile outside the kit or an unknown simslim category fails; `profiles` prints the groups' union, with `--suite` a suite script's own classes' (the real chat suite's is `widgets`, the whiteboard suite's `slim`) (stories 1932, 1938)
- `scripts/native/test-sim-slim.sh`: a lane simulator is brought to the union of the profiles it is given (fully slim when none, bead context-grabber-c7wt), switched in place when booted and rebooted only when that doesn't reach the profile, and its reboot waited for (one that doesn't come back fails); a simulator already in the profile, a Mac without simslim, `SIM_SLIM=0`, an unknown profile or a failed slim never fail the run (stories 1627, 1932)
- `scripts/native/test-release-check.sh`: `just pre-merge`'s Release build of ContextCore runs when the branch as pushed changes it, skips otherwise, a failing build ends in a FAIL line and exit 1, and a checkout behind the pushed branch fails without building (story 1519, context-grabber-6ocd). The Release build itself only runs in pre-merge: about 25 s to a minute in a slot, two minutes cold
- `scripts/native/test-merged-tip-check.sh`: `just pre-merge` compiles the app on the branch as pushed merged onto main as the remote has it now, in a scratch worktree under `native/Build/merged-tip/` (never the checkout or the branch): two branches that each compile alone but break the build together fail the second one with a FAIL line naming the compile error, a docs-and-scripts-only branch skips the compile (`MERGED_TIP_CHECK=1` forces it), and a branch that doesn't merge cleanly fails (story 1629). The compile is the Debug build for the iOS simulator with none booted: about 40 s the first time in a slot, under 10 s to catch a break warm, about 30 s for a warm passing build
- `scripts/native/test-hot.sh`: hot reload's wait on a log in the app's format, its start and stop on stand-ins for Xcode and the simulator (a fake account token never reaches the disk or the screen; a second session's incremental build still finds an untouched file's compile command, and another Xcode, a project change, a change to ContextCore's modules or a source file added, renamed or removed makes a new full build, while an edit to a file's content doesn't), the simulator booted with what `sim-needs.txt` says for `@hot` (the kit), and the check on apps, archives and packages of binaries linked both ways (stories 1905-1909, 1925, 1926, 1932)
- `scripts/native/test-hot-delivery.sh`: the cable, `just testflight`, `just ota` and `just deploy` each stop at a build linked for hot reload before the first install, export, copy or upload, and let a plain one through; Xcode, the device, the network and deploy's `deploy-all.sh` are stand-ins (story 1909)
- `scripts/native/test-wasm-essentials-check.sh` (testing `wasm-essentials-check.sh`, which `just test` also runs): the board wasm's own sources use no Foundation-only types such as `NSNumber`, which FoundationEssentials lacks; read JSON numbers with BoardCore's `JSONNumber`. Such a type builds on the Mac and only breaks the wasm build on Larry's VM, where the wasm is built and tested (2026-11-24, `bw_store_clash`)
- The board-store goldens' sums, `scripts/native/board-store-goldens.py` (which `just test` also runs): the shared board-store goldens (`Fixtures/board-store/`: one `bw_store_clash` or `bw_store_encode` input and answer each, and the shared stroke record, run by `StoreClashGoldenTests`) match their `SHA256SUMS`, which the Cockpit's sha-pinned copy checks; `--write` updates the sums after a deliberate change, and Larry is told the new ones (cockpit-8kh)
- `scripts/native/test-ui-timings.sh`: the UI test timing digest against a real run's log
- `scripts/native/test-device-build-check.sh`: the build each device last reported against the last install in the deploys ledger (match, mismatch, no session yet, over the air, unknown), and `just deploy` recording each installed device and checking its next session, with fakes (story 1511)
- `scripts/native/test-pull-logs.sh`: `pull-logs.sh` against a fake devicectl (story 1915): only the device named is read, an iPad's files land in `ipad/`, logs and crashes come with no report yet, and files from an earlier pull aren't counted
- `scripts/native/test-forget-inbox-fixtures.sh`: `forget-inbox-fixtures.sh` against a fake simctl (story 1992, bead context-grabber-e1bz): only the simulator Inbox's `GRABBER_INBOX_FIXTURE` items go, with what lies beside them, while real items, a file named like a fixture whose id says otherwise and anything outside the Inbox stay
- `scripts/native/test-pen-latency.sh`: the board's Pencil-to-frame latency lines read off fake pulled logs, oldest session first (story 1311)
- `scripts/native/test-render-preview.sh`: `render-preview.sh` names a file as Xcode's project does, asks for the iPad, and refuses a missing file, from its dry run (story 1625); and the stale-picture guard: a snapshot is the preview it is named for in Xcode 27.2's and 27.3's naming, never a same-file preview whose name is a prefix, while a long name cut short still counts (story 1971)
- `scripts/native/test-preview-gallery.sh`: `preview-gallery.sh` against a stand-in renderer: every `#Preview` in the app asked for once, in a build lane, each picture in the folder with `index.tsv`, `index.html` and a contact sheet; one that won't render is listed with its error and fails the run at the end; the filter narrows it (story 1971)
- `scripts/native/test-previews.py` (testing `previews.py check`, which `just test` also runs on the branch's changed views): the check on throwaway files: a changed view with no `#Preview` fails unless `scripts/native/preview-exempt.txt` lists it with a reason, a preview outside `#if DEBUG`, one that reaches a web address not ending in `.invalid` or makes the whole `AppModel` fails, and a view that shows a `BugProblemView` needs a preview named for its error (story 1969); and its plan on throwaway files and a throwaway repository: a changed view renders its own file's previews and its `+Preview` sibling's, the fixtures render the previews folder's, and against a base a padding or a comment needs no simulator while a gesture, a button or a new file does, naming the line (stories 1967, 1968)
- `scripts/native/test-ladder-report.sh`: the ladder report keeping a retry, a wrong-device skip and a missing deploy apart, on a fixture (#1038, story 1016)
- `scripts/native/test-xcodebuild-log.sh`: the UI test run wrapper's time limit, retry, flake gate and quarantine (story 1017, after a hang too), hang stop and result bundle wait (stories 790 and 1943), start watchdog, a failure after the screen locked (story 1018), and on a locked screen the skip of the tests that open the mic and the mid-run stop while one is still to run (stories 1022, 1023, bead context-grabber-wm8y) against a fake xcodebuild
- `scripts/native/test-own-child.sh`: the wrapper stops a watchdog at the end of a run only while it is still the wrapper's own child, so a number a watchdog left long ago, since given to another process on a busy Mac, isn't killed (bead context-grabber-tne1)
- `scripts/native/test-smoke-lock.sh`: the smoke's audio checks skipped, and said to be, on a locked Mac (story 827, #419)
- `scripts/native/test-mic-tests.sh`: every UI test that touches a mic control or a call is listed in `scripts/native/mic-tests.txt`, as one that opens the mic (skipped on a locked Mac) or one reviewed as not, and a listed test still exists (bead context-grabber-wm8y)
- `scripts/native/test-fake-cockpit-ops.py`: the fake Cockpit's board ops, which the whiteboard UI tests rely on (stories 814–818)
- `scripts/native/test-board-sessions.py`: the Cockpit's recorded board sessions, vendored scrubbed (stories 1173, 1174)
- `scripts/native/test-fake-cockpit-session.py`: the fake Cockpit playing those sessions back (stories 1173, 1174)
- `scripts/native/test-fake-cockpit-store.py`: the fake Cockpit's board store routes, kept to the real store (cockpit `board-store-s1` a925f69): a batch once per batch_id on its board, the door's 400s, 403 and 404 in the store's words, `ahead` per id, armed refusals applied per id with `landed`, a second add of an id refused as `exists` at the same rev (cockpit 12e08d4), the store's kinds, `ops?since` with bodies after, a deleted board's `{rev, device, by, at}` (stories 1330–1334)
- `scripts/native/test-testflight.sh`: what `just testflight` refuses before it builds, from its dry run (stories 1012, 1013)
- `scripts/native/test-ota.sh`: `just ota`'s arguments and dry run; ota-watch's batch rule and post (stories 1027–1029)
- `scripts/native/test-stamp-build-number.sh`: every build's "Stamp the build number" phase writes the commit count and the commit over the project's placeholders, leaves passed-in values alone, and never fails a build (shallow clone, missing plist), including under `/bin/bash` 3.2 (story 1903, #1585)
- `scripts/native/test-keep-awake.sh`: the keep-awake watcher holds a caffeinate assertion while a fixture run is running, lets go when none is or when it is killed, and a host slot's and a build lane's job hold one for their own life (stories 1956, 1957)
- `scripts/native/test-pipeline-week.py` covers the weekly report on a fixture fortnight across two repos. It checks the merged PR count, headline timings and Codex counts, selected time buckets, the slowest PR and its trace link, and agreement between the page and JSON on headline figures (stories 1964, 1965).
- `scripts/native/test-devices-page.py` covers On my devices on a fixture ledger, sessions and checkouts. It checks the newest real install per device (a test's fake commit and an offer left out), confirmation by the phone's newest session and a mismatch read not confirmed, PRs behind main, an offer as pending, merge to device per install and the median merge to phone, scrubbed upload failures, and the week page's tile, link and JSON (stories 1983, 1984).
- `scripts/native/test-walk.py`: the store walk's `checks.json` with every rung stood in for: the phone's simulator when `SIM` isn't set, `stages` as the walk-the-store skill's list, a simulator rung killed at its time limit as one killed record covering what it never reached (no rows of their own; the skill's judge, when it is on the Mac, reads them killed and exits 2), and a class the rung never ran with its own reason, the mic one only when the wrapper said so (story 1628, bead context-grabber-cd3c.4).
- `scripts/native/test-span.py`: the pipeline's span emitter against a local collector: the trace id from the bead, the parent from `SPAN_PARENT` or the bead's top span, a nested wrap under its parent, the command's output and exit code through with the collector up, down or slow (about 2 s at most), a stopped command, the bead's top span and a span after the fact, and nothing sent without a bead or a collector (stories 1927-1929; a fixture no-mistakes database and checkouts: the bead from the branch or the run's intent, a host slot traced with no `BEAD`, the collector from a pipeline checkout, a run reported as nested steps, rounds, agent turns, parked spells and the merge, once, with no intent text, and an install as its own trace linked to its PRs (stories 1947-1950, 1962); services by kind and the verdict as the run's name, a chat span per model call with tokens and an execute_tool span per command with its exit code from fixture transcripts, a sleep from a fixture power log, no gap over 15 s, no orphan or backwards span, a fallback not an error, a backfill of two repos once that skips a run the first report sent, the gate-checkout parent, a host slot named for its check after its queue span (stories 1952-1963); a short span counted on its parent live and folded in a report with no gap, a check's fixture never reaching the collector (story 1966))
- `scripts/native/test-linux-imports.sh`: Apple-only imports checked against Linux branches, including `#if canImport` and `#if os` (#943, bead context-grabber-cmk); every ContextCore source and test that names a URL-loading type imports FoundationNetworking on Linux (tests since 2026-12-04)
- `scripts/native/test-wasm-imports.sh`: Swift's import prescan rejects Foundation imports active in the board's essentials-only WASI release targets, including the pre-#1728 BoardPlaybackTicker import (story 1930, bead context-grabber-nidy)
- `scripts/native/test-board-wasm-skip.sh`: `just wasm-test` with no wasm SDK, or a Swift toolchain that fails to start, reports SKIP and exits 3. The skip exits 0 with `WASM_TEST_SKIP_OK=1` (story 1931)
- `scripts/native/test-ios-cross-build.sh`: ContextCore and its tests compiled for the iOS simulator, not run, in a host slot with its own kept build folder (`native/Build/ios-sim-tests`; about 15 s the first time, 2 s after). An API iOS lacks, used where iOS sees it, fails here instead of first in the Linux rung's iOS cross-builds (2026-12-04: `Process` in `InboxUploadLiveTests`)
- `scripts/native/test-linux-app-products.py`: the Linux rung's app compile (the package `scripts/native/linux-app-package.sh` writes, read by `swift package dump-package`) links every package product `native/project.yml` gives the app, the widgets and the share extension (read by `xcodegen dump`), so a new one (BugKitTracing, WatchRelayKit) fails on the Mac, not first on Linux. Mac only
- `scripts/native/test-lease-slot.sh`: that `lease-slot.sh` prints a slot's path or nothing, refusing a full pool past the wait, an empty answer and the main checkout, retrying until a slot frees up and failing at once when the lease fails twice with a slot available or there is no treehouse; and that `build-lane.sh run` and `host-lane.sh run` (with a stand-in lockf) refuse branch work in the main checkout without running it but run from main and from a slot (story 1901, bead context-grabber-8w8c), against a throwaway repository with a linked worktree and a stand-in treehouse
- `scripts/native/test-story-ids.sh`: that every user story's ID is used once and sits in its journey's ranges (story 789), with the reserve command against a fake gh and main and a bare repository as the shared ledger's remote, two checkouts standing in for two machines, the pre-merge check on a throwaway repository, including from a detached HEAD (stories 791–794, bead context-grabber-9g0j), and the pipeline's claim check, which fails a branch adding a story ID another open PR adds unless that PR is the branch's own (story 1515; the gate's lint step runs it as `just pipeline-lint`)
- `scripts/native/test-story-commits.sh`: checks links to Context Grabber commits in the stories against the checkout's history and reports each missing hash with its file and line (beads context-grabber-t309, context-grabber-lldg). A link to a commit a rebase replaced, when one branch commit carries the same change (patch-id), passes with a note, and `just pre-merge` renames it on the branch as pushed, in a scratch worktree (never the checkout, its index or its branch), and pushes that docs-only commit to the branch before the merge (story 1638). A Status line's plain-text sha is renamed the same way when a branch commit carries its change, and left alone when none does (bead context-grabber-fhb9; where #1679's own commits exist, the test replays its c91a83f55 → 3f6e2e83b). If a shallow checkout can't verify a link, it fails and asks you to run `git fetch --unshallow` and rerun the check.
- `scripts/native/test-story-tests.sh`: checks that every test a story's Status line names (a test class, `Class.testMethod` or a bare `testMethod`) still exists under native/, and names each one that is gone with its file and line (story 1624). A test in another repo is written with the repo first, `bug-kit:WhatsNewTests`, and is not looked for.
- `scripts/native/test-board-tests-listed.sh`: that every board test file is in the board's own bundle or listed as staying in ContextCore's
- `scripts/native/test-testing-lists.sh`: that this list, the chat suite's and the whiteboard suite's below each name, one line apiece, exactly what their scripts run, the UI classes in name order (story 1502)
- `scripts/native/test-test-select.py`: `just test`'s map from a change to the host checks it needs (story 1951): a story edit runs the story checks alone with no lint, app or ContextCore code runs lint, ContextCore's tests, the iOS cross-build and the story checks (with the checks that read those sources), and scripts, the justfile, the gate's config, the project spec, a path no rule covers, main itself or `--full` run everything; every check the map names is on the list above; in a throwaway repository, a commit, an unstaged edit, an untracked file and both names of a rename are the change, lint runs before the chosen checks, and a failure in either fails the run


## Off the Mac: `just test-linux`

Rung 1L. On a Linux box, with no Xcode, `just test-linux` is the first rung to climb, and an agent with no Mac climbs
it before every push. In order, it:

1. runs `ContextCore`'s XCTests under Linux Swift (all but the few that need an Apple framework, below), then builds
   the board-ops harness and replays the Judge batch to an SVG (#943);
2. cross-builds the package and its tests for arm64 macOS, iOS and the iOS simulator with a Darwin Swift SDK (xtool's):
   compiled, never run;
3. runs an iOS compile with that SDK for App and Shared, the widgets, the share extension and the UI
   tests, each Xcode target as a SwiftPM target in a generated package that takes the BugKit and ThinkACard pins from
   `native/project.yml`. Fetching those packages needs the network; without it, or without the SDK, the step says it
   was skipped. Nothing is linked into an app, signed or launched, and code under
   `#if targetEnvironment(macCatalyst)` isn't compiled (the Mac rung does). The watchOS app build runs on the Mac;
4. runs the host rung's portable script checks (each described in the host list above): the ladder's map
   (`test-ladder-map.sh`), the breath clips and the UI timing digest, the ladder report (`test-ladder-report.sh`), the
   smoke on a locked Mac (`test-smoke-lock.sh`), the Linux import check (`test-linux-imports.sh`), the wasm import check (`test-wasm-imports.sh`), wasm-test's skip (`test-board-wasm-skip.sh`), the build lanes
   (`test-build-lane.sh`), the slot lease (`test-lease-slot.sh`), the story IDs (`test-story-ids.sh`), the stories' commit links (`test-story-commits.sh`), the tests
   their Status lines cite (`test-story-tests.sh`), the vendored board sessions (`test-board-sessions.py`), and this guide's one-a-line lists (`test-testing-lists.sh`). The asset
   catalog check needs `actool` and the signing guard needs BugKit's script, so they stay the Mac's.

The Mac host rung also runs `test-linux-imports.sh`, so it can catch an import problem before a Linux build. The check
requires files using URL loading to import `FoundationNetworking` on Linux (#943). It also flags Apple-only framework
imports in the package's sources and tests unless their branches exclude Linux, such as with `#if canImport(CoreGraphics)`
or `#if os(macOS)` (bead `context-grabber-cmk`).

It prints each step's count or result. It needs a Swift 6 Linux toolchain and SQLite (`libsqlite3-dev`, found through
`pkg-config sqlite3`); the
script's header lists the settings for a toolchain that is not on `PATH`. The Mac's rung 1 still decides: Linux runs
the same tests on another Foundation, and only the Mac's `just test-full` (with SwiftLint, which isn't on Linux, and
the Mac's own swift-format) and its build say the app is right.

A unit that needs an Apple framework is under `#if canImport(<framework>)`, and so are the tests that use it. Where
portable code calls one, Linux gets a stand-in that declines (no image is readable, a label has no outline), and the
tests that need the real one stay on the Mac. Three stand-ins answer instead, so their tests run on both: finding a
message's links (NSDataDetector on Apple, a scan for `http://` and `https://` on Linux), a file's upload type (UTType
on Apple, a table of common types on Linux) and an affine transform (CoreGraphics on Apple, a shim on Linux). The
same tests pass on Linux, but only the Mac's run says the app is right. Left out on Linux:

| What | Why |
|---|---|
| Image reading and shrinking, a picked picture, share-sheet providers | ImageIO, NSItemProvider |
| Label outlines, pasted text | CoreText |
| The audio bridge's script run in a page | JavaScriptCore |
| The mirror fixture written back byte for byte | Linux's JSONSerialization misreads a 17-digit double |

## What kind of change is verified where

| Change | Where it must be verified | How |
|---|---|---|
| Words: documents, comments in Markdown | Nowhere above lint | read the diff |
| Any Swift change, from a box with no Mac | Linux (1L) first, then the Mac's rungs | `just test-linux`; the PR says what still needs the Mac (SwiftLint, the Xcode build, the simulator) |
| Pure logic in `ContextCore`, a rule that needs no screen | Host | an XCTest in `native/ContextCore/Tests`; a new `Board*`, `Whiteboard*` or `Paper*` file is listed in `Package.swift`'s `boardTests` (or `boardTestsInContextCore` if it needs the rest of ContextCore) |
| A script check, the ladder's map | Host | `scripts/native/test-*`, run by `just native-test-host` |
| Mac-only code, or anything else that goes into the Mac build | Mac | `just native-build-mac`; a host test can't compile it, and neither can a simulator build |
| A batch of Larry's board changes: what it will do to a board | Host, on the Mac | `just board-ops` (below); the rules are `BoardOpsTests` and `BoardReplayTests` |
| A UI test | Simulator | that class: `just test-ladder` |
| How a view looks: layout, padding, colour, text, a fixture state | Previews, on the Mac | the ladder's rung 1.7 renders the changed views' previews (below); a change its previews fully show skips the simulator (stories 1967, 1968) |
| What PaperKit or PencilKit does that the whiteboard relies on, an Xcode or iOS update | Simulator | `just native-test-contracts` (below) |
| Chat, the share card (a Safari link) or whiteboard running in the app | Simulator | `just test-ladder --rung 2` for the area's classes, `--full` for its suite |
| Watch Chats, a thread, a reply, a new chat, Decisions, complications, the phone relay and watch installation | Host, simulator or paired devices | [Apple Watch verification](#apple-watch-verification) |
| The timer, breathing, Places, the mirror, the card, the Cockpit, the daily strip, the eulogy or the links running in the app | Simulator | `just test-ladder --rung 2` for the feature's own classes (the map below) |
| Running any other screen in the app (a call, an iPad's windows, the home screen itself) | Simulator | the feature's own rows below or `just test-ladder --all` when the ladder has no mapped class |
| HealthKit, GPS, the audio session, widgets, Live Activities, Shortcuts, the voice bridge, the OLED | Phone | the phone-only rows below, then `just pull-logs` |

### Apple Watch verification

- **Host.** `just test` runs `WatchRelayKitTests` for the relay envelope, row metadata and order, a thread's
  last messages (which show, who wrote them, where long ones are cut), a reply's states and
  its id on *Retry*, a new chat's states, its id on *Retry* and when it holds *New chat* off, an ask's option order and marks, which ask read, answer or snooze lands (the phone's presets, its reply, "not sent" against unconfirmed), an alert's ask id, the moment an ask screen ignores taps after a different decision appears (story 1766), the complications' counts
  (the newest of each wins, a dash before any), their links, ordered read marks, and routing with scripted transports.
  On the iPhone side, `ChatReadClockTests` cover the rows returned after overlapping Chats reads, including a newer
  failure. On the watch side, `WatchChatsReadsTests` check which read can apply its response and ask about a waiting
  new chat when a read-mark reload overlaps a refresh, in both response orders.
  The package's Linux rung also runs those tests.
- **Simulator.** On the Mac, check the Chats, thread, reply, new chat and Decisions layouts in their fixture previews and launch `GrabberWatch` on a watchOS
  simulator in a build lane to check the screen and its no-iPhone state. A Debug `GrabberWatch` launched with
  `GRABBER_WATCH_GALLERY=1` shows the complications' faces (all but the corner) to screenshot, and
  `cards` and `cards-empty` the Smart Stack card at its 46 mm size (current and old; none waiting and never counted): the command line can't
  put one on a watch face, and `simctl openurl` fails on watchOS (error 115), so their links are host-tested only.
  `GRABBER_WATCH_SNOOZE=ask|choose|snoozed|away|unconfirmed` opens one state of a wrist snooze (stories 2041–2043).
  `GRABBER_WATCH_HABITS=1|away` opens Chats scrolled to today's habit line from fixtures, in reach or greyed out of
  reach (story 1799); its taps do nothing, as the watch simulator has no paired iPhone, so the phone's side of a read
  or tap is smoked on the iPhone simulator through `GRABBER_WATCH_REQUEST=habits|habit:<item>`.
  Launch with `GRABBER_WATCH_SEEN_CHECK=1` to open a fixture thread of unread replies. Scroll quickly past a reply,
  then hold the end of a regular reply and the cut reply's "… more on phone" line on screen for at least 0.6 seconds
  each. Check the watch's `seen-check` log for the ends held on screen.
  The iOS simulator build and a device archive
  from `just testflight --archive-only` can establish embedding and a matching build number.
- **Paired devices.** Use an iPhone and Apple Watch to check the relay with an isolated Cockpit, including pull to
  refresh, a thread's messages and *Refresh*, and reading consecutive replies on the watch (including a skipped reply,
  replies in the same second, and retry after a Cockpit outage). Check that Chats and the unread count catch up.
  Also check a reply by dictation, scribble and quick reply (delivered, waiting on the
  iPhone, deleted there, out of reach, and *Retry* posting once), a new chat (opening once made, waiting on the iPhone, deleted there, out of reach, landing with
  another screen open, and *Retry* making one thread), failure (the line in sight, with a hung Cockpit named as the Cockpit) and
  reconnect with a thread, *Decisions* or an ask open, answering a decision (done, refused, answered elsewhere, changed, unconfirmed, out of reach), a mirrored
  "New decision" alert's tap, the complications on a real face and the *Top decision* card in the Smart Stack (the iPhone's push of both counts and the top decision, the watch's own reads, and each
  tap's landing), and to verify installation from `/builds`. The current build lanes cannot exercise
  a paired iOS and watchOS simulator run (bead `context-grabber-16dt`).

## Climbing: `just test-ladder`

`just test-ladder` climbs from rung 0 and stops at the first failure, printing the seconds per rung and the rung it
stopped on (story 683). It reads the change from the branch since `origin/main`, committed or not (`--base <ref>` for
another base). A rung with nothing to answer is skipped: the Mac and simulator builds aren't run for words, host tests
or test scripts alone, and a UI test isn't in the Mac build. `--dry-run` prints the rungs and classes and runs nothing;
`--changed <path>` tries the map on a path; `--rung <n>` runs one rung. It never climbs to the phone.

Rung 1.7 uses [the preview renderer](#a-views-preview-as-a-picture-just-render-preview-story-1625) after the Mac build.
It prints each PNG's path and time and leaves the pictures in `native/Build/logs/previews/<run id>/` by default.
`NATIVE_LOG_DIR` changes the log root. `--rung 1.7` selects only the render rung, and `--dry-run` lists the previews,
which changed files they cover, and why the other changed views still need the simulator. See the
[previews spec](superpowers/specs/2026-12-14-previews-first-design.md) for preview lookup and coverage rules
(stories 1967, 1968).

A covered file adds no mapped UI test class or smoke section. If the remaining changes need no simulator, the
ladder skips rung 2. `--all`, `--full` and `--rung 2` retain their usual simulator selection regardless of preview coverage.
With previews enabled, a planner error stops the ladder before it prints the plan, including in `--dry-run`.
A failed render or a missing fresh PNG stops the climb on rung 1.7. A `TaskTimeoutError` from Xcode or a bridge
that closes before answering stops the climb with exit 75 (`unavailable`). `LADDER_PREVIEWS=0` disables both
preview planning and rendering and restores the regular simulator selection.

After every run of UI tests, wherever it ran from (the ladder, a suite script, `xcodebuild-log.sh` directly), the run
says where its time went (story 745): the slowest tests, each class's total and how much of it was launching the app,
the steps XCUITest retried, and the kinds of wait of a second or more that cost the most. It also appends one JSON line
per test to `ui-timings.jsonl` beside the run's log (`UI_TIMINGS_JSONL` names another file), so a change meant to
speed the runs up can be measured against the runs before it. `scripts/native/ui-timings.py <log>` reads any saved log.

A run of UI tests keeps its result bundle beside its log, named for the run (`native/Build/logs/<name>.xcresult`, the
last run of that name replacing it), and a failed run names it: the screenshots and view trees its failed tests kept
are there, `xcrun xcresulttool get test-results summary --path <bundle>` for the results, and `xcrun xcresulttool
export attachments --path <bundle> --output-path <dir>` for the pictures. When xcodebuild sits quiet after the last
suite closes, the run waits for it to finish writing the bundle (up to 120 s, `XCODEBUILD_BUNDLE_SECONDS`) before it
stops xcodebuild; stopped sooner, the bundle can't be opened (story 790). A simulator run in which any try failed
also keeps the session logs the app wrote during the run, in `native/Build/logs/<name>.session-logs/`, and names the
folder: the next run's install clears the app's container, and with it the board's own account of what went wrong
(story 1514). Filter on the [session log's `ui_test` field](DEBUGGING.md#the-session-log) to list candidate files
for a test.

```sh
jq -r 'select(.ui_test == "WhiteboardTurnUITests/testHoldingTheMicPicksTheMicrophone") | input_filename' path/to/session-logs/*.jsonl
```

A retried case that launches the app on both attempts leaves two candidate files. A class sharing one running app
(story 672) keeps the original test's name until a test relaunches the app.

For paths that need the simulator, `scripts/native/test-ladder-map.sh` checks the class map against the real
script's dry run.

| Changed | UI test classes |
|---|---|
| A test file | the classes it declares, and any that inherit them; `IPadUITests` (story 150), which skips on a phone, runs on the iPad's simulator (the whiteboard's), here and under `--all`, in a run of its own after the whiteboard's classes; a test of it that skips there fails the step, as a skip on the iPad can only be the wrong destination, and the step prints how many passed and skipped (#1037, story 1015) |
| Chat or the Inbox, in the app or `ContextCore`; the chat suite's script; the fake bridge | chat's |
| The whiteboard, in the app or `ContextCore`; the whiteboard suite's script | a rule in `ContextCore` runs only the classes that show it (paste, lines and pages, the board list, the turn and ghosts — the picture's frame, Larry's clock and the note among them; stories 753, 756), Larry's question cards, in the app or `ContextCore`, run `WhiteboardQuestionUITests` and `WhiteboardAnswerCardUITests`; the app's board fixture hook runs `WhiteboardRowDeleteUITests` and chat's `ChatImageUITests`, the two that launch with a fixture board (story 784); the board's views, its hooks in `ContextCore` and the suite's script run every class: the whiteboard's, on an iPad simulator (`WHITEBOARD_SIM`, default *iPad Pro 11-inch (M5)*; the iPhone's is shut first, and the iPad's stays up for the next climb). An iPhone only looks at boards (story 746): that is the smoke's whiteboard section on the iPhone, from the session log (no New board, its own board look-only with the bar's reason), so no class runs on the iPhone and there's no second test session (story 770) |
| The share card's extension (`native/Share`) | `ShareCardUITests`, in chat's run with the fake Cockpit |
| The share card's rules in `ContextCore` (`ShareThreads.swift`, `ShareCardState.swift`) | chat's and `ShareCardUITests` |
| The fake Cockpit | chat's, the whiteboard's and `ShareCardUITests` |
| A file that drives PaperKit (one that imports it: the board's canvas and whatever it is split into, the reword and to-text flows, the scratch-out, the shape snapping), the tool the board reads, its ink kinds and its board files; the contract tests themselves, their stage and its hook | the contract tests (`GrabberNativeContractTests` and `PaperKitTouchContractUITests`, story 1021) on the iPad's simulator, in a step of their own after the whiteboard's and the iPad's classes, with no retry; beside the classes the file has of its own. The contracts' own files run them alone, with no whiteboard class and no smoke |
| The replay of Larry's board changes on a copy of a board (`BoardReplay.swift`), and the board-ops harness | none, and no smoke section and no simulator build (#1036, story 1014): the app never runs the replay, so no screen can show it. The host rung's replay fixtures (`BoardReplayTests`, `BoardMarksReplayTests`, `WhiteboardWordsOnlyTests`) hold it, and the Mac build still compiles the replay, as the app links the package. The planner and applier it calls (`BoardOps*.swift`, `BoardOpApplier.swift`) are the canvas's too and run every whiteboard class; a change to both the replay and the canvas gets the union. The route holds while the app never calls the replay: once it does, the replay goes back to the whiteboard's every-class row |
| The Gym Timer, in the app or `ContextCore` | `GymTimerDialsUITests`, `GymTimerUITests` |
| Breathing, in the app or `ContextCore` | `BreathePresetsUITests`, `BreatheStyleUITests`; when a session is saved to Health is `BreathSessionTests`, on the host |
| Places, in the app or `ContextCore` | `PlaceIconUITests`, `PlacesUnnamedUITests`, in a run of their own: the ladder first installs the build, copies the real export to the app's `Documents/import-fixture.db` and launches the app once to import it, failing the rung if the import's event doesn't come |
| The mirror (Today, a metric's detail), in the app or `ContextCore` | `HomeTodayCardUITests`, `MetricDetailUITests`; the Health source's file, `BreatheMindfulUITests` too: its 60 s session is the one check that a sample reaches Health (story 770). `AppModel.swift`'s save stays unmapped, as that file is in a fifth of changes |
| The card, in the app or `ContextCore` | `CardUITests`, `TodaysHandUITests`; the role of the day's file, `TodaysHandUITests` alone |
| The Cockpit, in the app or `ContextCore` | `CockpitBackUITests`: Back, Cockpit and Done, then the page's ☎ in the same launch (#905) |
| The usage strip's files (`Usage*`, `CockpitUsage.swift`), in the app or `ContextCore` | `UsageTileUITests`, which needs the real Cockpit reachable from this Mac: a Cockpit change off the tailnet doesn't run it |
| The daily strip, in the app or `ContextCore` | `DailyStripUITests` |
| The eulogy, or the song's player or the blog's links in `ContextCore` | `EulogyUITests` |
| The links, in the app or `ContextCore` | `LinksUITests` |
| The supermix link in `ContextCore` | `WorkoutSupermixUITests` |
| A held tile's choices in `ContextCore` | `HoldPopoverUITests` |
| Words, host tests, the home tiles' art, other scripts | none |
| Any other app code (a call, the archive, the Live Activity, an iPad's windows, the files at the app's top level); a helper the UI tests share | none, and the output names the path and `--all`, which runs every UI test class |

A feature's row is its directory under `native/App` and the one of the same name under `ContextCore`'s sources (#795).
A class is in the map only if it runs on the ladder's simulator and opens that feature, and the map's check fails when a
class it names is gone. A file whose feature isn't its directory's has a row of its own. The windows have no row, nor
their ledger in `ContextCore`: `IPadUITests` opens the home screen's launchers, not a second window, and `MacKeysUITests`
exists only in the Mac build.
`HealthAccessUITests` stays the smoke's.

**One running app per class** (story 672). A launch costs 5-9 s a test. A class whose tests start on the same screen
gets its app from `SharedApp.open(environment, for: self) { app in … }`: the first test launches, and each later one
gets the running app back through the closure, the class's own way back to where its launch hook lands (a Back tap).
Not a link home: XCTest then waits for the app to idle, 33 s on the chat list. A failed test, another class or another
environment launches fresh. `ChatArchiveUITests` went from 56-70 s to 26 s.

A whiteboard class list is the suite less its fake-Cockpit report checks, so a change to the whiteboard's app code
costs about the suite's time; a change to one test file costs that file. `--full` runs the whole suite of each area the
change touched, in place of that area's classes.

The Mac, previews and simulator rungs run in build lanes, one job per lane (stories 785, 1967, #954). The previews
rung has a 30-minute time limit. The lane count is `BUILD_LANES`,
else one per 12 GB of memory (`sysctl -n hw.memsize`), at most four and at least one: four on the 48 GB M5 Pro, one on a
16 GB Mac. `scripts/native/build-lane.sh run <command…>` takes the first free lane's lock, waiting only while every lane
is busy (up to an hour, then exit 75), and exports `BUILD_LANE` (its number) and `BUILD_LANES` to the job. Lane 1's lock
is `~/tmp/agent/locks/build.lock`, the one every older checkout takes, so those still exclude lane 1; lane N's is
`build-N.lock`. With one lane it is exactly `lockf -k -t 3600 ~/tmp/agent/locks/build.lock`, as before lanes. Inside
the lock come the wait for other xcodebuilds (below), then the time limit and `caffeinate -i` (the simulator rung
`caffeinate -d -i`, story 782), so the time limit counts only the rung's own run. The time limit is the repo's own
`scripts/native/time-limit.sh <minutes> <command…>` (stories 1505–1507, bead context-grabber-xmwp): past its minutes it stops
the command and everything it started (TERM, then KILL 5 s later) and exits 124, so a hang frees the lane; it needs no
`~/gits/mac-driver`. `LADDER_TIME_LIMIT` names another (mac-driver's `bin/time-limit` takes the same arguments). One that
can't be found stops the rung with exit 2 and says so, rather than running with no limit. mac-driver's is a zsh script
and zsh reads `~/.zshenv`, so the ladder passes the lane's `BUILD_LANES` past the time limit again rather than trust
what arrives. A lane job, and a host slot's job (below), holds `caffeinate -i -s` from the moment it asks for a lane or
slot until it ends, however it ends (story 1957); the Mac-wide watcher for pipeline runs is
`just keep-awake-install` ([spec](superpowers/specs/2026-12-13-keep-awake-design.md), story 1956).

**Simulator lane ownership.** `sim-boot.sh` checks its boot target, and `xcodebuild-log.sh` checks the iOS Simulator
destination named for a `test` or `test-without-building` run. Both accept a name or a case-insensitive UUID. The guard
refuses with exit 64 and explains how to proceed when a command targets a lane's simulator from outside its owning
lane. Builds and targets with no owner pass the guard. Device names of the form `<model> lane N` belong to lane N.
Lane 1 owns the configured and default model names listed below.

`sim-smoke.sh`, `test-chat-ui.sh` and `test-whiteboard-ui.sh` take the first free lane when started directly.
Pass the model name or a lane simulator's UUID to select that model in the acquired lane. To apply a time limit
to the run itself, take the lane first (the lane keeps the Mac awake), as in
`scripts/native/build-lane.sh run scripts/native/time-limit.sh 30 scripts/native/test-chat-ui.sh "iPhone 17"`.

**Health access for the simulator smoke.** From outside a lane, `just native-sim-health` and `just test-sim`
both take lane 1 before starting work. From inside a lane, both use the current lane. Use the same `SIM` model
for the grant and the smoke. The smoke reports a HealthKit skip if the fixture-completion event never arrives.
The copy and refresh commands below explain how to carry lane 1's grant to other lanes.

**Host builds and tests take a host slot.** Twenty agents running `just test` at once loaded the 18-core Mac to 281
(2026-11-22), and build lanes only cover Xcode. So swift-format and SwiftLint
(`just native-lint-format`, `just native-lint`, rung 0), every host check (`just native-test-host`) and the Mac Catalyst
build (`just native-build-mac`) each run in `scripts/native/host-lane.sh run <command…>`. `HOST_LANES` sets the
machine-wide slot count. The default is a quarter of the cores, at most four and at least one (four on the M5 Pro).
Slot N's lock is `~/tmp/agent/locks/host-N.lock`. While every slot is busy the slot wrapper reports its wait once,
polls, and gives up after `HOST_LANE_WAIT` seconds (an hour) with exit 75 (stories 795, 797 and 798). The job gets
`HOST_LANE` and `HOST_LANES`. The locks are lockf's, so a holder that dies, even by `kill -9`, frees its slot at once
and a lock file left behind holds nothing (a killed `lockf` leaves its command running unseen by the slots, as a
killed build lane's does). A command that calls the slot wrapper again
reuses its slot while that slot's lock is still held in the same lock directory (story 1940). When a job needs both a
build lane and a host slot, acquire the build lane first. A slot wait inside the Mac rung counts in its time limit. The
`swift` binary itself is not wrapped: a raw `swift test` takes no slot, so run a host test by hand as
`../../scripts/native/host-lane.sh run swift test --filter <Tests>` from `native/ContextCore`. `test-linux` takes no slot
(Linux has no `lockf`, and it runs only there). `scripts/native/test-host-lane.sh` checks it with real locks in a
temporary folder: six jobs on four slots, never more than four at once, the waiting line, the hour's exit 75, and a
killed holder.

**Each lane has its own simulators.** Lane 1's are the named ones (`SIM`, default *iPhone 17*, and `WHITEBOARD_SIM`,
default *iPad Pro 11-inch (M5)*), as on a one-lane Mac. Lane N's are *iPhone 17 lane N* and *iPad Pro 11-inch (M5) lane
N*: `scripts/native/sim-udid.sh` resolves a name to the job's lane's device, and the first time a lane needs one it is
cloned (`simctl clone`) from lane 1's while holding lane 1's lock, lane 1's shut down for it, so the copy keeps the
Health grant and the seeded data. If lane 1 stays busy for ten minutes (`BUILD_LANE_CLONE_WAIT`), the lane gets a fresh
simulator of the same model and runtime instead, and says it needs `BUILD_LANE=<n> just native-sim-health` once.
`just native-sim-lanes` makes every lane's copies ahead of time, waiting for lane 1 up to an hour. It never replaces a copy that exists, so after lane 1 gains something (`just native-sim-health`, seeded data) run `just native-sim-lanes refresh` (stories 786, 787): lane by lane, holding that lane's lock and then lane 1's, it deletes the lane's copies and copies lane 1's again; a busy lane, or a busy lane 1, is skipped and named, never given a blank simulator, and the exit is 75 (`BUILD_LANE_REFRESH_WAIT` seconds to wait for a lock, none by default); a lane whose copy fails is named, the rest are still tried, and the exit is that failure's. `just native-sim-lanes list` (story 788) prints each lane's copies with their ids and states, or *missing*, and changes nothing. The fake Cockpit's
and bridge's default ports move up by ten per lane (`BUILD_LANE_PORT_OFFSET`), so lanes never collide on a port.

**One booted simulator per lane, left booted between runs; switched only when the device changes** (stories 980–983,
985). Every script that needs a simulator goes through `scripts/native/sim-boot.sh <name|udid>`. On a one-lane Mac it
shuts down this app's *other* booted simulators (one takes about 10 GB of a 16 GB Mac), as before. With more lanes it
shuts down the lane's other device, never one whose lane's lock another job holds, and an idle lane's only to keep the
booted count at or under the lane count. A simulator that belongs to no lane is another app's (Exercise Analyzer's,
Magic Monitor's): it is never shut down here and counts toward that total (story 1934). The Mac's simulators are shared
by BugKit's rule for every app ([bug-kit `docs/ops/simulators.md`](https://github.com/idvorkin/bug-kit/blob/main/docs/ops/simulators.md)):
a simulator is in use while its lock, `~/tmp/agent/locks/sim-<name>.lock`, is held. So a lane job holds its own
simulators' locks for as long as it runs, named or given as a udid, and the contract tests' `CONTRACT_SIM` (story 1935;
it waits `SIM_HOLD_WAIT`, 600 s, for one another run holds, then exits 75). Another app may shut down an idle lane's
simulator to make room but never a busy lane's; `sim-boot.sh` counts and boots under the shared
gate lock `sim-gate.lock`, so two apps never both take the last room (story 1936; `SIM_GATE_WAIT`, 600 s, then exit
75, nothing booted). It boots its own only if it isn't up
(`simctl bootstatus -b`). Nothing shuts it down when it ends, pass or fail: each iOS 27 boot writes about 300 MB of wallpaper snapshots
(`PRBPosterExtensionDataStore`) that are never evicted, and spikes the CPU. On 2026-11-14 that was 31 boots, and on
2026-11-17 the snapshots filled the disk. The rung's iPhone steps (chat, places, the other classes, the smoke, the chat
suite) and its iPad steps (the whiteboard's classes and suite, then the iPad's own classes) run as two groups, the device already booted first, so a
climb switches device at most once. Until story 982 finds why keys reach the app only in the first test after a boot,
the iPad is still fresh-booted when `WhiteboardPasteUITests` runs, and only then. Story 1972 (bead
context-grabber-cd3c.1) bounds the ladder's fresh-boot and hot-cleanup shutdowns, the shutdowns and boots used to select
a lane's simulator, the boot wait after slimming, and the booted-device inventories used for ordering and lane
capacity. The per-call limits are 120 s for shutdown (`SIMCTL_SHUTDOWN_S`), 600 s for boot (`SIMCTL_BOOT_S`), and 60 s
for inventory (`SIMCTL_LIST_S`). The whiteboard suite's own fresh shutdown, simulator lookups, slimming inventory and
wallpaper pruning are outside these limits. If a bounded call times out, the log names the simulator, says
CoreSimulatorService looks wedged and lists any simulator processes at 50% CPU or more (bead context-grabber-8qtw).
The service stays running. A timed-out fresh shutdown fails that step and the ladder proceeds to the next iPad step.
A failed boot stops the rung. A lane boot starts only after a successful inventory, and a timed-out shutdown or
inventory there stops it before any boot or prune.

When macOS records a thermal or performance warning (`pmset -g therm`), the rung tries to shut down its simulator at
the end and reports a successful shutdown once it completes (story 983). The wallpaper snapshots of every shut-down
simulator are deleted before a boot and again when the rung, the
whiteboard suite or the smoke ends (`scripts/native/sim-poster-prune.sh`, stories 984 and 987), whatever the free disk: a booted
simulator's are never touched (each device's state is read again just before its delete; story 988), PosterBoard rebuilds about
300 MB on the next boot, one line names the simulators and the MB freed, and a failed prune never fails the run (story 989). Don't `xcrun simctl shutdown all` after a run; that is a heat stop's, not a habit. A lane's simulator runs slim (story 1627): `sim-boot.sh` calls `scripts/native/sim-slim.sh`, which, when [simslim](https://github.com/MobAI-App/simslim) is installed (`brew install mobai-app/tap/simslim`, by hand), turns off the daemons a test run never needs, once per simulator (it persists across reboots), keeping Siri and dictation, Health, iCloud, Photos and Widgets (with Widgets off the widget gallery lists none of the app's widgets), plus one daemon from its "other" set, `com.apple.linkd` (it indexes App Intents; without it a widget's `Button(intent:)` finds no metadata and the tap does nothing). It saves memory, not test time. Paired on one iPad lane simulator with Widgets on (2026-11-25): idle a minute after boot it ran 120 processes and 16.6 GB summed RSS (shared pages counted more than once) against 214 and 29.9 GB stock, CPU 0.3% against 1.4%. The same rung-2 classes and smoke took the same time slim and stock (184 and 178 s, 194 s on the other stock run), within a second or two per class; the disk image is unchanged. So it lets more lanes stay booted, it doesn't make a run faster. `simslim off <udid>` restores one, and `SIM_SLIM=0` skips it.

**Each test group says what its simulator needs** (story 1932, bead context-grabber-w29m; spec [2026-12-10-simulator-needs-design.md](superpowers/specs/2026-12-10-simulator-needs-design.md)). Story 1627's keep-list costs 1.7 GB per booted simulator (lane 1's iPad, 2026-12-10, idle a minute after each switch: 4.61 GB footprint with it on, 2.87 GB fully slim, both rounds alike; 10.17 GB against 2.87 GB on one that had been running tests with it on, some of that the processes the switch ended with it), and three quarters of the rung's time is classes that need none of it. So `scripts/native/sim-needs.txt` lists each test group that needs a system service, `<profile> <Class>`, `<profile> @smoke:<section>` (a section of the launch smoke) or `<profile> @hot` (hot reload) with a `# why` (a class that shows a service's sign but was reviewed as not needing it is `slim:<service> <Class>`, which waives that service alone), and each profile is a committed simslim JSON in `scripts/native/sim-profiles/`: `slim` (nothing kept), `widgets` (Widgets and `com.apple.linkd`), `health`, `icloud`, and `kit`, story 1627's whole keep-list. A group with no line runs fully slim. The ladder brings each device's simulator to the union of what that device's steps declare before it runs them (fully slim for the whiteboard's and the iPad's classes), and says which; a booted simulator switches in place with `simslim disable`/`enable` in 4-8 s, and reboots (`simslim on --profile`) only when that doesn't reach the profile, as on a new clone. Everything else that boots a simulator declares too (bead context-grabber-c7wt): the suites by their own classes (the chat suite keeps Widgets for `LarryWidgetUITests`, the whiteboard suite runs fully slim), the smoke, alone or on the ladder, by the sections it runs (the mirror's needs Health, the whiteboard's iCloud, the call's Widgets, the rest nothing, so a timer-only smoke runs fully slim), the Health recipe and the contracts by their classes, the walk and the nightly ladder through the ladder, and hot reload by its `@hot` line, the kit. A caller that declares nothing gets a fully slim simulator; the needs check and the simulator rung are what catch one that needed more. `scripts/native/sim-slim.sh <udid> <profile…>` applies profiles by hand; `simslim verify <udid> --profile scripts/native/sim-profiles/<name>.json` says whether one is in it. `scripts/native/sim-needs.py check` (in `just test`) fails a class that shows a service (the widget gallery's *Add Widget*, Health's access sheet, the photo picker, iCloud) without a line keeping it, so a new widget or Health test can't land on a slim simulator unnoticed; it can't see a service the app reaches with no sign in the test, which is why the list was set by running every class fully slim.

**UI tests need the Mac's display on; on a locked screen only the tests that open the mic are skipped** (stories 782,
1022, 1023, 1509; bead context-grabber-wm8y). With the display off they don't start, and running ones stall: on
2026-11-16 the whiteboard step sat 17 minutes before its first test on a dark Mac, against about 30 s once the display
came on, and a run that morning spent two hours in tests that pass in ten minutes. So the simulator rung holds the
display on (`caffeinate -d`), lights it first (`caffeinate -u`), and story 783's watchdog stops a run that still doesn't
start within 3 minutes. A locked screen with the display on is a different thing: every UI test runs on it as on an
unlocked one, except a test that opens the mic, which crashes the app in Apple's audio toolbox because a locked Mac
starves the simulator's audio server (beads 2v63, 208e). Evidence: on 2026-11-21 the screen was locked from 19:00:19 to
19:02:34, and the PaperKit touch contract UI tests, the contract tests, ChatReaction and ChatSkillThread all passed in
that window, the voice-button test the only failure; on 2026-11-22 at 22:42, locked throughout,
`WhiteboardTitleRenameUITests` started within seconds on the iPad simulator and passed 2 of 2 in 25 s. So on a locked
screen a simulator test run skips the tests `scripts/native/mic-tests.txt` lists as opening the mic (`-skip-testing`),
names each one on screen and in the ladder's ledger (`locked_skip`) to rerun unlocked, and runs the rest; a run that
named only such tests doesn't start (exit 75), and one that ran nothing else isn't a pass (exit 75). A screen that
locks during a simulator test run stops it only while one of its tests that open the mic is still to run (story 1023);
a test that fails after a lock on a run off the simulator sends the run back with exit 75 (story 1018, below).
`scripts/native/mic-tests.py check` (in `just test`) fails when a UI test touches a mic control or a call and is on
neither the list's `mic` lines nor its `reviewed` ones, so a new test that opens the mic can't run on a locked Mac
unnoticed.

**Never run a simulator rung while more xcodebuilds run than the Mac has lanes.** Startup waits fail under contention,
and a run under contention counts as failed and is rerun, not debugged. The lock doesn't cover this, since a device
build skips it. `scripts/native/xcodebuild-idle.sh` waits while as many other xcodebuilds run as there are lanes (on a
one-lane Mac: any other) before the Mac, previews and simulator rungs and `just test-sim` start, says so, and refuses
with exit 75 after half an hour (`XCODEBUILD_IDLE_WAIT`). If more than the lane count run together during the rung, it
says so at the end: a failure is reported as contention. A pass stands, with a note,
because contention makes a test fail when it shouldn't, not pass.

**Every UI test run has a time limit, one retry and a short hang wait** (story 689). The wrapper all test runs go
through gives each case two minutes, runs a failed case once more on its own rather than the whole list again
(`UI_TEST_RETRY=0` turns that off), and stops an xcodebuild that prints nothing for 10 s once the run's last suite has closed
(`XCODEBUILD_IDLE_SECONDS`) and its result bundle is written (story 790), taking the result from the log's last closing suite line.
It polls for suite closure with one-second sleeps. After sending TERM, the wrapper polls for exit with tenth-second
sleeps and continues as soon as it sees xcodebuild exit. It sends KILL after 50 unsuccessful polls, or after 20 for
the screen-lock stop (story 1943). A run of built tests
(`test-without-building`) whose first suite hasn't started within 180 s (`XCODEBUILD_START_SECONDS`; a healthy start,
the simulator's boot included, is under a minute) is stopped and fails with exit 75, naming the dark or locked screen
as the likely cause and saying whether the screen is locked now (story 783). A plain `test` compiles first, so it isn't
watched for its start. The timing summary counts a
retried case once and names every case that passed only on its retry: that is a flake to fix, not a pass to forget, so
the run fails for it with exit 65 even though xcodebuild called it a success (story 1017). If the flake check can't
complete, a run with a failed try exits 65 and says the flakes weren't checked, even after a hang or screen lock.
A run with no failed try keeps its ordinary result. A timing ledger write error leaves a completed flake verdict in
effect (bead `context-grabber-z8p7`). A known flake someone is chasing goes in `scripts/native/ui-quarantine.txt`,
one `Class[.test] <bead or #issue> <why>` per line (a line with no
tracker is ignored): it still runs, retries and is named as quarantined, but doesn't fail the run. Take its line out
when the bead closes. A run asked to repeat a passing case (`-test-iterations N`) repeats it; repeats are not retries.

The host rung has no report suites to skip: nothing in `native/ContextCore/Tests` prints (checked 2026-11-05, 985
tests).

`just device` (story 1985) needs the iPhone's hardware UDID: `DEVICE=<udid>`
in the environment, or one line in `scripts/native/phone-udid.local`, which is gitignored because the repo is
public (`xcrun devicectl list devices` shows the id). Without either it stops with a line saying so. `just device ipad`
installs on the iPad in `ipad-udid.local`, and `just device <udid>` on any other device. `bugs-check`
needs no ids. `pull-logs` reads the phone alone (`DEVICE=<id>` names another device, `just pull-logs ipad` the iPad in
`ipad-udid.local`); its logs, reports and screenshots land in `~/tmp/agent/grabber-logs/<phone|ipad>/`. A device that
is not reachable is named. `just device` builds under the Mac's one signing lock
(`~/tmp/agent/locks/xcode-signing.lock`, shared with every app and agent), so it waits while another signing build
runs; run it bare, not inside another `lockf` on that lock. Its xcodebuild runs through BugKit's `signing-guard.sh`
(bug-kit#53, from the pinned SwiftPM checkout): without an App Store Connect key it waits while the Mac is locked
rather than start a provisioning build, and Xcode's "No Accounts" fails it with exit 78, so nothing installs; with
the key it signs at once, locked or not ([DEPLOYING.md](DEPLOYING.md#signing), story 1973).

The simulator cannot be shaken or tapped from a script, so the app reads **launch hooks** from the environment
(pass them through `simctl` as `SIMCTL_CHILD_<name>`); checks wait for an event in a *new* launch's log instead of
sleeping, so a slow start cannot reuse the previous result ([`scripts/native/sim-smoke.sh`](../scripts/native/sim-smoke.sh)).

**A locked Mac seems to starve the simulator's audio** (and with the display off, the UI tests don't start at all:
story 782 above) (#419: first inferred from comparing locked and unlocked runs of the
same code; on 2026-11-21 one case was traced, below). Timer cues come late or empty, the keepalive fails, breathing is silent and the
real-audio call can hear only zeros, on code that passes unlocked. Zeros for the whole call make the app re-arm the
mic, find no sound after it and file an automatic report, which is right for a real call (#364: unlocked on
2026-11-19 the same call heard the mic from its first buffer and filed none). The eulogy song failed the same way (#692; whether the Mac was locked then isn't known): on 2026-11-05 the song took 15 s to load and the system's player would not start it, nor a fresh one, and on 2026-11-19, unlocked, the same tests passed with a 0.2 s load. So `EulogyUITests` names the problem the sheet shows when the song doesn't play, and that is the sign to unlock and rerun. Since story 827 the smoke skips those checks while the
Mac's screen is locked (the timer and its voice, breathing, the real-audio call): each prints *skipped: Mac screen
locked*, the run's last lines count them as skipped, not passed, and a rerun unlocked is what checks them. A screen
that locks during one of them can still fail it; the line at the end says so. `scripts/native/test-smoke-lock.sh`
checks the skip with the lock probe faked (`SMOKE_LOCK_PROBE`), in `just test-full`.

**A closed lid deafens the real-audio call** (story 1025, bead `context-grabber-qj5y`). The simulator's microphone
is the Mac's default input, and with the lid closed (an external display, clamshell) the MacBook's built-in
microphone delivers exact zeros. The call re-arms the mic, still hears zeros and files an automatic report, which is
right for a real call. On 2026-11-22 all three real-audio calls run with the lid closed (10:03, 10:06 and 12:09 PST,
the lid shut since 09:28) heard only zeros, and every real-audio call run with the lid open since 2026-11-19 heard
the mic. So the smoke skips the real-audio call while the lid is closed and the default input is the built-in
microphone: it prints *skipped: Mac lid closed, the built-in mic hears nothing*, the run's last lines count it as
skipped, not passed, and a run with the lid open (or another input chosen as the default) is what checks it. The
timer and breathing only play sound, so they still run. A clean call is judged on its own log (story 1026), and a report the
ten-minute window held back counts as filed: the 10:06 rerun "passed" only because the window skipped its report.
`scripts/native/test-smoke-lock.sh` checks the skip with the lid and input probes faked (`SMOKE_LID_PROBE`,
`SMOKE_MIC_PROBE`).

A locked Mac can crash the app, too (bead `context-grabber-2v63`). Opening the mic asks the simulator's audio server
for the input, and on a locked Mac that call can go unanswered: after about ten seconds Apple's audio toolbox aborts
the app (the crash report's top frames are `_ReportRPCTimeout` under `AVAudioEngine.inputNode`). That is how
`ChatNewThreadUITests.testTheVoiceButtonOpensANewChatWithItsMicTapped` failed on two runs of 2026-11-21, its retry
crashing too, each while the screen was locked, and how it failed again when rerun on purpose locked; that morning,
unlocked, it passed twice. So **a test that fails after the screen has locked is not read as broken** (story 1018): the
wrapper every test run goes through looks at the lock every two seconds, and when every case that failed (or passed
only on its retry) failed after the screen was first seen locked, the run stops with exit 75, saying when it was first
seen locked and to unlock and rerun. A case that failed before the lock, or a failure that wasn't a test's (a build),
fails the run as before, naming the lock; a pass stands, with a line that the screen locked. If a try failed and the
flake check couldn't complete, the run exits 65 with the unchecked-flakes message.
`scripts/native/test-xcodebuild-log.sh` checks it with the lock probe faked. Since BugKit 0.3.16 (bug-kit #131, story
144) a simulator crash ends at BugKit's own file in the app's container,
`$(xcrun simctl get_app_container <udid> com.idvorkin.grabbernative data)/Documents/crashes/signal-<epoch>.txt`
(renamed `.reported.txt` once the next launch has announced it as `crash_report`; `exception-<epoch>.txt` for an
Objective-C exception); the Mac's ReportCrash no longer writes a `GrabberNative-*.ips` for it, so the older crashes
are the only ones under `~/Library/Logs/DiagnosticReports/`. The screen's lock and unlock times are in the system
log (`/usr/bin/log show --predicate 'process == "loginwindow" AND eventMessage CONTAINS "setScreenIsLocked"'`).

Each of those crashes also put a *GrabberNative quit unexpectedly* dialog on the Mac's screen until BugKit 0.3.16 (seven
on the evening of 2026-11-21, bead `context-grabber-208e`; since then a simulator crash ends quietly at its file), and the
run is lost either way, so **no test that opens the mic runs on a locked Mac, and a run is stopped when the
screen locks under it with one still to run** (stories 1022, 1023). The wrapper every test run goes through looks at the
lock the way BugKit's signing guard does (`ioreg`'s `CGSSessionScreenIsLocked`) before it starts: locked, it skips the
tests that open the mic, as above. During a simulator test run whose tests that open the mic haven't all passed,
skipped or failed, the wrapper's two-second look at the lock stops the run the moment it sees the screen locked: it ends xcodebuild and
the app and its test runner on that simulator (`simctl terminate`), and exits 75 saying when, or 65 if a case had
already failed before the lock or a failed try went unchecked. A run of several test targets (`just native-test-contracts`
is two) closes a suite after each, so the stop stays on to the last. A lock seen between two targets stops the run once the next one starts, if the
screen is still locked then. Once the last target's suite has closed, a lock no longer stops it. Builds, the Mac build
and test runs that aren't on a simulator are not held. An unreadable lock state counts as unlocked (Linux has no
`ioreg`). So never run `xcodebuild test` on a simulator by hand: every `xcodebuild … test` in this file means through
`scripts/native/xcodebuild-log.sh <name> "TEST SUCCEEDED" xcodebuild …`. `scripts/native/test-xcodebuild-log.sh`
and `scripts/native/test-build-lane.sh` check it with the lock probe faked.

**Only what the branch touched, and quietly** (Igor, 2026-11-01). The smoke runs only the sections for the features
this branch changed since `origin/main`: cockpit, whiteboard, timer, breathe, places, call, mirror, drill or
chat. [`smoke-features.sh`](../scripts/native/smoke-features.sh) maps the changed paths to sections. A change to shared
code, the project or the smoke itself runs everything, and docs, host tests or UI test files alone run none (the ladder runs a UI test file as its own class). The launch and report
checks always run. To run every section, set `SMOKE_ONLY=all just test-sim`; to pick sections, set
`SMOKE_ONLY=timer,breathe`. The app under test plays silently, while the Mac's own sound is left alone. The simulator would otherwise play the
timer's counts, the breathing voice and the call through the Mac's speakers. `GRABBER_SILENT=1` goes to every launch,
and it sets the app's players to zero volume, so every cue still plays and still shows in the log. The host rung
(`just test`) plays nothing and stays whole (its time is in the rung table above).

| Hook | Effect |
|---|---|
| `GRABBER_CHAT_COPIES=off` | the chat keeps no device copy of a thread and reads none, so an opened thread's first read is what shows (the slow-first-read UI test) |
| `GRABBER_BUG=text` | two seconds after launch, file a problem report with that note, as a shake and *Log it* would |
| `GRABBER_TIMER=<chip>` | open the Gym Timer on that chip (`30sec`, `1min`, `2min`, `5-1`, `custom`) and start it, as a widget tile would. `GRABBER_TIMER=work,rest,rounds` (seconds, seconds, count) runs that shape as Custom without remembering it: `10,10,2` is a whole workout in 35 s; `just test-sim` runs `10,0,1` (15 s) and reads `timer_cue` and `live_activity` from |
| `GRABBER_BREATHE=breath,cycles[,cue[,pause_at_seconds]]` | open Box breathing and begin exactly that session (seconds a side, whole cycles, `voice` / `tone` / `off`; the cue is used but not remembered): `2,1,voice` is a whole session in 10 s, which `just test-sim` runs and reads `breath_cue` and `live_activity` from. A fourth field pauses the session by itself that many seconds into the breathing, as a tap on the circle would (`breath_pause` with reason `hook`): `6,1,off,3` shows the paused circle mid-inhale, for a screenshot. Any other value (`open`) just opens the sliders, for a screenshot |
| `GRABBER_BREATHE_STYLE=line\|glow\|beads\|tide` | with `GRABBER_BREATHE`, draw that session's breath in that ring style (story 240); used but not remembered |
| `GRABBER_IMPORT_DB=<file>[,recent]` | import that database as *Import from Context Grabber* would (a path, absolute or under the app's Documents). `recent` shifts its timestamps by whole days so the newest point falls in the last 24 hours, at its own time of day, and the fixture's last week fills the last seven days (#217; whole weeks left it up to six days back): `just test-sim` copies the real fixture `__tests__/fixtures/context-grabber.db` to `Documents/import-fixture.db` and imports it this way, twice, reading `import` and `places_open` |
| `GRABBER_PLACES=open\|map[,unnamed[,name]][,edit:<name>]` | open Places (`map`: with the map full screen), for a screenshot and the `places_open` event; `map,unnamed` then opens the card of the longest unnamed place once the trail is read (`ui` unnamed_place, from: hook), and `map,unnamed,name` its naming card (story 056); `open,edit:Home` opens that known place's screen with its icon picker (story 057) |
| `GRABBER_TRACKING=on\|off` | flip the Background Tracking switch as a tap would; with `xcrun simctl privacy <udid> grant location-always com.idvorkin.grabbernative` first, `on` starts recording, and `xcrun simctl location <udid> start …` moves the simulator so points arrive (`location_point`) |
| `GRABBER_RETENTION=<days>` | set retention as the stepper would; lowering it prunes at once (`prune` with reason `lowered`) |
| `GRABBER_EXPORT=1` | make the export file as *Export database* does, without the share sheet; `export` names its path, which the smoke opens with `sqlite3` |
| `GRABBER_CALL=<ws url>` | open the call screen and, a second later, call that bridge as a tap on *Call Larry* would; hang up after `GRABBER_CALL_SECONDS` (default 8). `just test-sim` points it at `scripts/native/fake-bridge.py` on `ws://localhost:8799` and reads the `call_*` events and the bridge's own report |
| `GRABBER_CALL_BRIDGE=<ws url>` | the bridge a call dials, placing none (`GRABBER_CALL` wins over it). Every UI test sets it through `XCUIApplication.forTests()` to `ws://192.0.2.1:8780`, an address routed nowhere, so a test that taps *Call* never reaches Igor's bridge (context-grabber-0mn: the Cockpit's ☎ check, now in `CockpitBackUITests`, placed a real drill call on every run) |
| `GRABBER_CALL_AUDIO=synthetic` | with `GRABBER_CALL`: a 220 Hz tone for the mic and counted, unplayed playback instead of the audio engine, so the protocol path is checked whatever the simulator's audio does; the smoke run makes the call once this way and once on the real engine |
| `GRABBER_LIVE_HR_CALLS=1` / `0` | Stories 1088–1089, 1800. Sets the saved *Live heart rate on calls* switch on or off at launch. `XCUIApplication.forTests()` defaults to `0` so a setting saved by an earlier test cannot bring Exercise Analyzer to the foreground during an unrelated call test. `ChatCallLiveHeartRateUITests` sets the value explicitly for each scenario. |
| `GRABBER_LIVE_HR_EA=absent` | with the switch on: acts as if Exercise Analyzer weren't installed, whatever the simulator has, so the call shows *Live heart rate couldn't start: Exercise Analyzer isn't installed.* |
| `GRABBER_CALL_THREAD=open` | with `GRABBER_CALL`: tap the call screen's *This call's chat →* link as soon as the bridge names the call's thread (story 1078; `ui` `open_call_thread`, then `open_chat_thread` when Chat shows it). The smoke run checks the call screen went down, Chat opened on the fake bridge's thread and the call went on until its hang-up |
| `GRABBER_MIRROR=fixture\|healthkit` | open Today and grab the mirror's fixture week (`mirror-fixture.json`, moved to this week): `fixture` answers from the file, `healthkit` first saves it into the simulator's Health store (never on the phone) and grabs from HealthKit. Either writes `Documents/exports/{fixture,summary,raw}.json` and logs `mirror_fixture_done`; `sim-smoke.sh` checks each run's summary and raw are byte-identical to the fixture code path over that run's own `fixture.json` (a host test, `MirrorFixtureTests` with `MIRROR_COMPARE_DIR` naming the run's copy), and that the ten series came back with nothing failed. See [Health access for the simulator smoke](#climbing-just-test-ladder). |
| `GRABBER_HEALTH=off` | the Today refresh at launch and on coming to the front asks HealthKit nothing (`mirror_refresh_skipped` with `health_request_status` `health_off`). Every UI test sets it through `XCUIApplication.forTests()`, so a crash inside HealthKit's own logging on the simulator (beads context-grabber-2xyj, context-grabber-8dnk: SIGSEGV in `dtoa` under `HKQuery`'s os_log, 1.6 s after launch) fails only the tests about Health; `GRABBER_MIRROR` still grabs its fixture week, and the launch smoke, which doesn't go through `forTests`, keeps the real refresh (story 1630) |
| `GRABBER_METRIC=<key>` | with `GRABBER_MIRROR`: open that metric's detail after the grab (`sleep`, `movement`, `heartRate`, …), for a screenshot |
| `GRABBER_TURN=left\|right` | with `GRABBER_TIMER`: draw the timer as if the phone were on that side (the simulator has no accelerometer), for a screenshot of the turned face |
| `GRABBER_COUNT_VOICE=adam\|igor\|aussie` | with `GRABBER_TIMER` or `GRABBER_TIMER_SETTINGS`: count in that voice for this launch, not remembered and with no sample (story 187); `just test-sim` runs `aussie` and reads the first `timer_cue`'s `voice` |
| `GRABBER_SILENT=1` | the app's own sound at zero volume: the timer's and breathing's players, the breathing voice, the song and the call's speaker side. Nothing else changes: every cue still plays and logs as played, and the call's silent-mixer check still hears the call. `sim-smoke.sh` sets it on every launch, so a smoke run is quiet without muting the Mac |
| `GRABBER_NO_ANIMATIONS=1` | UIKit's animations off: a pushed screen, a sheet or a menu is there at once (story 754). Every UI test sets it through `XCUIApplication.forTests()`, apart from the whiteboard's classes (`forTests(animated: true)`: without the Board menu's closing animation its closing tap reached the canvas); the smoke and the phone keep their animations. Those same launches also skip XCTest's wait for Grabber's own animations to finish after each step. [Story 1924](stories/11-building-and-testing.md#user-story-1924) lists the SpringBoard exceptions. Liquid Glass runs layer animations that never end, and on a busy Mac XCTest's "animations idle" notice sometimes never came, so a step waited 60 s ("App animations complete notification not received"). XCTest still waits for the app's event loop; a test that checks where an animation ends waits for that element itself (`disappears(within:)`, `waitForNonExistence`). The skip is private XCTest API: the run's log names it (`story 1924: swizzled …`, then `XCTest asked …`), says `not found` if an Xcode update removed it, and `TEST_RUNNER_ANIMATION_IDLE_WAIT=keep` turns it off for a run |
| `GRABBER_TIMER_DIAL=drums\|knobs\|arc\|sliders` | which control sets Custom's Work, Rest and Rounds upright (story 184): the drums are what ships; the knobs, the arc and the old sliders are only for trying and screenshots. Alone it opens the timer on CUSTOM, not started (`ui` open_timer with dial); with `GRABBER_TIMER` it draws that control for the run. Not remembered |
| `GRABBER_TIMER_SETTINGS=1` | open the Gym Timer, not started, with *Timer settings* up (logs `ui` action: timer_settings), for a screenshot of the sheet |
| `GRABBER_WHATS_NEW=open` | open What's new (logs `ui` action: open_whats_new with from, days, changes), for a screenshot of the build's own history (story 148) |
| `GRABBER_WINDOW=<screen>[,again][,close]` | on an iPad simulator (a phone has one window): once the home window is up, opens that screen (`chat`, `today`, `cockpit`, `places`, `whiteboard`, `card`) in its own window as *New window* would, then three seconds apart asks again and closes it (story 460, 461). Read `window` from the log: `open`, `appear`, `bring_forward`, `close` and `gone`, with `scenes`, the windows connected; and `title`, what the app just named a window, read back from the scene, and what it was (#661). A hold on a tile, iPadOS's own New Window, what the windows look like beside each other and where iPadOS shows a window's name are checked on the iPad |
| `GRABBER_WINDOW_CHOOSE=<screen>` | on an iPad simulator: once the home window is up, opens a new window as the Mac's Option+Command+N or iPadOS's New Window would, which shows the chooser since home is taken, and the chooser picks that screen as a tap would (story 731, #782). Read `window` from the log: `extra_home` and `appear` for the chooser, then `choose` with screen and scenes, `open` (or `bring_forward`) with from: new_window, and the chooser's `gone`; `choose_close` with ok: false when iOS refused to close it. The chooser's rows and their order are checked on the iPad or the Mac |
| `GRABBER_PAPER_STAGE=<draw\|select>[,cancel]` | a bare PaperKit paper over the app, set up as the board sets it up (its feature set and inks, the tool picker shown, its touch watcher on the view around it) with none of the board's handling, and a state line above it (`paper-stage-state`: strokes, markup changes, whether PaperKit can undo, the watcher's ended and cancelled lifts and the last lift's touch phase, the undo's name) and an Undo for PaperKit's stack. `select` sets a finger to select, as the board does while marks show; `cancel` calls off any touch still down 0.3 s after it began. `PaperKitTouchContractUITests` uses it (story 1020) |
| `GRABBER_WHITEBOARD=open` | open the boards, as the Whiteboard tile on the home screen would (`ui` open_whiteboard, from: hook, then `whiteboard` list with the count, and `whiteboard_sync`: on a simulator with no iCloud account, ok: false with skipped: account_…, never an error). `just test-sim` runs it and reads those three. Drawing, the tool picker and a board from another device need a real iPad and iPhone signed into iCloud |
| `GRABBER_HOME=settings` | open the home screen's Settings sheet (logs `ui` action: home_settings), for a screenshot of the launchers and the diagnostics (story 147) |
| `GRABBER_HOME=ink-side-by-side` | open Settings with Ink side by side pushed on it, on the iPad or the Mac only (logs `ink_side_by_side` action: open; story 1209) |
| `GRABBER_SUPERMIX=workout\|liked\|feel_good` | open that mix as a choice from the music tile's press-and-hold popover would (story 221; the simulator has no YouTube Music, so it opens in Safari); the log's `ui` open_workout_supermix carries the mix, from: hook and how |
| `GRABBER_INBOX_FIXTURE=1` / `GRABBER_INBOX=open` | write three Inbox items as the share extension would (a link with a note and two texts; their ids start `fixture-`, so they are never sent to Larry, since the simulator reaches the tailnet too), and open Chat (#305; `ui` open_chat, from: hook). The chat suite (`test-chat-ui.sh`) and the ladder's chat step first remove the fixture items an earlier launch left (`scripts/native/forget-inbox-fixtures.sh`, story 1992): never sent, they would stay and start the chat list with a *Not sent yet* section that pushes rows under the floating buttons. simctl cannot drive the share sheet itself: `ShareCardUITests` shares a Safari link on the simulator, and the other kinds are a phone check |
| `GRABBER_CHAT_NEW=open\|voice` | open Chat with its + tapped: a new, empty thread with the ordinary bar on screen (`ui` open_new_chat, from: hook; #536). `voice` taps the voice button beside the + instead, so the thread opens recording (`voice`: true, then `chat_voice`; #637). Typing, speaking and *Paste image* are phone checks |
| `GRABBER_CHAT_THREAD_LINK=open\|copy` | With `GRABBER_INBOX=open` and `GRABBER_CHAT_URL` pointing to a stand-in that returns a thread with a link, run the chosen hold-menu action on the first linked thread after the list refreshes (`chat` action `thread_link_open` or `thread_link_copy`, with `thread` and `from: hook`; story 1706). |
| `GRABBER_CHAT_SELECT=archive` | with `GRABBER_INBOX=open` and `GRABBER_CHAT_URL`: once the list is read, *Review* and *Archive (N)* tap themselves (`chat` select, from: hook, with count; archive, from: select; stories 312, 314). `sim-smoke.sh`'s chat section checks it against the fake Cockpit |
| `GRABBER_CHAT_DECISION_FOLD=<ask>` | on the simulator, folds and reopens the named card once it appears in Chat (story 1131). Smoke opens its thread against the fake Cockpit and checks the `decision_fold` and `decision_unfold` events. `GRABBER_DECISION_FOLDS=reset` starts with empty simulator fixture prefs, and `keep` reads those same prefs on a test relaunch |
| `GRABBER_CHAT_DECISION_DISMISS=<ask>` | on the simulator, focuses the thread’s message field when the named ask appears, then runs the compact heading’s dismissal action. The chat smoke checks the `decision_composer_layout` transitions from compact to restored (story 1716). |
| `GRABBER_WATCH_REQUEST=threads` | on the simulator, 3 s after launch: the watch's request for its chats, through the handler a paired watch's message reaches, so the list read lands while the widget and the watch's counts listen (bead `context-grabber-zzri`: that once tripped Swift's exclusivity check). Logs `watch` hook_reply with the number of chats, or -1 for none. `habits` and `habit:<item>` (stories 1799, 2039) send the habit line's read or tap through the phone's real strip and log the reply's kind and each habit's value (or the reason it failed). The chat smoke runs it against the fake Cockpit and fails without a reply carrying chats |
| `GRABBER_WHITEBOARD_QUESTION_FOLD=<ask>` | on the simulator, opens the named question on the fixture board and taps its fold control (story 1119). Smoke asks the fake Cockpit to name the fixture board in its ask and checks the board's `open` and `collapse` events with `answered: false` |
| `scripts/native/test-chat-ui.sh <name or udid>` | the chat UI tests against the fake Cockpit (its POST /chat held 3 s, `FAKE_COCKPIT_NEW_DELAY`), one class a line in [The chat suite's classes](#the-chat-suites-classes). See the [build-lane example](#climbing-just-test-ladder) for running it under a time limit (#536). |
| `scripts/native/test-whiteboard-ui.sh <name or udid>` | the whiteboard UI tests on an iPad simulator against the fake Cockpit, one class a line in [The whiteboard suite's classes](#the-whiteboard-suites-classes). See [simulator lane selection](#climbing-just-test-ladder). |
| `GRABBER_WHITEBOARD_AFTER_KEEP=<seconds>,undo,redo,...` | on a board on paper, those presses of undo and redo that long after a kept ghost, 3 s apart (`whiteboard` action: paper_press_hook): a phone's tool picker has no Undo, and keys reach only a run's first test. `WhiteboardPaperGhostsUITests`, run by `test-whiteboard-ui.sh`, uses it, and reads where ghosts and ink sit off the screen's pixels: a ghost that can be seen, kept where it was in its colour, a tap off it that leaves no dot, a pinch that takes the ghost with the ink (skipped on an iPad simulator, where XCUITest's pinch barely moves; an iPhone draws nothing since story 746, so the ladder never runs it), one undo for a kept mark (the pages a far mark brings are `BoardPagesTests`, on the host), keeping one of Larry's marks leaving the pen as it was (the next stroke black, at the same width, none of his purple; stories 774, 778), a ghost not saved, and the same stroke ids from the fake's `GET /fake/strokes` before and after a reopen. The bar, the note and the turns are `WhiteboardTurnUITests`'. The Pencil holding a pause, a finger drag with ghosts showing, a real mic, and how a ghost looks under ink are the iPad's |
| `GRABBER_WHITEBOARD_AFTER_OPS=<seconds>,undo,redo,...` | on a board on paper, those presses of undo and redo that long after a batch of Larry's changes moved the board, 3 s apart (`whiteboard` action: paper_press_hook; the batch's own lines are `board_ops` and `paper_ops`). `WhiteboardPaperGhostsUITests` uses it with the fake Cockpit's `POST /fake/larry-ops`, which makes Larry's next board answer a batch (room below the middle of the picture he got, plain text in the gap, on the message's rev, one behind it with `behind`, which still applies, or before anything the board remembers with `stale`), and `GET /fake/ops`, which says the rev and op_result each board message carried: the ink below moves and the ink above stays, by the screen's pixels, one undo puts it back and redo pushes it again, his text shows as a ghost in his purple and keeps where it showed, goes back to him as one text under its id, a push from an older look still applies (story 961), a stale push moves nothing and his next turn says `stale` (stories 814, 816–818), and a refused push shows *Larry's edit blocked · Retry*, × puts it away asking nothing and Retry is his turn (stories 970–972; the chip's rules are `BoardBlockedEditTests`, on the host). With `"kind": "ink_and_button"` the batch is his purple line and a green button instead: the line lands as ink and goes back under his name, the button is no stroke, and a tap on it reaches the fake's `POST /whiteboard/events` at once (`GET /fake/ops`' `event_posts`; stories 840, 845, 846). `scripts/native/test-fake-cockpit-ops.py`, in `just test`, holds the fake's half. Which strokes move, the page growth and the rules are `BoardOpsTests`, on the host; a push under a live Pencil and how the text reads are the iPad's |
| `GRABBER_WHITEBOARD_BAR_UNDO=<seconds>,undo,redo,...` | on a board drawn on here, those presses of the bar's own Undo and Redo that long after it opens, 3 s apart, through the buttons' own press (`whiteboard` action: paper_undo_button; #965, stories 1008, 1009). The smoke opens a fixture board on an iPad with `GRABBER_WHITEBOARD_PASTE` and this, and reads that Undo took the *Paste* step and Redo brought it back; the buttons themselves, dimmed and named for VoiceOver, are `WhiteboardPaperGhostsUITests`' |
| `GRABBER_WHITEBOARD_AFTER_INK=copy,paste` | on a board on paper, a second after the first ink: *copy* selects all the ink and puts it on the clipboard in PaperKit's own format, since nothing takes the system's Copy with a selection set on the simulator; *paste* presses Paste as ⌘V would, since keys reach the app for one test per boot (`whiteboard` actions paper_copy_hook, paper_paste), and that boot's keys are `WhiteboardPasteUITests`' one test of ⌘V and ⌘Z. `WhiteboardPaperPasteUITests`, run by `test-whiteboard-ui.sh`, uses it, and checks a paste in the middle of the paper from the screen's pixels, a tall paste's pages and its one undo, the same stroke ids at the fake Cockpit after a relaunch, and that a picture stays off the board. The text's layout, its caps and the bar's note are `WhiteboardPasteTests`, on the host. The bar's paste button, a real lasso Copy followed by ⌘V, whether ⌘V of something copied in another app shows *Allow Paste?*, whether ink ever goes missing there (`paper_ink_look`), and whether the small redraw of story 650 can be felt are the iPad's |
| `GRABBER_WHITEBOARD_SELECT_NEWEST=<n>` | on a board on paper, once it holds `n` strokes, the newest is selected as the lasso would leave it, since a UI test can't draw a lasso (`board_connectors` action: select_newest_hook). `WhiteboardConnectUITests` uses it: a drawn arrow between two words, selected, brings Connect, and a tap on it puts a connector in its place (story 910). Routing, following and Larry's connector op are `BoardConnectorsTests`, on the host; a real lasso and the Pencil are the iPad's |
| `GRABBER_WHITEBOARD_ZIGZAG=<n>` | on a board on paper, the stroke that brings it to `n` strokes is read as a fast zigzag across its own frame, since a UI test can only drag straight. `WhiteboardScratchOutUITests` uses it: a word scratched out stays gone, on the sheet and in the strokes Larry gets, when the next stroke is drawn (story 890, #999), and so does a folded section scratched out by its header line (story 905, #1015). What counts as a zigzag is `WhiteboardScratchOutTests`, on the host; the Pencil's own zigzag is the iPad's |
| `GRABBER_WHITEBOARD_PENCIL=seen` | a board acts as if the Pencil had touched a board this launch, so a finger never draws (story 1153, context-grabber-2eml). `WhiteboardPaperGhostsUITests.testOnceThePencilHasTouchedAFingerNeverDraws` uses it; the rule itself is `WhiteboardFingerTests` on the host, and the real Pencil is the iPad's |
| `GRABBER_WHITEBOARD_FINGER_LABEL=1` | on a board on paper, whether a finger draws as an element, `whiteboard-finger`: *draws* or *taps*, with the rule that decided as its value (`marks`, `tap_off`, `no_marks`, `pencil`; stories 1152, 1153). XCUITest's finger drag draws on the simulator whatever PaperKit's touch is set to (the iPad's finger pans), so `WhiteboardPaperGhostsUITests` reads the verdict here and the ink only where a finger draws |
| `GRABBER_WHITEBOARD_CHOOSE_MARK=1` | selects the first visible Larry mark once per board through the mark tap handler. Read `whiteboard` action `mark_chosen` for the chooser's ordered `actions` and `whiteboard_marks` action `mark_actions_unknown` for unsupported IDs. `WhiteboardPaperGhostsUITests` uses it with a text mark from `POST /fake/larry-ops` (stories 1352–1353) |
| `GRABBER_WHITEBOARD_KEPT_INK_LABEL=1` | on a board on paper, every look at kept ink this launch as an element, `whiteboard-kept-ink`: its label each look's verdict in turn (`whole`, `cut`, `dark`, `none`, `out` of view), its value how many redraws they asked for (story 650, context-grabber-qko5). A redraw is a blink or a jump too quick for a UI test to catch, so `WhiteboardPaperGhostsUITests` reads it here |
| `GRABBER_WHITEBOARD_KEEP_LOOP=<count>[,each\|batch]`, `GRABBER_WHITEBOARD_KEEP_WAY=each\|batch` | on a board on paper, a second after it opens, that many keeps of three of Larry's circles, each looked at (`paper_kept_ink`) and taken out again, to count how often a kept mark draws in part black or not at all (story 650, bead context-grabber-pbvt); `each` puts a keep's strokes into the markup one at a time, the board's own way, `batch` all at once. `KEEP_WAY` alone makes every keep this launch go that way; `WhiteboardGroupTapUITests` passes it on from the runner's environment (`TEST_RUNNER_GRABBER_WHITEBOARD_KEEP_WAY`) |
| `GRABBER_WHITEBOARD_UNDO_LOOK=label` or `=miss` | on a board on paper, every look after an Undo or Redo this launch as an element, `whiteboard-undo-look`: its label each look's verdict in turn (`whole`, `missing`), its value how many heals they asked for (story 1203, bead context-grabber-9bll). With `miss` the first look after each step takes every piece it checks as missing, so the heal runs on the simulator, which misses only now and then; `WhiteboardUndoRedrawUITests` uses it |
| `GRABBER_WHITEBOARD_FEEDBACK_SECONDS=<seconds>` | how long a pen gesture's feedback stays after the finger or the Pencil lifts (#1000), so a UI test can see and photograph it: the room handle's band, which otherwise goes on the lift, stays that long (`board_room` band_hidden, then the band); a scratch-out's flash stays bright that long before it fades; and *Nothing under the scribble to erase* shows that long, or its usual 3 s if longer. `WhiteboardOutlineUITests.testTheRoomHandleShowsABandWhileHeld` (stories 1044, 1038) and `WhiteboardScratchOutUITests.testWordScratchOutAndEraserSweep` and `testAZigzagOverNothingSaysSoAndGoes` (stories 1050, 1108, 1051) use it; the easing under Reduce Motion and the Pencil's hold are the iPad's |
| `GRABBER_WHITEBOARD_REVIEW_IDLE=<seconds>`, `GRABBER_WHITEBOARD_REVIEW_FINDING=1` | the wait before a session's review, in place of five minutes, and a stand-in Keep that changed the pen after the first stroke, so the review has a finding the simulator can show (stories 1237, 1243–1245). `WhiteboardReviewUITests` |
| `GRABBER_WHITEBOARD_AFTER_INK=select` | on a board on paper, a second after the first ink, all the ink selected as the lasso would leave it (`whiteboard` action paper_select_hook), since the simulator can't work the lasso: its label reads *Ink · hold for To text*. `WhiteboardToTextUITests`, run by `test-whiteboard-ui.sh`, holds a finger on it and chooses the hold menu's *To text* (stories 1309, 1310) against the fake Cockpit's `POST /ink/to-text` (which reads every picture as *hello*, or as `POST /fake/to-text` says) and checks the ink becomes the text (story 920); that one undo brings the ink back is the iPad's to show. The request, the answer and where the words go are `BoardToTextTests`, on the host; the real Cockpit's reading of real handwriting, and a real lasso, are the iPad's. `WhiteboardRewordUITests`, by the same script, taps that text with a finger, types into the field that opens and checks Return draws the new words from the same left, or deletes the text when emptied (stories 940, 941) |
| `GRABBER_WHITEBOARD_PAGE_AFTER_INK=<page>` | on a board on paper, a second after the first ink, the view goes to that page's top, as far as the column lets it (`whiteboard` action: paper_page_hook, with visible): a finger draws on the simulator and XCUITest has no two-finger drag. `WhiteboardPaperGhostsUITests.testThePictureIsThePageOnScreen` uses it: page 1's ink off screen leaves Send disabled, and ink on page 2 goes as a picture whose frame, read back from the fake's `GET /chat/<key>`, is page 2's alone (stories 433, 522). Which pages are on screen, which are empty and the frame that covers them are `BoardPicturePagesTests`, on the host; whether the picture reads well to Larry is the iPad's |
| `GRABBER_WHITEBOARD_SAVE_FAILS=1` | every board's save fails as a full disk's would (stories 599, 612): the problem on the board, and on the list after leaving it (`WhiteboardOnPaperUITests`). The save's rules, through a disk that fills (`FullDisk`, what this hook installs), are `BoardKeepingTests`, on the host: the last good drawing kept, the list's problem staying until that board saves, a new board closed without a stroke dropped |
| `GRABBER_WHITEBOARD_UNREADABLE=stuck` | a reopened board's drawing reads as nonsense and can't be moved aside (story 1060, #1042): the board opens look only, *Couldn't be read: look only*, with a copyable problem (`WhiteboardOnPaperUITests`). That the original and any older set-aside copy are kept byte for byte, through an edit's save, a relaunch and a reopen (`StuckUnreadableDisk`, what this hook installs), is `BoardKeepingTests`, on the host |
| `GRABBER_WHITEBOARD_GRID=on` | a board turns its grid on as it opens (`whiteboard` action: grid_on with board). The smoke opens a fixture board with it, and on the same launch reads the list's `new_board` and the board's `editable` and `look_only` (story 746 on an iPhone: no New board, *Look only on iPhone: draw on the iPad*; `new_board` is the rule the list's button reads, and `editable` is what shows the Board menu, *Ask at my pauses*, story 758); whether the lines show is `WhiteboardPaperLinesUITests`, from the screenshot's pixels |
| `GRABBER_WHITEBOARD_GRID=off` | a new board starts without the grid it opens with since #915 (story 410). Every UI test launches with it (`XCUIApplication.forTests`), so a board's pixels are read against plain paper; `WhiteboardPaperLinesUITests.testANewBoardOpensWithTheGrid` drops it to see the real default |
| `GRABBER_WHITEBOARD_PANEL=fresh` | the board conversation's kept height, float and card are forgotten as the first board opens, once per launch, so `WhiteboardConversationPlaceUITests` starts from the panel's own place after an earlier run left the card moved (story 1313, #1416) |
| `GRABBER_WHITEBOARD_LARRY_TIMEOUT=<seconds>[,dismiss]` | a turn of Larry's is out that many seconds, not 3 minutes, before the board stops waiting and shows *Larry didn't answer* (`whiteboard` action: larry_turn_over, why: timeout, with what the problem says; story 669). With `dismiss` the problem goes 3 s after it shows, as a tap on *Dismiss* would take it (`whiteboard` action: problem_dismissed; story 761). It needs a turn out, which takes a tap on *Send to Larry* against a Cockpit (its three minutes count from when the outbox sent it, story 1176); no UI test or smoke step uses it yet (Igor wants fewer simulator tests), so it is for a run by hand |
| `GRABBER_WHITEBOARD_LARRY_WAIT=retry` / `dismiss` / `interrupt` | that control taps itself, once, 3 s after the board first offers it twenty seconds into a turn of Larry's (`whiteboard` action: larry_wait with wait: stuck or working, then larry_retry, larry_dismiss or larry_interrupt; stories 775–777). The twenty seconds are the real ones. Against the fake Cockpit, *Interrupt* needs a slow Larry (`FAKE_COCKPIT_LARRY_DELAY=30`: the first picture's turn is out past 20 s; `FAKE_COCKPIT_NEW_DELAY=25` instead holds the first picture's sending, so Interrupt lets go of a picture still going up, sending: true, and the next tap sends), and *Retry* and *Dismiss* need a Cockpit that marks and holds a picture (`FAKE_COCKPIT_BOARD_HOLD=25`: the board's second picture is held once and is stuck at 20 s; Retry's resend lands at once and Larry answers). *Interrupt* needs a tap on *Send to Larry*; *Retry* and *Dismiss* need a picture a pause hands him on a Larry board, since a Send waits in the outbox and is never stuck (story 1176); no UI test or smoke step uses this hook (`WhiteboardLarryWaitUITests` taps the controls itself, against the fake's one-shot knobs; see `scripts/native/test-whiteboard-ui.sh` above), so it is for a run by hand. Which state offers which control is `WhiteboardLarryWaitTests`', on the host |
| `GRABBER_WHITEBOARD_LIST_CHAT=<board>` | on an iPhone, once the boards list is up, that board's chat bubble taps itself (`whiteboard` action: chat_lookup, from: list; #1163, story 1097). The smoke opens the list on a fixture board with it and reads that the lookup ran and how it ended (on a simulator, usually without a thread: no Cockpit, or none found). A thread found among Larry's chats and Chat opening on it are the phone's; the rules are `BoardThreadFindTests`, on the host |
| `GRABBER_WHITEBOARD_SAY=<words>` | a tap on the board's mic hears these words instead of the microphone, so `WhiteboardTurnUITests` can test a spoken turn on the simulator |
| `GRABBER_WHITEBOARD_GHOST_SECONDS=<n>` | Claude's ghosts fade after n seconds instead of 30: `WhiteboardPaperGhostsUITests` holds them for 600 while it looks, and a short value shows them go and Larry's stay by hand; the rule itself is `WhiteboardGhostTurnsTests`, on the host |
| `GRABBER_WHITEBOARD_TAP_OUTLINE_LINGER=1` | the outline stays for three seconds after a completed finger tap (story 1370), so `WhiteboardGroupTapUITests` can check it in a screenshot |
| `GRABBER_WHITEBOARD_PASTE=<text>` | a second after a board opens, that text lands as a paste would (`whiteboard` action: paste). XCUITest's taps never reach the system's Paste button (it never fires under them), so `WhiteboardPasteUITests` uses this and ⌘V; the button itself, whether it dims and that no prompt shows are checked on the iPad |
| `GRABBER_CHAT_HOLD=yes` / `no` / `quote` / `copy` / `new-chat` | once the open thread is read, that choice of the press-and-hold menu taps itself on Larry's newest message (`chat` reaction, quote or copy; #629, stories 518–519, 540–541); use it with `GRABBER_CHAT_URL` and `GRABBER_LINK=grabbernative://chat?thread=igor2-88g.629` (`new-chat` with thread=igor2-88g.900, which holds a message of Igor's). `ChatReactionUITests` holds the message for real against the fake Cockpit (the smoke no longer launches it: the choices and the bare Yes are `ChatReactionTests`' on the host). Before it, the chat suite (`test-chat-ui.sh`) and the ladder's chat step (#812) run `scripts/native/forget-chat-thread.sh`, which removes the simulator outbox's earlier answers in that thread: the outbox keeps what it sent, a fresh fake Cockpit never heard it, and the thread would show it as newer than Larry's question (#801). `new-chat` taps *Send to new chat* on Igor's newest message instead, the only ones that offer it (`chat` moved_to_new_chat with ok and to, or ok: false with reason; story 820): the fake Cockpit moves it (`POST /chat/move`) and the new chat opens over the old one, which keeps *Moved to a new chat*. `ChatMoveUITests` holds the message for real (on igor2-88g.820, in the chat suite); the request, the answers and the moved line are `ChatMoveTests`' on the host |
| `GRABBER_CHAT_LINKS=fold` / `all` | once an open thread's strip of links shows, *Links* folds it (`chat` links_folded with thread and folded; a second launch with it opens it again, since the fold is remembered) or *All links* opens its list (#736, stories 549–552); use it with `GRABBER_CHAT_URL` and a `GRABBER_LINK` to a thread that holds a link. A chip's tap leaves the app, so the phone checks that |
| `GRABBER_CHAT_REVIEW=open` | once a blog-review card shows in the open thread, its first note opens by itself (`chat` review_note with thread, note 0, open true, from: hook; story 748); use it with `GRABBER_CHAT_URL` and a `GRABBER_LINK` to a thread holding a message that is exactly a batch. The fake Cockpit has no such thread yet, so the smoke does not run it; what is a batch and what each chip reads are host tests (`ChatReviewBatchTests`) |
| `GRABBER_CHAT_DRAFTS=off` | no chat's unsent words are read or kept (every UI test but `ChatDraftUITests` and `LarryWidgetUITests`' report tests); `fresh` drops them at launch. Simulator only |
| `GRABBER_CHAT_ENTER=<words>` | once a chat bar shows, those words and a new line land in it in one change, as a dictation tool writes them, and the bar's own rule sends them (`chat` enter_sent with thread and how: with_words, then the send's own events; story 749); use it only with `GRABBER_CHAT_URL` and a `GRABBER_LINK` to a thread. What counts as a Return is `ChatEnterTests` on the host; `ChatEnterUITests` (in the chat suite) types a Return at the end against the fake Cockpit; a hardware keyboard's modified Returns (story 1704) are a device check (`chat` new_line_key, never enter_sent); the smoke does not run the hook |
| `GRABBER_CHAT_IMAGE=open` | a picture in the open thread opens full size by itself (`ui` open_chat_image); use it with `GRABBER_CHAT_URL` and `GRABBER_LINK=grabbernative://chat?thread=igor2-88g.592`, the fake Cockpit's thread holding a white picture (story 306). `ChatImageUITests`, run by `test-chat-ui.sh`, checks Done's badge shows over the white and that Done and a swipe down both close it |
| `GRABBER_BOARD_FIXTURE_FROM=<device name>` | makes `GRABBER_BOARD_FIXTURE`'s board another device's, drawn on that name, so `WhiteboardRowDeleteUITests` can delete one (story 396, #613). The delete crossing iCloud needs two real devices: the simulator has no account |
| `GRABBER_BOARD_FIXTURE_THREAD=<thread>` | gives `GRABBER_BOARD_FIXTURE`'s board that thread with Larry, as if it had sent him a picture, so *Open in Chat* has somewhere to go on the simulator (stories 1206, 1207, bead context-grabber-dbku); `ChatImageUITests` uses it with the fake Cockpit's thread igor2-88g.603 |
| `GRABBER_BOARD_FIXTURE=<id>` | an empty board on paper, of this device, with that id, so a chat picture's *Jump to board* has somewhere to go (story 317, #603); use it with the fake Cockpit's thread igor2-88g.603 (board-603). Its thread igor2-88g.604 names a board no device has. `ChatImageUITests` checks the jump, no button on a picture with no board, and the problem on a missing one. A board that comes down from iCloud on the jump needs a real device signed in |
| `GRABBER_CHAT_URL=http://localhost:<port>` | Chat (and the Inbox's sending) talks to that Cockpit instead of the tailnet's: `scripts/native/fake-cockpit.py <port> <report>` stands in for the chat routes, with one thread to talk in, one holding a white picture, one Larry marks as looking done, a pinned one with no messages that refuses an archive, and a Larry who answers each message a second later. It has no open asks until a test posts `/fake/asks` {"open": true} (#878), and the same with false takes them and their chats away. Its `GET /asks/search` searches those asks and one answered one as the Cockpit's does, with a 400 for no words and a 502 for the word *bdfail* (story 1132, `ChatAskSearchUITests`). Its `GET /chat?q=<words>` is the Cockpit's chat search (cockpit story 335): the list's rows whose title or any message says every word; `POST /fake/search-thread` {"on": true} adds thread igor2-88g.1443, whose word *passport* is only in its first message (false takes it away), and `POST /fake/search-down` {"status": 502} fails the search alone, the plain list staying up, until `{}` (stories 1616–1618, `ChatThreadSearchUITests`). `POST /fake/down` {"status": 502} makes its list and thread reads answer that status until `{}` brings them back (stories 1604–1606, `ChatCockpitDownUITests`). `POST /fake/slow` {"seconds": 6} makes each thread read wait that long before it answers, and {"list": 4} holds the plain chat list that long (story 1789); `{}` ends both (story 1608). It has no skill thread until a test asks with `POST /fake/skill-thread` (#632), because an extra row moves the list under the archive tests. The same holds for the delivered PDF's thread, `POST /fake/file-thread` (story 1125), and the picture, PDF and download thread, `POST /fake/mixed-file-thread` (story 1762). The fake's upload route accepts pictures, PDFs and plain text. For other uploads it returns HTTP 400. See the [chat spec](superpowers/specs/2026-10-25-native-chat-design.md#depends-on-the-cockpit) for live Cockpit support. Without it a simulator reaches no Cockpit for chat, the Inbox or a board's turn, as with the archive (#525): what waits stays waiting, and the log's `chat` no_address and `inbox` no_address say so. A Mac build named `https://no-address.invalid` behaves the same way. On a Mac build it also names a call's Cockpit. A phone, an iPad or a Mac build with no address uses the real Cockpit, so on a Mac a `GRABBER_CHAT_SEND` with no address reaches Larry. The share card gets no hooks: on a simulator it reads its chat list from the address the app last launched with, and from nowhere if that launch had none |
| `GRABBER_CHAT_SEND=<thread>\|<text>` | that text written in that thread as the compose bar would (`new\|<text>` starts a thread), then sent; use it only with `GRABBER_CHAT_URL`, or on a simulator to see the message held (#525). That it stays waiting with no address and that a later launch naming one delivers it once are host tests (`InboxOutboxTests`, `ChatCockpitTests`); `sim-smoke.sh`'s chat section checks only the launch's and the list's no-address lines. With `GRABBER_LINK=grabbernative://chat?thread=<key>` the thread is on screen |
| fake Cockpit `POST /fake/redirect {"status": 307}` | the fake Cockpit answers every `POST /chat` and `/chat/<key>` with that redirect to `/elsewhere` until set back to 0 (bead `context-grabber-6o0h`). The chat smoke sends a message through it and fails if anything reached `/elsewhere`, if no `cockpit_redirect` refusal was logged, or if the text reached the log |
| `GRABBER_TRACE_URL=http://127.0.0.1:<port>/v1/traces` | that launch's trace collector (stories 1920–1923). It is the only way a simulator or Mac build traces: both ignore the address saved in Settings ▸ Tracing and the Cockpit default, so a test never sends to a real collector. A local Jaeger's OTLP port takes the launch, list, thread, send and upload steps; the fake Cockpit records the `traceparent` it was sent |
| `GRABBER_CHAT_SEND_FILE=<thread>\|<path>` | that file attached and sent as the bar's paperclip would (`new\|<path>` starts a thread; stories 480, 487, the picker itself is a phone check); use it only with `GRABBER_CHAT_URL`. The upload follows the fake Cockpit's rules above. `InboxOutboxTests` and `ChatFileTests` cover refusal without a subsequent message on the host. The simulator smoke skips this check |
| `GRABBER_CHAT_SEND_AGAIN=1` | every refused file on the phone sent again, as a tap on its *Send again* would (story 489); use it only with `GRABBER_CHAT_URL`. That the kept file uploads a second time, is refused again and that still no message follows is a host test (`InboxOutboxTests`); the smoke no longer runs it |
| `GRABBER_ARCHIVE=run` / `GRABBER_ARCHIVE_URL=<url>` | run the stats archive now (story 270), as a background refresh would, sending to that URL. On a simulator or Mac build the URL is required and nothing is sent without it (both reach the tailnet, and a simulator's fixture week and imported trail must never land in the real archive); the run itself (an unreachable Cockpit failing the trail's first page and stopping the run, a locked run recording nothing, a cancel keeping cursors, when the next run is due) is `ArchiveTests` on the host, so `just test-sim` no longer runs it |
| `GRABBER_LINK=<url>` | route that link as if iOS had opened it (`simctl openurl` stops at an "Open in Grabber Native?" confirmation a script cannot tap): `grabbernative://timer?preset=10,10,2`, `grabbernative://breathe?breath=5&minutes=2`; the log's `open_url` says how it was read. `LinksUITests` opens real links through iOS instead, cold and warm |
| `GRABBER_DRILL=card_to_position\|position_to_card\|mixed` | open the card screen (`ui` open_card, from: hook) and the trainer's drill over it in that direction, as a tap on *Drill the stack* would (story 220); `just test-sim` runs `mixed` and reads the library's `drill` how: open |
| `GRABBER_COCKPIT=open` | open the Cockpit screen, as its row on the home screen would |
| `GRABBER_COCKPIT=browser` | open the Cockpit and, once its first page shows, press the footer's browser button (story 326): the log's `cockpit_open_in_browser` has the address, and an `error` with where: cockpit_open_in_browser follows if iOS would not open it |
| `GRABBER_COCKPIT_URL=<url or page>` | load the Cockpit from elsewhere: a URL (`https://127.0.0.1:65530/` shows the unreachable panel; the panel itself, and that it comes down when the next page loads, are `CockpitPageStateTests` on the host), or the name of a page in the app bundle — `cockpit-bridge-test` speaks the audio bridge the way the Cockpit does and reports the round trip as `getRoute("roundtrip:<microphones>:tagged")`. A Mac build without it loads the real Cockpit; named `https://no-address.invalid`, it loads nothing and shows the error panel, saying so |

What the native rungs can and cannot see of What's new (story 148, [spec](superpowers/specs/2026-10-06-native-whats-new-design.md)):

| Change | Where it must be verified | How |
|---|---|---|
| Which subjects count (Story NNN first, or stories in brackets), bookkeeping dropped, one line per story per local day, the story's summary and issue from the markdown, the home line, a missing or bad resource | BugKit's host tests | `WhatsNewTests` in idvorkin/bug-kit |
| What a build of this checkout would list | Host | BugKit's `scripts/whats-new.sh <out.json> --repo . --path native --fixed-reports` (from the SwiftPM checkout) prints the counts and writes the same JSON the build phase bundles (`--fixed-reports` reads the repo's issues with `gh`; without `gh`, auth or network the feed has no fixed reports) |
| The row and the screen, with the build's real days | Simulator screenshot | launch plain, and with `SIMCTL_CHILD_GRABBER_WHATS_NEW=open`, then `simctl io screenshot`; the log's `ui` open_whats_new names the days and changes |

What the native rungs can and cannot see of the home screen (story 147, [spec](superpowers/specs/2026-10-06-native-home-screen-design.md)):

| Change | Where it must be verified | How |
|---|---|---|
| The remembered order and hidden rows read against this build's rows: a new row at the end, a gone one dropped, moves, store and read back | Host | `HomeLayoutTests` |
| Hiding and moving a row on Settings → Launchers changes the home screen; Reset (what holds after a relaunch is `HomeLayoutTests`' on the host) | Simulator | `HomeSettingsUITests` (`xcodebuild … -only-testing:GrabberNativeUITests/HomeSettingsUITests test`), then the `ui` home_rows lines in the log |
| Ink side by side (story 1209): the pen-to-frame numbers, the median, a dropped sample, the readout, the log fields, the web board's address and its probe | Host | `InkLatencyTests` |
| Settings → PaperKit board opens full screen with the tool picker and its **+** showing at once; a finger stroke lands; the **+** offers *Add Shape* and *Add Text* (story 1222: a merged feature Igor can't reach fails the gate) | iPad simulator | `IPadPaperKitBoardUITests`, one launch (skips on a phone) |
| A real board's tool picker offers no **+**, no *Add Shape* and no *Add Text*: it keeps only ink (story 1335) | iPad simulator | `IPadPaperKitBoardUITests.testARealBoardsPickerOffersNoShapesOrText`, one launch (skips on a phone) |
| Settings → Ink side by side opens both halves; a stroke on the left half is counted in its corner (the web half needs the real Cockpit, and the feel needs the iPad) | iPad simulator | `IPadInkSideBySideUITests`, one launch (skips on a phone) |
| Three tiles to a line, Recent beside Random, Settings the last tile (#284–#286); the Report a problem tile opens the report sheet (story 252) | Simulator | `HomeGridUITests`, one launch |
| The home screen and the sheet, drawn | Simulator screenshot | launch plain, and with `SIMCTL_CHILD_GRABBER_HOME=settings`, then `simctl io screenshot` |

What the native rungs can and cannot see of the Gym Timer:

| Change | Where it must be verified | How |
|---|---|---|
| Phases, rounds, when each cue and duck hold falls, pause and resume, the catch-up after being away | Host | `TimerEngineTests`, `DeriveTimerStateTests` (the engine takes the clock as an argument) |
| The duck window's opening, holding and letting go | Host | `DuckWindowTests` with a hand-advanced clock |
| The workout in the app's hands: cues on their seconds, one window per boundary, the session taken at START and let go at the end (through the last window, or at once for a finish found on coming back), a stop keeping the session, RESET letting go once, the card pushed per phase, the lit screen following the screen, yielding to breathing or a call (story 191), a workout surviving *Done* (story 188) | Host | `TimerSessionTests`, `TimerAndBreathingTests` with a fake phone and a hand-moved clock |
| Who gives way over the audio session, and who has the microphone: a call takes it from chat's dictation or the report's, anyone else waits for whoever has it, a holder that stopped lets go ([spec](superpowers/specs/2026-11-10-microphone-floor-design.md)) | Host | `AudioFloorTests` (every pair of recorders has a row; a call refuses the timer and breathing the session, story 1071) |
| Two recognizers on the real microphone: a call starting mid-recording, the report's mic during a chat recording; on an iPad, chat's mic beside a board's (after #821) | Phone only | record a message, start a call or shake, `just pull-logs phone ipad`, read `mic_floor` / `chat_voice` |
| The Custom dials' arithmetic: drag and turn into whole steps, the flick multiplier, the ranges held, the arc's angles | Host | `TimerDialsTests` |
| The drums (and the knobs and arc to try): their look, a swipe and a tap moving Work | Simulator | `GRABBER_TIMER_DIAL=<style>` screenshots; `GymTimerDialsUITests` (taps and a swipe on the Work drum). The haptic ticks are the phone's |
| Custom preset snapping, the LED glyphs and geometry, the turn's margins, the stopwatch, the accessory log's SQL and grouping | Host | `CustomPresetTests`, `SevenSegmentTests`, `DeviceTurnTests`, `StopwatchTests`, `AccessoryLogTests` (real SQLite, in memory, in a pinned time zone) |
| The timer in the app: every cue's file playing in the count voice, nothing about the audio session failing | Simulator | the `timer:` checks in `sim-smoke.sh` (one 15 s workout, judged once its last lines are in, story 1010) |
| A breathing link pausing a workout left running, found paused (story 191, #791); the breathing link closing the timer, the workout giving way and an unknown preset starting nothing | Host | `HomeStackTests`' `testWarmLinksOverTheTimer` |
| Which voice counts: the default, the remembered choice, every voice having all six files | Host, then simulator | `CountVoiceTests` (the files on disk); the `voice:` checks in `sim-smoke.sh` (`voice: adam` by default, the hook's `aussie`) |
| Timer settings: the gear, the three rows and the checkmark | Simulator screenshot | `SIMCTL_CHILD_GRABBER_TIMER_SETTINGS=1 xcrun simctl launch …`, then `simctl io screenshot` |
| Hearing each voice, the sample on a tap, a change taking effect mid-workout | Phone only | choose each voice in the sheet, start 30 SEC, `just pull-logs`, read `ui` count_voice / `timer_voice_sample` / `timer_cue` voice |
| The face, upright and turned | Simulator screenshot | `SIMCTL_CHILD_GRABBER_TIMER=10,10,2 SIMCTL_CHILD_GRABBER_TURN=left xcrun simctl launch …`, then `simctl io screenshot` |
| Music dipping and coming back, a podcast pausing and resuming, cues with the phone locked or the timer left running (*Done* mid-workout), the real turn, the screen staying lit | Phone only | run a workout with music, lock for a round, `just pull-logs`, read `timer_session` / `timer_duck` / `timer_cue` / `timer_interruption` |
| The Cockpit's bridge wire format (parsing, payloads, the injected scripts run in JavaScriptCore), the output roster and re-assert rules, the client tag, which links stay | Host | `BridgeParseTests`, `BridgePayloadTests`, `BridgeScriptTests`, `AudioRoutingTests`, `CockpitPageTests` |
| The Cockpit in the app: page loaded with the tag, `audio.ready`, a device list delivered and acknowledged by the page, one answer per request, the call's screen hold | Simulator | the `cockpit:` checks in `sim-smoke.sh` (the bridge test page); `GRABBER_COCKPIT=open` alone loads the real tailnet page when the Mac is on the tailnet |
| The Cockpit screen's loading, page and panel: the unreachable panel with its reason, a 404 or a failure, Back or Cockpit taking the panel down, which of Back and Cockpit show | Host | `CockpitPageStateTests`; `CockpitBackUITests` keeps one real Back, Cockpit from two deep and Done |
| Real microphones and headsets in the pickers, a route put back after the page's capture starts, AirPods arriving mid-call, the microphone prompt, the screen held through a call, Done and back keeping the page | Phone only | open the Cockpit with AirPods paired, pick them, start a page call, `just pull-logs`, read `audio_route` / `cockpit_bridge` / `keep_awake` |

What the native rungs can and cannot see of links and Shortcuts ([spec](superpowers/specs/2026-10-06-native-links-design.md)):

| Change | Where it must be verified | How |
|---|---|---|
| What every link asks for, its parameters, ranges, bad input, the link each route is written as, the Links screen's list | Host | `AppLinkTests` |
| Where a link lands from every screen, which screen is in front and what a report names, who wins when two links come within the 0.7 s wait (#818), a link home, the warm links over a running timer, what each held tile's choice opens | Host | `HomeStackTests` (the stack's reducer over every link pair), `HoldChoicesTests` |
| A link through iOS opening the app cold and starting the timer, Copy on the Links screen | Simulator | `xcodebuild … -only-testing:GrabberNativeUITests/LinksUITests test`, then the log's `open_url` |
| The Shortcuts actions and Siri phrases, the Action Button, a link from another app or a widget | Phone only | build a shortcut of *Start Gym Timer* (1 MIN), run it with the app closed, `just pull-logs`, read `open_url` from: shortcut |

What the native rungs can and cannot see of the eulogy song ([spec](superpowers/specs/2026-10-07-native-eulogy-design.md)):

| Change | Where it must be verified | How |
|---|---|---|
| Play, pause and resume where it was, a scrub (playing or paused as it was), restart, the ✕, the finish, a call pausing it and holding it off, a refused play's two retries, a song that cannot load or start and letting the audio go, the #370 reload and drift lines | Host | `SongPlaybackTests` with a fake player and clock |
| The song really playing, restart, the small player's pause, open and ✕ | Simulator | `EulogyUITests` (`testThePlayRestartAndTheSmallPlayer`) |
| The blog's launchers and *Open on Suno* leaving for Safari | Simulator | `EulogyUITests` |
| The lock screen's play, pause and scrubber, a call or Siri interrupting, music pausing and coming back, the car's hands-free line | Phone only | play it with music on, lock, use the lock screen, start a call; `just pull-logs`, read `eulogy_song` |

What the native rungs can and cannot see of the live tile ([spec](superpowers/specs/2026-10-06-native-live-tile-design.md)):

| Change | Where it must be verified | How |
|---|---|---|
| The reading written and read back, the countdown and *to spend* worked out at drawing time, the age and when it turns orange, nothing written being the placeholder | Host | `UsageSnapshotTests` |
| Today's strip and Health under the usage: marks, counts, steps/HRV/exercise, short forms, the dash, independent local-day expiry and round trips | Host | `TodayGlanceTests` |
| The tile drawing the app's last reading (small and medium), being added to the home screen, its Gym Timer button starting the timer | Simulator | `xcodebuild … -only-testing:GrabberNativeUITests/UsageTileUITests test` (needs the Cockpit reachable from the Mac; it adds the tile through SpringBoard's gallery and keeps screenshots of the gallery and the home screen), then the log's `usage` load with tile: true |
| The tile on the phone over hours: redrawing every quarter hour, the orange age, today's numbers drawn and gone at midnight, Breathe and Call Larry from it, the App Group on a device-signed build | Phone only | add the medium tile, leave the app closed for two hours, look; tap each button; `just pull-logs`, read `usage` tile and `open_url` |

What the native rungs can and cannot see of Box breathing:

| Change | Where it must be verified | How |
|---|---|---|
| Cycles from the sliders, the summary and Done lines, each step's length and order, the ring, the circle's eased size, the hold bar, time left | Host | `BreathPlanTests` |
| Steps called on their seconds, 30 cycles without drift, pause and resume mid-step, the lead-in, a late look | Host | `BreathRunTests` (the run takes the clock as an argument) |
| The tones: length, quiet edges, no clipping, a valid WAV | Host | `BreathToneTests` |
| The session in the app's hands: steps on their seconds, each phrase or tone in order, the keepalive for the session (stopped on a pause), the lit screen held and given back, the card per step, Back and leaving letting go, VoiceOver's words | Host | `BreathSessionTests`, `TimerAndBreathingTests` with a fake phone and a hand-moved clock |
| The session in the app: every phrase from its file | Simulator | the `breathe:` checks in `sim-smoke.sh` (one 10 s session) |
| The look of Setup, the circle (running, on a hold, paused) and Done | Simulator screenshot | `SIMCTL_CHILD_GRABBER_BREATHE=open` for Setup; `6,1,off` and a screenshot at ~3 s (inhale), ~8 s (hold) and ~26 s (Done); `6,1,off,3` for the paused circle; then `simctl io screenshot` |
| How the voice and tones sound, cues over playing music, the screen staying lit, the session and its cues carrying on with the phone locked, Reduce Motion, VoiceOver | Phone only | a session with music on, lock for a cycle, `just pull-logs`, read `breath_session` (other_audio) / `breath_keepalive` / `breath_cue` / `breath_phase` (late_ms while locked) |

What the native rungs can and cannot see of the Live Activity (both screens and a call; [spec](superpowers/specs/2026-10-04-native-live-activity-design.md)):

| Change | Where it must be verified | How |
|---|---|---|
| The call on the card (stories 1801–1807, 1809): calling, live, muted, ended, a failed, cancelled or unanswered call clearing, a redial keeping the timer, who has the lock screen and who the island beside a counting timer or breathing, Hang up acting only on the card's own going call, a tap that never dials and closes the screen in front first | Host | `LiveActivityCallTests`, `CallCardLinkTests`, `HomeStackTests` |
| The call's card requested at the tap on Call and ended at the call's end, each accepted by iOS | Simulator | a call on the fake bridge, then the session log's `live_activity` lines with kind call |
| The call's lock-screen card and island, Hang up from a locked phone, a tap opening the call screen with a timer still counting | Phone only | a call with the phone locked, then with a Gym Timer counting; `just pull-logs` |
| What the card says for each phase, step, pause and finish; that it is pushed only at steps and pauses, not every second; the exact end of a step through pauses and the lead-in | Host | `GymTimerActivityContentTests`, `BreatheActivityContentTests`, `PhaseEndsAtTests` |
| The card requested, pushed once per step, ended on the finish, each accepted by iOS (or the one `unavailable` line if Live Activities are off) | Simulator | the `live activity` checks in `sim-smoke.sh` (`live_activity` events, timer and breathe runs). The simulator has Live Activities on |
| The compact island: its words, colour and countdown, running and paused | Simulator screenshot | start a session (`SIMCTL_CHILD_GRABBER_TIMER=1min`, `GRABBER_BREATHE=8,3,off`, or `6,1,off,3` for paused), `xcrun simctl launch <udid> com.apple.Preferences` to put another app in front, then `xcrun simctl io <udid> screenshot --mask=black` — without `--mask=black` the island is not in the picture |
| The lock-screen card, the expanded island (long press), the minimal view beside another app's activity, *DONE!* / *Done* and its going a few minutes later, the countdown reaching zero with the cue, a tap landing on the screen, a card left by a killed app gone at the next launch, Live Activities switched off in Settings | Phone only | a 2 MIN workout: lock during round 2, STOP, START, run to DONE!, tap the card; a breathing session locked in cycle 3; then `just pull-logs` and read `live_activity`. The headless simulator here has no Simulator app, so nothing can lock it or long-press |

What the native rungs can and cannot see of Places ([spec](superpowers/specs/2026-10-04-native-places-design.md)):

| Change | Where it must be verified | How |
|---|---|---|
| Stays, the consecutive same-place merge, Place N numbering, known-place matching and growing, the day cards and strips, the daily text, today's route and the map's framing | Host | `StayClusteringTests`, `KnownPlacesTests`, `PlacesDailyTests`, `TodaysRouteTests`, `PlaceStyleTests` (the jest cases, translated, in a pinned time zone) |
| The same answers as the TypeScript on real data | Host | `PlacesFixtureTests`: the 36 601-point fixture against `Fixtures/places-expected.json`, written from the TypeScript `lib/` before the React Native code was removed (2026-10-17): the file is now the record, changed only by a deliberate behaviour change |
| The store: insert, range, prune, settings keys, known places, import twice, a file that is not a database, the export snapshot | Host | `LocationStoreTests`, `PlacesFixtureTests.testImportTheRealExportTwice` (real SQLite, in memory or a temp file) |
| Import of the real export (and again, adding nothing), the export file's contents, tracking on with Always and points stored as the simulator moves, recording resumed at launch, retention lowered pruning at once, no `error` | Simulator | the `places:` and `tracking:` checks in `sim-smoke.sh` |
| The screen: map with pins, You and today's path, the day cards, full-screen map | Simulator screenshot | the hooks above, then `simctl io screenshot` (`~/tmp/agent/image/places/`) |
| The unnamed places: which, where, hours, visits, the suggested radius (against the real fixture), the dot's size and the card's lines | Host | `UnnamedPlacesTests` |
| The screen's choices: the Today · 7 days switch and its remembered setting (an unknown value, an unsavable one, an import leaving it alone, the real export's week path), retention and its prune, the naming card (the offer to grow first, *Create new*, closing on a save, staying open on a failure, the default radius), naming a grey dot on the real export, the line under the map and its copyable failure (a refused import, the latest import winning, a re-read keeping it, no database, bad JSON, a failed delete), the export file, only the newest read shown | Host | `PlacesScreenTests` (real SQLite in a temp file, the real export where geometry matters); the rules are the spec's "Who wins" |
| Place icons: the name's guess, the Apple Maps rules (by name, then the nearest), what is remembered, chosen over everything, the twenty symbols existing | Host | `PlaceIconsTests` (the real fixture's Apple Maps answers, as the simulator got them, in the cases) |
| Apple Maps' answers for real places, the icons on the pins, the picker changing a pin at once | Simulator, online | `place_icon` lookup lines in the session log; `GRABBER_PLACES=map` and `open,edit:Home` screenshots; `PlaceIconUITests` |
| A grey dot's card, *Name this place*, the dot becoming a named pin | Simulator | `GRABBER_PLACES=map,unnamed` (and `,name`) screenshots; `PlacesUnnamedUITests` names the place and deletes it again (the fixture copied to `Documents/import-fixture.db` first, as `sim-smoke.sh` does) |
| The permission prompts (While Using, then Always; *Keep Only While Using* turning the switch back off), points with the app in the background and after it was closed (the significant-change relaunch), the blue indicator, an overnight at home read as one stay, the precise fix moving You, Use current at a real place, sharing the export to the Mac and sharing Context Grabber's export into the app, battery with both apps tracking | Phone only | turn tracking on, leave the app closed for a day, `just pull-logs`, read `location_permission`, `tracking`, `location_point` (background: true), `location_fix`, `prune`, `import`, `export` |

What the native rungs can and cannot see of the call:

| Change | Where it must be verified | How |
|---|---|---|
| The call's states, frames both ways, captions, mute, restart, the no-first-frame reset and redial, the zeros re-arm, the probe, the five-second counters, audio not arriving, the problem line (who wins, one mic restart per call), endings; a dropped call's resume, location recovery, refusal (whether the fresh call keeps the running audio, and the capture cutoff) and 90-second deadline (on elapsed time, whatever the wall clock does) and the order of its tones (stories 1810–1813, 1820) | Host | `CallSession*Tests` (fake socket, fake audio layer, a hand-advanced `FakeScheduler`: the jest cases of `callSession.test.ts` translated), `CallResumeTests` |
| The watchdog's verdicts, the call log's lines and trouble rule | Host | `CallWatchdogTests`, `CallEventLogTests`; the automatic report's window, cap and format are BugKit's own tests |
| A whole call in the app: start frame with the client tag, mic frames up, PCM down scheduled, captions, the hang-up's dump, `stt_stop` and `stop` | Simulator | the `call (synthetic)` and `call (real audio)` checks in `sim-smoke.sh` against `scripts/native/fake-bridge.py` (with the `devices` list right after the start and a `set_input` for an unlisted mic refused, then a listed one switched with its caption, stories 1808 and 1822); its `reconnect` checks run the fake bridge's `resume` and `refuse` modes (the same conversation with the held row once, or a fresh call that says so, its `refusal_audio` line naming the usual path in front, both tones requested and bundled) |
| Echo cancellation, the call with the phone locked, interruptions, AirPods and route changes, a real call to Larry, a real network drop and how the reconnect tones sound on earbuds, a real troubled call reaching an issue, the Call Larry Shortcut | Phone only | call Larry, lock for two minutes, `just pull-logs`, read `call_audio` / `call_stats` / `call_heal`; after a troubled call, `bug_report_auto` in the log and the always-on listener files *Automatic report: call_trouble* within five minutes — watch it land in `~/tmp/agent/bugs/inbox.jsonl` |

What the native rungs can and cannot see of the mirror and Grab Context:

| Change | Where it must be verified | How |
|---|---|---|
| Health math, sleep nights, the week's series, box plots, card and sheet text, the cache | Host | `MirrorHealthTests`, `MirrorWeeklyTests`, `MirrorBasicsTests` (ports of the jest cases, pinned to America/Los_Angeles) |
| The export, byte for byte with the React Native app | Host | `MirrorFixtureTests`: the native grab over `mirror-fixture.json` against `mirror-{summary,raw}-expected.json`, written by running the React Native app's own `lib/` (and a transcript of App.tsx's grab) over the same fixture before that code was removed (2026-10-17): the files are now the record |
| HealthKit's answers (units, overlap, order) giving the same bytes | Simulator | `just native-sim-health` once (a UI test grants Health's two-page access sheet — topics, then *All Recorded Data* — which simctl cannot tap), then the `mirror:` checks in `sim-smoke.sh` |
| Today and a sheet, drawn | Simulator screenshot | `SIMCTL_CHILD_GRABBER_MIRROR=fixture SIMCTL_CHILD_GRABBER_METRIC=sleep xcrun simctl launch …`, then `simctl io screenshot` |
| A metric's detail filling a wide window, dragged away on an iPhone, a report opening over it (stories 441, 442) | Simulator, an iPad and an iPhone | `MetricDetailUITests` on each; a narrow Split View, resizing with a detail open (stories 443, 444) and a real shake are the iPad's |
| Igor's own Health: the cards equal the current app's Body tab; sources, preferred units; Health's access sheet | Phone only | grab in both apps, compare; `just pull-logs`, read `mirror_grabbed`, `health_query_failed` |

A new behaviour that only a tap can reach gets a hook and a log event in the same change; a check without an event
to wait on is not a check. `GrabberNative.xcodeproj` is generated from `native/project.yml` by XcodeGen
(`just native-project`, run by the build recipes) and is not committed.

Analysis bugs (a wrong stay, a place that did not match, a sleep total that is off) are reproduced on the host first:
put the data in a fixture or a test, make it fail, fix, then ship. Never tune by reinstalling. The real-data fixtures
are `__tests__/fixtures/locations.json` (36K real points), `context-grabber.db` (a real export with 4 known places;
`sqlite3` opens it on the Mac) and `heart-rate-2d.json`; a geometry threshold is checked against them before it ships
(the place-merge gate moved 50 m → 500 m because the tight gate caught 0/10 unmatched stays).

### The chat suite's classes

What `scripts/native/test-chat-ui.sh` runs, one class a line in name order, so PRs that add classes touch different lines;
`scripts/native/test-testing-lists.sh` fails when this list and the script's disagree (story 1502). The chat views
decide nothing: the rules behind each class are host tests, named on its line. A table in a bubble (story 747) is
`ChatTablesTests` on the host: the parsing and what VoiceOver reads (story 770).

- `AskAlertUITests`: a "New decision" alert's link (`grabbernative://ask?id=`, from home and with Chat in front) opened through iOS lands straight on that ask's card, never the chat list or Decisions first; an ask no longer open says so and offers Decisions; another ask's card opens over it with nothing typed and no *Close…* prompt (bead context-grabber-rr2y) (story 1714)
- `AskDraftUITests`: a link swaps a decision and its *Other* words and close reason stay with the original decision. Words typed on a decision's thread card are on its alert card after Back, and typing there keeps them. A deliberate option tap sends one answer for the visible decision. With the guard on, the fake Cockpit records no requests during the swap, the card counts its refused (dimmed) taps, and exactly one answer for the new decision follows the deliberate tap. After *Open chat* and Back, an option tap answers that decision at once. With `TEST_RUNNER_ASK_DRAFT_TAP_GUARD=0`, the racing tap must send exactly one answer for the new decision (stories 2015, 2016, 2018, 1763, 1764)
- `ChatArchiveUITests`: archiving (stories 307–309, 311, 316, 506): only what the real list shows — the + and the voice button floating over it with the pinned thread on top, a real swipe and its Undo, Select's ticks and *Archive (2)* clear of the buttons with one Undo, the ⋯ menu archiving and going back, and a swipe under Done unarchiving. Which row offers what, Review, Cancel, the counts and lines, a refusal putting a row back, the five seconds, an Undo waiting for its archive's answer and a list read racing a change are `ChatArchiverTests` on the host
- `ChatAskSearchUITests`: searching the asks on *Decisions* (story 1132, against the fake's `/asks/search`): an option's word finds its ask, an answered-only match shows once *Answered too* is ticked, a 502 is a copyable problem, a tap opens the ask's chat with its card; the request, decoding, count line and tap rule are `ChatAskSearchTests` on the host; and the Chat list's box finding asks (story 2055, the fake's `/fake/answered-ask` and `/fake/ask-search-down`): with none open, an answered ask shows as an *Asks* group alone, a failed ask search is a copyable problem beside the matching chat, a tap lands on the ask's chat; the group's order and empty line are `ChatListAsksTests`
- `ChatCallControlsUITests` checks a live synthetic call's controls row on the fake bridge (story 082): mute, restart and hang-up each at least 44 pt, in the lower part of the screen, hang-up far from mute; mute toggles and keeps the call, and hang-up ends it.
- `ChatCallLiveHeartRateUITests` checks *Live heart rate on calls* with a synthetic call on the fake bridge (stories 1088–1089, 1800). The tests simulate a missing Exercise Analyzer with `GRABBER_LIVE_HR_EA=absent`. With the switch on, the call stays live and shows the missing-app notice. With it off, no notice appears.
- `ChatCallTurnMarkUITests` checks the live line's marks on the fake bridge's slow agent (`/unheard`, story 1837): a finished sentence shows *sent*, then *not heard yet* 8 s on with the words still readable (a screenshot kept in the result bundle), and when the agent has it 18 s after it was sent, Larry answers, the mark goes and the live line reads *listening…*; the rule is `CallUnheardTests` on the host.
- `ChatCockpitDownUITests`: the Cockpit down (stories 1604–1606, against the fake's `/fake/down`): a list that never read shows *Cockpit not answering* at once and fills, losing it, on its 15-second retry; an open thread keeps its messages under the banner and loses it at the first poll through; when it shows and its words are `CockpitDownTests` on the host; a thread whose first read is slow (the fake's `/fake/slow`) says *Loading this chat…* until its messages replace it (story 1608, the rule is `ChatThreadLoadingTests`)
- `ChatDecisionUITests`: decision cards (stories 830–832, #878): against the fake Cockpit's three asks, which it holds only once a test posts `/fake/asks`: the chat an ask was filed from marked *Decision waiting* (the ask's `thread`), *Decisions (3)* under Larry's thread, the card answering with what the fake records (`post_to_chat` among it) and giving way to Igor's message *Decided: …* in the thread, the mark and the count going, a refused answer leaving the card with a copyable problem, and with `"long": true` a context longer than the screen opened inside a card that stays at about 60% of the thread, scrolling to its last option with the message bar on screen (story 1603), and with `"link": true` a web address in a card's context a link that opens Safari (story 1703), and with `"wordy": true` long options, at an iPhone's width the long one several lines tall (at an iPad's it fits one line, its caption whole), and answered by its full label, a screenshot of their corners kept (#1575); and the message field tapped in the long card's thread folding the card to its line under the title, a seeded link chip under it, and no microphone row while typing. A tap on the heading dismisses the keyboard with either saved fold, and an unsent *Other…* draft survives a switch to the message field and back (story 1716, #1595); the requests, outcomes, order, marks and lines are `ChatDecisionsTests` on the host
- `ChatDraftUITests`: unsent words (stories 1794–1797): back in their own chat only, a new chat's too, after a relaunch, and gone once sent. Whose words are whose, and stories 2019–2020 and 2023–2024, are `ChatDraftsTests` (host); the file, and stories 2021–2022, are `ChatDraftFileTests` (host)
- `ChatEnterUITests`: one Return sends (story 749): a new chat's first message, then the next, each sent by a Return typed at its end, with no new line after it on the fake Cockpit and the bar empty (`ChatEnterTests` on the host decides what counts as a Return and where a modified Return's new line goes). A hardware keyboard's Shift-, Option- and Command-Return (story 1704) are a device check: XCUITest's synthesized Return reached nothing in the bar on the iPad simulator
- `ChatFileUITests`: a delivered PDF as a file row that opens in the system preview (story 1125, on a thread it adds with `POST /fake/file-thread`). The mixed attachment fixture produces a screenshot and assertions for the PDF and named download rows (stories 1762, 1767)
- `ChatImageUITests`: the full-size picture's two ways back in one launch
- `ChatLinkDirectUITests`: a link to one chat, opened through iOS, lands on it directly (stories 721, 737): cold, with another chat open, with the Gym Timer over Chat, and with a problem report being written (the report and its words stay in front, and once it's cancelled the link's chat is there)
- `ChatMoveUITests`: *Send to new chat* (story 820, on thread igor2-88g.820): not offered on Larry's message, Igor's moved to a new chat that opens and that Larry answers, and the old chat, opened afresh, keeping Larry's reply and a *Moved to a new chat* line that opens the new one; the fake Cockpit's move lasts its life, so a rerun needs a fresh one, as the script starts
- `ChatNewChatAgainUITests`: the + opens a new chat again after the last one landed and was left by Back, by Home and back to Chat, by another thread, and by two quick Backs to Home, with animations on (#1365, story 1607)
- `ChatNewThreadUITests`: a new chat's typed first Send starts the thread under its first line, the bar holds the next back until it lands, the next goes into that thread and the field empties with the keyboard up (story 274); the voice button beside the + and the + after it opening the ordinary bar with the keyboard up and, against `scripts/native/fake-bridge.py` (port `CHAT_BRIDGE_PORT`, default 8797), a live call keeping the mic from it (#637), the bar's mic beside Send and its picker (#625). Where a Send goes, when it can, the bar's lines, the title and the focus rule are `ChatNewThreadScreenTests` on the host
- `ChatReactionUITests`: holding a message (stories 518–519, 540–541): the menu on Larry's and on Igor's own, *Yes* on the newest, *No* on an older one under its quote, read from what the fake's Larry repeats, and *Quote in reply* filling the bar and sending nothing
- `ChatSkillThreadUITests`: a skill's thread (stories 512–515): pinned under Larry's with no way to archive it, its reply arriving by itself, a failure as a copyable error with 👀 on Igor's message, and the list row naming it
- `ChatThreadHeaderChipsUITests`: an open chat's chips under its title (story 1798, against the fake's described page chat): *Page* and the machine chip in the Cockpit's order; a chat with no chips shows no chip line.
- `ChatThreadPiecesUITests`: a described thread (stories 1707–1708, against the fake's described page chat and its action route): its chips on the row, its actions on the long press after the row's own items, *Archive* then *Unarchive* carried out by the fake Cockpit; and on an iPhone the rows taking the screen's width with the chips whole (#1576, story 1710; `GRABBER_SHOTS` keeps the list's picture); its time compact and *Review* on the picker's line (#1577, story 1711); the decoding, the waiting queue and each answer's outcome are `ChatThreadPiecesTests` and `ChatActionQueueTests` on the host
- `ChatThreadSearchUITests`: searching the chat list (stories 1616–1618, #1443, against the fake's `/chat?q`): a title's word shows only that thread, a word only in an older message shows it once the Cockpit answers, *No chats match.*, a failed search keeps the phone's own match under a copyable 502, an emptied box brings the list back, a tap opens the thread; the matching, merge and request are `ChatThreadSearchTests` on the host
- `LarryTodayWidgetUITests`: the Larry today widget in its large size, drawing the fake Cockpit's `/widget/larry.json` (the host fixture `Fixtures/larry-today.json`), its refresh button staying in place, and a decision's tap landing on its card with no home screen on the way; and in the iPhone's full screen, the Inbox box under the figures and the rows under it (stories 2061–2070; `LarryTodayTests` and `LinkRunnerTests` on the host, the other sizes, the Lock Screen and the redacted state in `LarryTodayPreviews`)
- `LarryWidgetUITests`: the Larry widget in both sizes, and where each of its taps lands, from home, a chat, a decision and another Grabber screen (stories 1781–1787, 2011–2014, 2033; `LarryWidgetSnapshotTests`, `AppLinkTests`, `HomeStackTests` and `ScreenOwnerTests` on the host)
- `LinksDirectUITests`: *Start a chat* (`grabbernative://chat?new=1`) opened through iOS lands straight on the new chat (#1578, stories 577–578): with Chat in front on its list, from home, from a thread opened from the list or by a `chat?thread=` link, never the list or Chat closing on the way, and after the last new chat was sent a fresh, empty one in place; and the home screen's + opens the new chat with the keyboard up, never the list (#1604, story 579), Back from it is home, with nothing sent or after the first message (stories 589, 720), and *Start a chat* while one is being written there keeps the text (story 577). The fake Cockpit case for story 721 opens a named chat from the list and checks which screens appear. `HomeStackTests` checks routing order, including the sheet and report cases (stories 721 and 737).
- `ShareCardUITests`: the share card from Safari's own share sheet (stories 1788–1790): the keyboard is up with no tap, the fake's list held four seconds (`/fake/slow` `{"list": 4}`) arrives while typing and leaves the words and *New chat* alone, and *Retry* lists the chats after `/fake/down`. The app's launch leaves `GRABBER_CHAT_URL` in the App Group for the card, on a simulator only

### The whiteboard suite's classes

What `scripts/native/test-whiteboard-ui.sh` runs, one class a line in name order, so PRs that add classes touch different
lines; the script lists them one a line too, and the ladder reads its whiteboard classes from the script, so a new class
is its file, its line there and its line here. `scripts/native/test-testing-lists.sh` fails when this list, the
script's and the `Whiteboard*UITests` files disagree, or the script's list is out of name order (story 1502). Every board is on paper (the old canvas went 2026-11-07, its boards 2026-11-22). The suite boots a fresh simulator
once, first, and leaves it booted after (story 980), because keys reach the app only in the first test after a boot
that presses any: the ⌘V test fails on a simulator that has already had one. An iPhone only looks at boards (story 746).
Ghosts staying when the Pencil touches down, a ghost tapped during a Pencil stroke, a second turn after the Pencil lifts
(story 359's rules are `WhiteboardPacerTests`, on the host), undo of a kept ghost, a colour reaching another device
over iCloud, and Larry's marks landing by eye on what he saw are checked on the iPad; how the ghosts sit beside real ink
on the iPad is for Igor's eye. How faint the grid looks, and how it feels at 120 Hz on a big board, is too.

- `WhiteboardAnswerCardUITests`: has Larry put an answer card on a board through the fake's `POST /fake/larry-answers`, checks it lands as *Larry · <title>* over his words, opens read-only with nothing to answer and collapses to its title line; and that an answer naming a question card (put there through `POST /fake/larry-asks`) folds that card to *✓ <the answer's title>* and lands under it, as the web board does (stories 1355–1357, #1439); what lands where and what the cards say is `WhiteboardAnswerCardsTests`, on the host
- `WhiteboardBubblesUITests`: opens a board's conversation, switches it to Bubbles and has the fake's `POST /fake/larry-says` add twelve long replies: the bubbles replace the lines, keep the panel to a fifth of the window, show Larry's newest on the left and in view, Bubbles is still picked on a new board after a relaunch, and Lines brings the text back (story 1277, #1384); which messages become bubbles and on which side is `WhiteboardPanelLookTests`, on the host, and the Pencil on the bubbles is the iPad's
- `WhiteboardCockpitBoardsUITests`: with Boards from the Cockpit (beta) off the boards list has no *From the Cockpit* section; on (`-whiteboard_boards_from_cockpit YES`), a board made in the fake's store with `POST /boards` is listed there with its versions (stories 1339-1340, cockpit-8kh); a board opened from it on the trial canvas saves a drawn stroke (*Saved · version 1*, and the fake holds it), takes a stroke the fake was armed to refuse (`POST /fake/store-next`) back off the canvas with a copyable note, and keeps ink drawn on a board the fake deleted (`POST /fake/store-remote`) as a new *(kept ink)* board (stories 1344-1346); the requests, the rows and the sync pass that pulls first and sends one save at a time are `CockpitBoardStoreTests`, and the strokes-to-ops encoding `CockpitBoardEditTests`, on the host; the Pencil on the trial canvas is the iPad's; `testOneStrokeOnTheRealCockpitsScratchBoard` is skipped unless `GRABBER_REAL_COCKPIT_SMOKE=<scratch board id>` (an id starting `scratch-`) is passed to the runner, and then draws one stroke on that board on the real Cockpit and waits for its next version
- `WhiteboardConnectUITests`: an arrow drawn from one word to another, selected (`GRABBER_WHITEBOARD_SELECT_NEWEST`, as the simulator can't draw a lasso), offers Connect, and Connect leaves one clean arrow in its place (story 910); where its ends land, how it routes and how it follows are `BoardConnectorsTests`, on the host
- `WhiteboardConversationPlaceUITests`: opens a board's conversation, drags its grip down and reads the page moving down with it (the ? button's frame); taps Float and finds the card at the board's top left with the page back up, drags its top edge and its corner and reads it move and grow, relaunches to find it where it was left, and docks it back at its dragged height and double-taps the grip back to its own size (stories 1278, 1272, 1275, 1279, 1307, 1308, #1384); the bounds are `WhiteboardPanelPlaceTests`, on the host, and the Pencil on the card is the iPad's
- `WhiteboardDiagramBoxesUITests`: keeps Larry's diagram (two boxes, each a rectangle with a label inside, and an arrow between them, from the fake's `/fake/larry-draws {"diagram": true}`) with Keep all, taps the left box to select it and drags it up (`PaperScreen` reads no lower than three quarters of the screen): the left box moves, label and all, nothing is left where it was, the right box stays, and the arrow re-routes toward the moved box, including when the drag is the small-selection move of story 1201, read from the sheet's pixels (stories 1349–1351, #1528); which marks make a box and which arrows join is `WhiteboardDiagramTests`, on the host
- `WhiteboardDropRoomUITests`: draws a line, keeps Larry's three marks as one group, draws a second line lower down, taps the group to select it and drags it onto that line: the group stays where it was let go, the line moves straight down clear of it, the line above stays, and one Undo puts both back, read from the sheet's pixels (stories 1169, 973, 974); whether a move is a drop at all, however it was picked up, is `PaperProbePickupTests`, and the room it opens `BoardRoomDropTests`, on the host
- `WhiteboardEraserUITests`: picks the eraser by a tap in the real tool picker and draws on bare paper, reading the strokes from the Send button's label and the sheet's pixels: an eraser kept from the last launch draws no ink from the first stroke, and neither does one picked after BugKit's report sheet (story 1098, #1078)
- `WhiteboardGroupTapUITests`: picks the pen (an earlier launch can leave the eraser picked), keeps three marks of Larry's as one group, taps one of their strokes with a finger and reads the selection from its label (`whiteboard-selection-label`), then drags the group slowly with a hold before the lift and takes the drag back with one Undo, each circle read from the sheet's pixels (stories 947, 1144, #947, bead context-grabber-z93g), and with `GRABBER_WHITEBOARD_FAKE_OFFER=1` a stand-in for the iPad's handwriting popover comes over the tapped group and empties its selection silently, and the board puts the popover away and the group back so the drag still moves it (stories 945, 946, bead context-grabber-4nnh); which strokes a tap reaches is `BoardOutlineTests`, on the host
- `WhiteboardHelpFeedbackUITests`: ? and Feedback, one tap each at the board's top right: the cheat sheet lists the board's gestures and closes; Feedback opens BugKit's report sheet over the board, and once it is logged the board says *Feedback logged ✓*; the top bar keeps the Board menu (stories 950–953, #848)
- `WhiteboardLarryWaitUITests`: waits out the real twenty seconds of a board turn: with the fake's `POST /fake/larry-ops` `{"kind": "slow"}` Larry takes 45 s over one answer, nothing shows before twenty seconds, then *Interrupt* and no *Retry*, and a tap frees the board for a fresh ask (stories 777, 805); with `POST /fake/board-stuck` the newest board thread marks and its next picture is held, so the board says *Larry hasn't got the picture* with *Retry* and *Dismiss*, and a tap on *Retry* lands it (stories 775, 802, 804). `scripts/native/test-fake-cockpit-ops.py` holds the fake's half, and which state offers which control is `WhiteboardLarryWaitTests`, on the host
- `WhiteboardLetteringUITests`: pastes HI through `GRABBER_WHITEBOARD_PASTE` and reads the strokes from the Send button's label: single strokes on a new board, the Board menu's *Real font* redrawing nothing, still on when the board reopens, the next paste as closed outlines, and a new board back to single strokes (stories 1056, 1057); the outlines, a text's own lettering and reword are `BoardRealFontTests`, on the host
- `WhiteboardLinkChipUITests`: has the fake's `POST /fake/larry-ops` `{"kind": "link_reply"}` make Larry's reply end on a Lavish link, and checks the open conversation shows the *Larry: Lavish* chip with no tailnet address and that a tap on it opens the page (story 1127, #1138); how a link reads is `ChatBubbleLinksTests`, on the host
- `WhiteboardListeningUITests`: Larry holds on the board's picture with *waiting for more*, so the turn's clock stops, an ear and his words start the note's line and the panel's chip, and his next row takes them away (story 929); what counts as a hold is `WhiteboardLarryListeningTests`, on the host
- `WhiteboardOnPaperUITests`: a new board is a real board on paper (stories 590–612); a board drawn on the old canvas being dropped (story 1204) is `BoardIndexTests` on the host
- `WhiteboardOutlineUITests`: checks the gestures reach paper: a paste landing selected and its Delete, a margin tap making a header and a tap on its mark folding it, a Send on the folded board giving Larry the section whole and shaded with `picture_folds` beside the frame while the iPad stays folded (story 900, #1013), a hold bringing the menu with a margin drag making room (stories 853, 855, 858, 872, 874), a hold on ink offering Select and Delete, Delete taking only that line, and a hold off ink offering no Delete (stories 1186, 1187), and [header Undo and Redo](stories/10-whiteboard-outline.md#user-story-1179), including Undo after removing a folded header; where things land, how a section ends and what a fold moves are `BoardRoomTests` and `BoardOutlineTests`, on the host
- `WhiteboardPanelScrollUITests`: opens a board's conversation and has the fake's `POST /fake/larry-says` add more of Larry's long replies than the panel holds: the panel and the paper under it keep their frames, a reply after a finger scrolled up leaves it on the older messages, and scrolled back to the bottom it follows the newest again, read from the panel's VoiceOver label (story 887, bead context-grabber-97s); when it follows is `WhiteboardNoteTests`, on the host, and what the mic hears (story 1184) is the iPad's, as no hook keeps the board's mic on
- `WhiteboardPaperGhostsUITests`: with `WhiteboardPaperLinesUITests`, what paper shows: ghosts, a tap on one showing Keep and Dismiss and each doing its part, a tap off them dismissing nothing and giving a finger its pen back, or not with the Pencil in use (stories 825, 1152, 1153; the rules are `WhiteboardMarkChoiceTests`, on the host), and undo on the sheet
- `WhiteboardPaperLinesUITests`: ruled lines, the grid and page lines on every colour read from the screen's pixels, a colour and its lines staying with the board, and the first stroke after the Board menu (stories 434, 523, 538, 613–635, 652–657, with `WhiteboardPaperGhostsUITests`)
- `WhiteboardPaperPasteUITests`: what a page adds to a paste, through hooks, as XCUITest's taps never reach the system's paste button (stories 637–650)
- `WhiteboardPasteUITests`: a clipboard set by the test reaches a board on paper through ⌘V and one ⌘Z takes it all back (keys reach the app only in the first test after a boot that presses any, so this is the one test that presses them), and `GRABBER_WHITEBOARD_PASTE` brings a stroke a letter, the pause and the emoji note (stories 390–393, 638, 639); the layout, the caps and which note the bar shows are `WhiteboardPasteTests`, on the host
- `WhiteboardPlaybackUITests`: picks the pen (an earlier class can leave the eraser picked), draws three strokes, taps *Play* and reads the bar's status (*Stroke 3 of 3, paused* at the end), taps the second stroke's element to go back to when it began, steps the speed from 1× to 1.25×, plays to the end and skips 10 s back to the start, checks no *Writing above/below* label shows with all three strokes on the screen, then checks *Done* leaves the board as it was: the same strokes, saved, the same Undo and Send not used (stories 954–958, bead context-grabber-3tdv, #1169); the timeline, the pauses, the shared moments and the playhead are `BoardPlaybackTests`, and the stroke being drawn above, below or on the screen `BoardPlaybackOffScreenTests`, on the host, and the Pencil's real pace and a big board's frame rate are the iPad's
  - `testBackAndAFullWidthDoneLeavePlayback` draws one stroke on the iPad simulator. It checks that both exit buttons are wider than they are tall, that *Back* sits in the left half of the view, and that tapping *Back* restores the board controls and hides playback ([story 1369](stories/10-whiteboard-boards.md#user-story-1369)).
- `WhiteboardQuestionUITests`: has Larry put a question card on a board through the fake's `POST /fake/larry-asks`, answers it with an option through the fake's `/act`, and checks the card keeps the question over the answer, opens read-only, and that the card's strip collapses it to its short line and round without the strip moving, and a double tap cycles its looks without opening the popup (stories 880, 882, 883, 885, 1319, 1321), and collapses an open card to its '?' from the strip, brings it back and drags the '?' and the card without opening the popup (stories 1273, 1169, 1274); where cards land, the open asks naming a board, the answers fetched from `GET /ink/answers` and the eraser are `WhiteboardQuestionsTests`, on the host
- `WhiteboardQuietTapUITests`: finger taps on a board, with the Pencil seen and ink and text on the clipboard, bring up no system *Paste* or *Select All* (story 1276, #1385). The simulator never brought that menu up even before the fix: on the iPad it comes with Only Draw with Apple Pencil on, which a simulator can't set, so the iPad's log (`tap_menu_quiet`) is what shows the fix
- `WhiteboardReviewUITests`: a stroke, then the session's review after `GRABBER_WHITEBOARD_REVIEW_IDLE` seconds with `GRABBER_WHITEBOARD_REVIEW_FINDING` standing in a Keep that changed the pen: the note *Reviewed · 1 to look at*, the finding listed with *Copy* and *Show me*, the step's before and after, and the note gone once opened; a clean session after idle showing no note with no review row in the Board menu, and a board left right after writing whose review, started as it closed, shows when it opens again and goes with the next stroke (stories 1237, 1238, 1240, 1242–1246); the checks are `BoardReviewTests` and the recorder `BoardReviewRecorderTests` (a board opening with ink, erase, Undo and Redo, folds, paste, Larry's ops, a drop's room, owners put apart), on the host, and a real session reviewed after idle is the iPad's
- `WhiteboardRewordUITests`: a kept text made by To text (the fake reads every picture as "hello"), a finger tap on it, and its words changed or emptied in the field that opens where it is (stories 940, 941); the words, the wrap and Larry's event are `BoardRewordTests`, on the host
- `WhiteboardRowDeleteUITests`: the boards list's delete (stories 396, 399)
- `WhiteboardScratchOutUITests` uses three launches. The word scratch-out flashes and fades, Undo restores the word, and Redo takes it again so it stays gone when he writes on (stories 890, 1050). On a fresh board in the same launch, the eraser's sweep produces neither a flash nor a message (1108). The other launches check that a scratched-out fold stays gone (905) and that a zigzag on an empty board goes with a message, leaving zero strokes until Redo restores it (1051). `GRABBER_WHITEBOARD_ZIGZAG` reads the stroke that brings the board to that count as a fast zigzag (#999). `WhiteboardScratchOutTests` checks what counts as a zigzag on the host.
- `WhiteboardStoreMirrorUITests`: with Boards from the Cockpit (beta) on (`-whiteboard_boards_from_cockpit YES`), a board made while the switch was off is sent to the fake Cockpit from its Board menu (*Send this board to the Cockpit*): the fake holds it under the board's own id with its two strokes and the original drawing as an asset the create names (`original_asset`), and a third stroke drawn after it follows once the board saves (stories 1361-1362, cockpit-8kh); a board made with + while the switch is on is mirrored from its first save with no tap (story 1361); a header made by a margin tap on a mirrored board reaches the fake as a `header` over the mirror's stroke ids, and folding it gives that header `folded` (story 1368). With the switch off, nothing reaches the fake. The stable ids, the cut into saves under 8 MB and the backup gate (story 1363) are `CockpitBoardMirrorTests`, and the meaning in the web board's lists (story 1368) `CockpitBoardMeaningTests`, on the host; the real Cockpit is the iPad's, from Igor's own tap
- `WhiteboardTheirsTapUITests`: keeps three marks of Larry's one at a time with *Keep*, taps the first with a finger and deletes the selection, which takes that circle alone, the other two staying, and one Undo puts it back, read from the sheet's pixels (story 1140, #1171); a tap on one circle of his reply of three reads *Keep group*, and *Dismiss group* takes all three (stories 1285, 1286)
- `WhiteboardTitleRenameUITests`: taps a board's name in its bar and renames it there: the bar and the list's row take the name, a long name stays cut short with every bar button there, the next stroke draws and the Board menu still opens and closes, and another device's board has no tappable name (story 1160)
- `WhiteboardToTextUITests`: the hold menu's To text on the selected ink (`GRABBER_WHITEBOARD_AFTER_INK=select`), nothing beside it, its picture read by the fake's `POST /ink/to-text`, and the words in the ink's place, or a copyable problem with the ink left alone (stories 920, 921)
- `WhiteboardTurnUITests`: the whiteboard turn against the fake Cockpit, Claude's ghosts from `POST /whiteboard/suggest` and Larry's marks over chat (cockpit#85; the fake answers a message with a board's picture with a row of marks, and `POST /fake/larry-draws` has him draw unprompted): a stroke and a pause bring one ghost, *Send to Larry* brings his two beside Claude's one with no further tap, unprompted marks replace his, a reopened board shows his newest set, a dismissed set stays gone on the next look and the next open, and words on an empty board bring a ghost and reach the Cockpit in the turn's text (stories 344, 345, 349, 357, 360, 371, 380, 382, 383, 386, 388), read from the *Ask at my pauses* accessibility label (the ghosts showing) and the Send button's label (the strokes drawn); `testAPauseBringsAGhostAndLarryTakesATurn` keeps a screenshot of Claude's and Larry's ghosts in its result (story 371), and `testAskAtMyPausesOffAsksNoOneOnALarryOrAHaikuBoard` counts the fake Cockpit's pause requests via `GET /fake/turns` and reads the UI through accessibility ([story 1171](stories/10-whiteboard-boards.md#user-story-1171)). The turn's rules are `WhiteboardGhostTurnsTests`, on the host: Claude's fade and Larry's stay, each author's set replacing only their own, a stream's marks landing one at a time, a Cockpit that doesn't stream, whether the switch gates pauses and speech, a stale answer, words held for the next turn (stories 351, 357, 358, 367, 370, 373; the fake's `/many` and `/plain` addresses are left for a look by hand); a reading broken part way is `WhiteboardStreamTests`, on the host
- `WhiteboardUndoRedrawUITests`: a kept group dragged down near Igor's lower line and undone, with `GRABBER_WHITEBOARD_UNDO_LOOK=miss` so the first look after the Undo takes what it checks as missing: the view moves a screen away and back (never the strokes taken out and put back, story 1343), the next look finds them whole (`whiteboard-undo-look` reads `missing,whole`, one heal), both halves of the line are drawn, and Redo and Undo still take one step each (story 1203, bead context-grabber-9bll); which pieces near a change are looked at is `BoardUndoRedrawTests`, on the host. The simulator's own miss, a tile left blank after an Undo, shows only now and then


## Igor's pen touches replayed on the Mac: `just touch-fixture`

A gesture bug on the iPad (a scratch-out that stayed ink, a shape that didn't snap, a margin hold that drew) is settled on
the host against Igor's real stroke (stories 1104, 1105). The iPad's session log keeps each drawing touch's path
(`board_touch` path) and the stroke each gesture judged (the `path` on `scratch`, `shape_snap`, `shape_snap_none` and
`hold_stroke`; docs/debugging/whiteboard.md). After `just pull-logs ipad`:

```bash
just touch-fixture ~/tmp/agent/grabber-logs/ipad/<log>.jsonl [--board <id>] [--all]
just touch-fixture <log>.jsonl --out native/ContextCore/Tests/ContextCoreTests/Fixtures/touches/<name>.json
```

- **Each case** prints what the iPad decided and what the Mac decides for the same points, the board's own rules
  (`BoardTouchReplay`); DIFFERS marks a case where they part, which for a gesture's own stroke means the rule changed
  since that build.
- **The fixture**: `--out` writes the cases with `expect` as the Mac says now. Edit a case's `expect` to what Igor
  meant and `BoardTouchReplayTests` fails until the rule does; that is the fix's test. Name the case for what Igor drew.
- **Gestures only, by default**: scratch-outs, snaps, margin holds and touches held still at the lift. `--all` takes
  every pen touch, writing too: a committed fixture is in a public repo, so keep writing out unless it is the bug.
- A scratch-out's verdict here is its shape and speed; whether ink was under it needs the board's strokes, as in
  `Fixtures/scratch-out/`.

## The Board Lab: a whiteboard UI test without the whole app (story 1501)

`BoardLab` is a second app target, simulator only (`native/project.yml`, plan
`docs/superpowers/plans/2026-11-22-board-lab-plan.md`). It is the app's own sources with their own `@main` in
`native/BoardLab/`, and its only window is the boards list. It has the same `AppModel`, board and launch hooks, but
no home window and no scene-phase work. A whiteboard UI test class moves to it by changing which bundle it is in: its
file stays in `native/UITests/`, leaves `GrabberNativeUITests`' sources and is listed under `BoardLabUITests`, and
the ladder's `board_lab_classes` and `test-whiteboard-ui.sh` call it `BoardLabUITests/<Class>`. The GrabberNative
scheme runs both bundles. Today `WhiteboardEraserUITests` and `WhiteboardTitleRenameUITests` are in it. Measured on
the iPad simulator, the lab saves about 1.2 s a case for about 4 s more build; the plan has the table.
`GRABBER_LAB_SESSION=<name>`, with `GRABBER_CHAT_URL` set to the fake Cockpit, has the fake play that recorded session
(story 1174) on the lab's first board message.

## A view's preview as a picture: `just render-preview` (story 1625)

`just render-preview App/Breathe/BreatheView.swift ~/tmp/out.png` renders the file's first `#Preview` (a third argument
picks another, counting from 0) on the iPad Pro 11-inch (M5) simulator and copies the picture to the path. It goes
through Xcode's own tool service, `xcrun mcpbridge` (JSON-RPC over stdio): no Xcode window, no MCP client. A cold render
builds the app (35-105 s on the M5 Pro, depending on load); a warm one takes about half a second. A render runs in a
build lane, like the other simulator rungs, and waits for one when every lane is busy.

Once per Mac, Igor types (it needs sudo): `xcrun mcp-server status` shows headless mode and what is pending;
`sudo xcrun mcp-server allow-folder ~/gits/context-grabber` and `sudo xcrun mcp-server allow-folder ~/.treehouse` let it
serve the main checkout and every slot; `sudo xcrun mcp-server approve <id>` approves the caller, which is always
`/usr/bin/timeout` because the script puts it in front of the bridge. A project under `/private/tmp` is refused outright,
so render from a checkout, not the scratchpad.

After a successful render, `render-preview.sh` uses `simslim` when available to check the booted simulators in Xcode's
`previews` device set. It applies `simslim --set previews on <udid> --profile scripts/native/sim-profiles/slim.json
--no-reboot` where the profile still needs to be applied. The changes persist across reboots. Slimming errors are reported without changing
the renderer's result. `SIM_SLIM=0` skips the check and slimming for that run. See
[story 1967](stories/11-building-and-testing.md#user-story-1967) for the before and after measurements.

Asked for a file's later preview soon after another of its previews, Xcode can hand back the earlier preview's picture
(2026-12-14: the Gym Timer's "sets" came back as "rounds", in the gallery and from back-to-back renders). Xcode names
each snapshot for the preview it rendered (27.2: "Name - <date> at <time>"; 27.3: "name-<device>-<date>-<time>", an
apostrophe made a hyphen), so `render-preview.sh` checks a named preview's picture against the name it
asked for; on a mismatch it closes and reopens the project, which starts the file's preview session afresh, and asks
again (up to four times, about 15-20 s each), then fails naming both (story 1971). An unnamed `#Preview` can't be checked
this way.

The screens agents change most have `#Preview`s on offline fixtures that never reach the network, the Cockpit or
HealthKit (`native/App/Previews/`, Debug builds only; story 1970). Each top-level screen reads the app's model, which
starts Health, location and the Cockpit, so the previews show the parts that fill it, in `<File>+Preview.swift` beside
the view: Home's launchers and Settings' rows (`DiagnosticsView+Preview.swift`), Today's cards (`Mirror/TodayView+Preview`),
Places' day cards (`Places/PlacesView+Preview`), Larry's thread healthy and with no Cockpit (`Chat/ChatThreadView+Preview`),
the card's deal and stack drill on a made-up stack (`Card/CardView+Preview`), the Gym Timer's accessory log that can't be
read (`Gym/GymTimerView+Preview`, beside story 194's previews of each mode), Breathe's setup and
ring styles (`Breathe/BreatheView+Preview`) and the board's problem row (`Whiteboard/WhiteboardConversationStrip+Preview`);
the chat list, the decision card, the home tiles and Updates are in `Previews/AppPreviews.swift`; the chat's thread rows
are at the end of `ChatThreadRow.swift`, its message bubbles at the end of `ChatMessageBubble.swift`, and each other chat
view's previews are in its `Chat<Piece>+Preview.swift` beside it. Each screen that can
show an error has one preview that shows it on purpose, its name saying so, so a picture that looks broken is told apart
from one that is. The healthy chat previews talk to `PreviewCockpit`, a stand-in answered in-process from the fixtures
(the list and a thread's messages). The board itself, its menus and its note need a live board model and PaperKit, so
they have none. For another screen, add a `#Preview` on `PreviewFixtures` in its `+Preview` file; `just test` asks for
one when a branch changes a view (story 1969).

`just preview-gallery [folder] [filter]` renders every preview in the app in one build lane to a folder (default
`native/Build/logs/previews/gallery-<stamp>`), with `index.tsv` (each picture, its file, preview number, name and
seconds), `index.html` (every picture, named) and `contact.png` (a labelled contact sheet), and prints the folder: the
fast path for a UI review (story 1971). A preview that won't render is listed with its error and the run goes on, failing
at the end. Measured 2026-12-14 on Xcode 27.3 from a pool slot: 64 previews in 228 s (2026-12-13, Xcode 27.2: 32 in 220 s) with the app already built for previews, the first
of each file 5-20 s and the rest 3-5 s.

## Seeing an edit at once: `just hot` (stories 1905–1909, 1925, 1926)

`just hot` builds the app for the simulator, launches it and keeps it up, holding a build lane until `just hot-stop`.
Save a Swift file under `native/App`, `native/Shared`, or `ContextCore` or `WatchRelayKit` in `native/ContextCore/Sources`,
then run `just hot-wait` (30 s at most): 0, the edit is on screen; 1, it doesn't compile (file:line); 2, nothing to wait
for or out of time; 3, it needs a rebuild: `just hot-stop`, then `just hot`. Edit to screen was about 2 s against 15 s for
a build, install and launch. With the wait for the display, measured 2026-12-04 on the iPhone 17 simulator, each case in a
fresh session: edit to screen median 1.93 s (8 runs, 1.72–2.49 s). A plain edit, a ContextCore edit, an untouched App
file, two files together, an enum case added and a new generic each gave 0 with the screen already changed when the
wait returned; a compile error gave 1 with file:line; a class that grew after a warm edit gave 3, the app alive.
Changing a ContextCore function's signature and its caller together gave 1: the hot build's compiler timed out
type-checking the caller's expression. That is a reported compile error, not a reload.

The first `just hot` in a checkout, and the first after the hot build settings, Xcode, `native/project.yml` or the list of source files change, is a clean build: the
reloader finds each file's compile command in a build log, an incremental build logs only what it compiled, and Xcode
prunes its logs. That full log is kept in `native/Build/hot/commands` (owner only) beside the latest, so a second session
still reloads files its incremental build didn't touch.

`just hot-stop` works at any point, even during the build. It ends the app and puts back the normal app that was on the
simulator, keeping its data. It exits 1 and says what is left when it can't, for example when no normal app was there:
install a normal build over it, and never erase the simulator. A second `just hot` in the checkout is refused.

**It never replaces a clean build before a merge.** It is for looking: run the ladder as ever. A reload starts the screen
over (a sheet closes). What reloads and what doesn't is in the
[spec](superpowers/specs/2026-12-03-simulator-hot-reload-design.md). A class that grew is refused, and so is every edit
after it, because loading one into the running app can crash it. Edits to BugKit or Think a Card aren't picked up.

The library is [InjectionLite](https://github.com/johnno1962/InjectionLite) (MIT) with our shim (`scripts/native/hot/`),
each dependency pinned to a commit that was read before it was run; a bump is read again. simctl loads it into the app;
no project links it. The build is apart, in `native/Build/hot`, and its settings are only on `hot.py`'s command line. Its
build logs go through `xcodebuild-log.sh`, which takes the account tokens out, and only their owner can read them.

`hot.py check` refuses a build that carries the library, is linked for hot reload, or can't be read: `just testflight` and
`just ota` check the archive and then the package, `just device` checks the app before it installs it, and
`just deploy` is stopped by a build phase in `native/project.yml`, because BugKit's `deploy-all.sh` builds and installs
in one go. A failed phase is a failed build, which it never installs. That phase runs before signing.

Two checks run on real builds and are not in `just test`:

- `just hot-package-check <ipa>` (`scripts/native/test-hot-package.py`): the package as built and unpacked passes; copies
  with the hot library under another name, or a five-function library linked for hot reload, in each bundle (the app, the
  share and widget extensions, the watch app and its widgets), with a binary linked to the hot library, cut short, empty,
  unreadable, missing, with no app code or a damaged app binary each fail and name what they found. The package is never
  changed, and none is kept in the repository. 19 of 19 on build 4391's development package (2026-12-04).
- `just hot-device-check` (`scripts/native/test-hot-device-build.sh`): in a build lane and its own folder
  (`native/Build/hot-device-check`, never `native/Build`), an unsigned generic iOS device build passes the phase, the
  same build linked for hot reload fails it with `FAIL hot check` naming all five bundles, and a plain build is made
  again last. No signed device build, install, upload or TestFlight run has been made with the check.

## The board's rules as WebAssembly: `just wasm`, `just wasm-test` (story 1503)

The Cockpit's web board runs BoardCore compiled for WASI (spec
`docs/superpowers/specs/2026-11-22-board-rules-on-the-web-design.md`, which holds the interface the Cockpit codes
against). `just wasm` builds the `BoardWasm` reactor release and stripped to `native/Build/wasm/BoardWasm.wasm` and
prints its size and sha256; `just wasm-test` builds it and replays the recorded board sessions through it under node,
with the checks `BoardSessionReplayTests` makes natively, plus a board loaded whole against the same board loaded in two
halves, a hand-worked outline's rows and folds (story 1508), a hand-worked paste and drop (story 1513), a hand-worked board's Pencil and finger holds (story 1620), and a
hand-worked connector's route round a box (story 1621), a hand-worked batch of Larry's ops (story 1622), a hand-worked board's lines that look like headers (story 1267), a hand-worked board's units and rows, their edges exact (story 1263), a hand-worked fold opened over ink written under it (story 1264), a hand-worked fold erased whole (story 1265), a hand-worked Keep all and Tidy overlaps (story 1163), a hand-worked run of the board's applier (story 1164), a hand-worked zigzag and snapped stroke (story 1165), and every shared board-store golden (`Fixtures/board-store/`, cockpit-8kh) giving the answer `StoreClashGoldenTests` gives on the host. Both need a Swift toolchain with its wasm SDK (`scripts/native/build-wasm.sh` lists the settings; a box
whose `wasm-ld` needs extra libraries passes `LINUX_LIB_DIR` as for `just test-linux`). Without one, `just wasm-test`
prints `SKIP board wasm` with the reason and exits 3. Set `WASM_TEST_SKIP_OK=1` on a machine where a reported skip
should exit 0 (story 1931). Both run on Larry's Linux VM (AGENTS.md, "Which machine builds what"): push the
branch and ask Larry on the lead thread, and he posts the result. Include the bead id when asking Larry for a Linux or
wasm check: his spans for it then land in the bead's trace (stories 1927-1929, below). Neither is on a rung: a release build of the board for WASI takes minutes. Run them when a
change touches BoardCore's imports, the module's exports or the board's replay. BoardCore must keep building for
WASI: no `URLRequest` (FoundationNetworking) and no atomic file writes in it; the HTTP requests live in ContextCore.
Every target the wasm builds on FoundationEssentials alone (those that define `FOUNDATION_ESSENTIALS_ONLY`:
ChatWireKit, BoardCore, BoardWasm) keeps full Foundation out of its WASI release sources. A plain import compiles on
the Mac and Linux and broke the wasm build on main on 2026-12-09. `just test` checks this on the Mac with swiftc's
wasm32-wasi import prescan, using the release build's target defines and dependencies to evaluate `#if` branches
(`scripts/native/check-wasm-imports.py`, story 1930).

For [playback](stories/10-whiteboard-boards.md#user-story-1373), the host's `WebPlaybackTests` compare the replies
with the native timeline. `just wasm-test` exercises the playback exports through the WASI reactor.

## Larry's board changes on a copy of a board: `just board-ops`

Larry checks what a batch of his changes will do to Igor's board before he sends it, and an agent reproduces a
board-ops bug, on the Mac with no simulator, in seconds (#936, story 990). The board's own applier and planner
(`BoardOpApplier`, `BoardOps.plan`, through `BoardReplay` in ContextCore) run on a snapshot, and the
`board-ops-harness` tool draws the result:

```bash
just board-ops --board <snapshot.json> --ops <batch.json> [--ops <next.json>] [--keep id,id] [--out <prefix>]
just board-ops --board <snapshot.json> --ops <reply.json> [--tap x,y] [--keep-all -|<reply id>@<picture ms>,…]
```

- **The snapshot** is the board's strokes JSON, the body the board posts to `POST /whiteboard/strokes` or the
  Cockpit's stored copy of it (`whiteboard-strokes/<board>/<picture_id>.json`), kept texts as `kind: "text"` entries.
  It may add `rev` (the board's revision; without it the first batch's `base_rev`), `ghosts` (his text ghosts still
  showing, each an `add_text` op as he sends it) and `touched` (`[{rev, ids}]`: what Igor moved or erased since an
  older look, so a batch from that look rebases or is refused stale exactly as on the iPad).
- **A batch file** is the `ops` object of his message, the whole chat message, or a list of either. `--keep id,id`
  between them is Igor tapping Keep on those ghosts. Steps run in the order given.
- **A reply with marks** (#941): his chat message with `shapes` shows them as his ghosts, placed by the message's
  frame as the iPad places them, and tries a tap on each: the result's `taps` say which mark each chose, and
  `unreachable` (ringed in red on the picture) names a mark a tap can't reach with the mark that takes it instead.
  `--tap x,y` is a finger tap at a board point. `--keep-all -` is Igor's Keep all (#942, bead context-grabber-yqau):
  every mark showing becomes ink, each reply of two or more under the one group `reply-<id>`, which a later batch can
  move or erase by that name, and his text ghosts become kept texts, making room for what they land on (#938).
  `--keep-all <reply id>@<ms>,…` keeps them as if each reply's picture was taken at that unix ms (#894). A step file
  can also specify `{"keep_all": {"reply-id": 1763432004500}}`, with `{}` for unknown picture times. Each entry must
  give a nonempty reply ID and a signed 64-bit integer timestamp. Repeated reply IDs in the flag and invalid entries
  fail the replay.
  `covered` counts distinct things made after the corresponding picture that a reply's marks sit on. `room`
  describes the push for those collisions or for change text landing on existing ink. The saved board records the
  resulting page count and the names touched by that push for later batches.
- **Out**: `<prefix>.png` (the board after, with what each step moved in orange, drew or kept in green, erased in red
  dashes, his ghosts in purple dashes, and each step's `op_result` on top, a missing id in capitals),
  `<prefix>-before.png`, `<prefix>.result.json` (each step's `op_result` and the names it moved, erased, drew and left
  as ghosts) and `<prefix>.board.json`, the board after, to replay his next batch on. The default prefix is
  `~/tmp/agent/board-ops/replay-<time>`. Where there is no CoreGraphics (Larry's Linux box, #943), the
  pictures are `<prefix>.svg` and `<prefix>-before.svg` instead, the same marks, colours and words; the result's
  `picture` and `picture_before` name whichever was written. With no fonts there, a reply's labels are dropped, so
  its mark ids and taps after the first label are not the iPad's (the marks step's `why` says so). `just test-linux` builds the harness and replays the
  Judge batch to an SVG.
- The fixtures in `native/ContextCore/Tests/ContextCoreTests/Fixtures/board-ops/` are copies of board 13f700bf as
  the night of 2026-11-17 left it, with his batches as he sent them (#937–#939).
- **A whole recorded session** (stories 1182, 1183): `just board-ops --session <name>` replays one of the Cockpit's recorded
  board conversations (its board contract, *Recorded sessions*): each of Larry's batches on the board as it stood when it
  arrived, beside the answer the iPad sent on its next turn, and each turn's board fields as the Cockpit's hint put them;
  `mismatches` lists where today's board and the recording part. `BoardSessionReplayTests` pins all four.
- **The sessions are vendored scrubbed**, never raw (the repo is public; they are Igor's writing):
  `scripts/native/board-sessions.py vendor [--sha <cockpit sha>]` fetches them into a temporary directory outside the
  repo, turns every free text into x's and every stroke into a straight line across its box snapped to a 40-point grid, refuses a field it doesn't
  know or a word left readable, and writes `Fixtures/board-sessions/` with `SOURCE.json` naming the commit. A new
  contract version or session is a re-vendor and a review of the diff. `just test` checks the copies
  (`test-board-sessions.py`).
- **On the simulator**, the fake Cockpit plays a session back (story 1174): `POST /fake/session {"name": "<name>",
  "thread": "<key>"}`, then the board's turns on that thread get Larry's recorded replies and receipts in order
  (`test-fake-cockpit-session.py`).

What it doesn't show: the Pencil's hold (a batch always applies at once), folds (a snapshot's `folds` are left out),
connectors' routes, and anything PaperKit itself does; those are the simulator's (`WhiteboardPaperGhostsUITests`) and
the iPad's.

## What PaperKit itself does: `just native-test-contracts`

The whiteboard leans on PaperKit and PencilKit doing things their documentation doesn't promise, and 14 of its 18
platform fixes were behaviour nobody knew about until Igor's iPad showed it. `native/ContractTests` pins that
behaviour on real PaperKit: a test bundle hosted in the app, on an iPad simulator in a build lane, each test setting the
paper up as the board does (its feature set and inks, the tool picker shown) on its own window. The recipe runs without
retry. Run it after an Xcode or iOS update or a change to how the board drives PaperKit. On failure, check the test
setup and the board behaviour that depends on the contract before changing an expectation.

What it pins (iOS 27.2 simulator, 2026-11-21):

- **The tool.** A pick made in code moves the picker's `selectedToolItem` and tells its observers at once, while the
  paper's `drawingTool` stays the pen, half a second on (#1078). Setting `drawingTool` leaves the picker where it was.
  The picker offers the board's eight inks, an eraser and a lasso.
- **Setting the markup.** A set is held at once, told to the delegate at once and once, and is no undo step. A set
  built from an older markup than the one held (a sibling of it, with ink of its own, or ink taken away) is refused
  whole, and the held one's newer ink goes too: the paper falls back to what both were built from (#999, #1015). A set
  built from `paper.markup` as it is now, a markup it held before, or a new one built from nothing is held, from inside
  PaperKit's change callback too. A set that takes the selected stroke leaves its id selected.
- **Undo.** A step the board registers on PaperKit's undo manager says its own name, past the turn.
- **Ink.** Every ink reads its kind through the Objective-C `inkType` key, through a markup and the paper; an ink of a
  kind the Swift enum lacks (#1083) rides them unchanged, and a drawing holding one writes but is refused when read
  back ("from a future version").

What needs a real touch is `PaperKitTouchContractUITests` (story 1020), in the same recipe and also with no retry: a UI
test that launches a bare PaperKit paper over the app (`GRABBER_PAPER_STAGE`: the board's feature set, inks and picker
and its own touch watcher, none of its handling) and touches it with a finger, reading what PaperKit did off the stage's
state line. It pins:

- **A stroke's undo name.** The test uses a fast drag for [story 1020's plain stroke](stories/11-building-and-testing.md#user-story-1020).
  If the undo step reads *Snap to Shape*, check for a hold at the end of the drag. A one-second hold there reproduced
  that result on the iOS 27.2 simulator.
- **Cancelled against ended.** A touch called off while it is down (the stage takes its view out of the window and puts
  it back, as the system calls off a palm) reaches the watcher as cancelled, its phase cancelled, and never also as
  ended: the fold erase reads that to take no fold by its marker (#1105).
- **A finger tap's dot.** With the finger set to select, as the board sets it while marks show, a tap still leaves a
  dot, and PaperKit's own undo takes it back: what the board's tap-dot take-back rests on (#883).

The ladder runs both whenever a change drives PaperKit (the map above). What none of it sees: the Pencil, and a pick
made with a finger in the tool picker (#1078's, the iPad's).

## A worktree that keeps its build

Every recipe builds into the worktree's own `native/Build` (about 500 MB each), and each new worktree left one
behind: 24 GB across worktrees on 2026-11-09 (#803). The fix is to stop making new worktrees. The win is mainly
bounded disk and the seeded device ids; speed gains are modest. Measured on this Mac with Xcode's machine-wide caches
warm: a first build in a new slot took 39 s, a rebuild 6 s, and a returned slot re-leased for a new branch with one
file touched 7 s. [treehouse](https://github.com/kunchenguid/treehouse)
keeps a pool of eighteen (`treehouse.toml`; at most three per build lane at the M5 Pro's six, story 785) under `~/.treehouse/`, and a slot is leased, returned and leased again:

```bash
slot=$(scripts/native/lease-slot.sh native/123-my-change) || exit 1   # the slot's path; the branch is cut from origin/main
cd "$slot" && just test-sim                             # work, build, commit and push from here
treehouse return "$slot"                                # when the branch is pushed; the branch itself is kept
```

- **A lease that fails stops the lane (story 1901).** `lease-slot.sh` wraps `treehouse get --lease -b`: it retries
  every `LEASE_SLOT_POLL` seconds (30) for `LEASE_SLOT_WAIT` seconds (1800) while the pool is full (a lease that
  fails twice in a row while `treehouse status` shows a slot available fails at once with treehouse's error), and prints the
  slot's path only when it has one. With no slot, an empty answer or a path that is the main checkout, it prints
  nothing and exits non-zero, so `cd "$slot"` never lands a lane's checkout, reset or rebase in
  `~/gits/context-grabber` (twice on 2026-11-26, bead context-grabber-8w8c). As a second guard, `build-lane.sh run`
  and `host-lane.sh run` refuse to run from the main checkout while it is on a branch other than main; from main
  (the lead's `just deploy`) or from a slot they run as before.

- **The build is reused.** Returning a slot resets tracked files to main and removes untracked ones, but not ignored
  ones (`git clean -fd`, no `-x`), so `native/Build`, its Swift packages and the generated project are still there
  for the next lease, at the same path. Only files that differ between the two commits are rewritten, so Xcode
  recompiles what changed.
- **The device ids come along.** `.worktreeinclude` copies `scripts/native/phone-udid.local` and `ipad-udid.local`
  from the main checkout into the slot on each lease, and a return removes them.
- **A return discards uncommitted work** and stops what is still running in the slot. It asks first; `--force`
  doesn't. Commit and push before returning. A leased slot is never handed to anyone else and never pruned.
- **A full pool is an error, not a nineteenth worktree.** `treehouse status` shows who holds what; return one.
- **Disk is bounded at about eighteen build folders, and a build folder is not small:** 5 to 25 GB each, about 9 GB on
  average (fourteen warm slots held 129 GB on 2026-12-14), so each slot added to the pool costs about 9 GB once it has
  built, and a full warm pool about 160 GB. For a slot's build alone, delete its `native/Build` (the next build
  there is cold; also the cure for a build that fails only in one slot). `treehouse prune` lists every idle returned
  slot and `--yes` deletes them, warm builds included, so it is for reclaiming disk, not for tidying.
- **Slots share nothing.** Each has its own Swift package checkouts: one shared folder
  (`-clonedSourcePackagesDirPath`) would let a branch that moves a pin switch the checkout under another slot's
  running build, and a device build takes no `build.lock` to keep the two apart. A slot fetches them once.

## How long a change takes: `just lead-times`

`scripts/lead-times.py` (story 828) reads the last 120 merged PRs through `gh` (`--count` for more or fewer), the issues
they name, the deploys ledger and the ladder logs, and writes `data.json` and a page, `index.html`, with each stage's
minutes: asked, first commit, opened, merged, on a device. The ledger is `LEAD_TIMES_DEPLOYS` (default
`~/tmp/agent/notes/lead-times/deploys.jsonl`), the ladder logs are `*ladder*.log` in `LEAD_TIMES_LADDER_LOGS` (default
`~/tmp/agent/notes`), and the output goes to `LEAD_TIMES_OUT` (default `~/tmp/agent/notes/lead-times`), never the repo.
Only a cable or network install (`cable`, `network`) or a build TestFlight offers (`testflight_available`) counts as on
a device; an upload
(`testflight_upload`) has its own column (#1038).

The ledger is written by `scripts/native/record-deploy.sh <phone|ipad|testflight> <sha> [kind]`: `just
device` records each cable install, `just deploy` each network install, `just ota` the build it posts
(`ota_posted`, story 1511), `just testflight` its upload, and the day TestFlight offers the build
is recorded by hand with `testflight_available`. Until 2026-11-21 the recorder was a mac-driver script that was never
checked out on this Mac, so no install had been recorded.

## Where a change's test time goes: the run ledger and `just ladder-report`

After planning succeeds, a live climb writes its events to the run ledger, `LADDER_LEDGER` (default
`~/tmp/agent/notes/ladder/runs.jsonl`; `off` writes none), one JSON line each, under one run id the climb prints as
`ladder run id: …` (#1038, story 1016):

| Event | What it holds |
|---|---|
| `start` | the source sha, branch, base and fork point, the changed paths, the classes chosen by group (chat, whiteboard, places, the iPad's, the rest), the smoke sections, the iPhone and iPad simulators, the host-only and unmapped paths, and the flags |
| `lane` | the rung, the lane it got, and the seconds from asking to holding it (the lock and the other xcodebuilds) |
| `device` | the simulator a step ran on, and whether it is the phone's or the iPad's |
| `step` | the Mac build, each preview render and each step of rung 2, with seconds and exit status. A build step says whether the lane's build folder already held a build (`warm`) |
| `destination_skip` | an iPad class that skipped on the iPad (#1037) |
| `rung` | each rung's seconds, its wait and its status, or that it was skipped |
| `finish` | `pass`, `fail`, `unavailable` (exit 75), `timeout` or `interrupted`, with the rung it first stopped on. A climb with a start and no finish (a crash, a reboot) is the report's `censored` |

The UI test timing lines (`ui-timings.jsonl`) carry the climb's run id, so a case retried by xcodebuild joins its climb.
`just ladder-report` (`scripts/native/ladder-report.py`) reads the ledger, the older climbs' logs (`*ladder*.log` in
`~/tmp/agent/notes`; a log naming a run id the ledger has is counted once), every slot's timing lines and the deploys
ledger, and prints each climb (its area, attempt, outcome and first failure, queue and execution seconds, cases
retried, coverage skipped, warm or cold build, and when it first reached a device, or that none is known, or that it was
only uploaded), then by area the climbs, median and p90 queue and execution, first-pass failures, skipped coverage, the
share with a known delivery, and the rank, which is climbs times avoidable lane minutes. Total lane time includes
rungs 1.5, 1.7 and 2. Avoidable lane minutes include queue time, retried cases, simulator execution on failed, timed-out
or interrupted attempts, and time spent on previews when the climb stopped on rung 1.7.
A climb that failed on cases that passed only on their retry and
nothing else is `flaky`: a failed attempt, its flakes and quarantined cases named (story 1017). Retries and flakes
are read from each logged run's states, not the lines' old `retry` flag, which also marked a repeat asked for. A climb that could not run (a locked screen, interrupted, never
finished) is counted apart and does not use up an attempt. A climb whose `start` line is missing (dropped, or interleaved away by another lane's
append) is still listed, under area `unknown` and marked `(no start line)`. The timing lines no climb claims are summed by class, which is where the flakes'
minutes show, with each class's passes only on retry apart from its repeats. `--sample N` takes the latest N climbs; `--json` writes it all. `scripts/native/test-ladder-report.sh`
pins it on a fixture with a retry, a flaky climb and a quarantined flake, a wrong-device skip, a missing deploy, an
upload alone, a censored climb, a failure on the rerun after a locked screen, and a climb with no start line.

## A bead's steps in the trace viewer: `scripts/native/span.py` (stories 1927-1929, 1947-1963)

With a bead and a collector, a lane's steps go to the trace viewer as spans, one trace per bead (spec `docs/superpowers/specs/2026-12-04-pipeline-spans-design.md`). Without either, everything runs as
before and nothing is sent. The bead is `BEAD`, else found (story 1948, `span.py bead`): the bead the branch name ends
with when `bd show` knows it, else the first one the branch's latest pipeline run's intent names; never on main. The
lanes look it up when `BEAD` is unset, so nobody has to export it: from 2026-12-10 10:41 to 12-13 nothing reached the
store because it was only ever set by hand and the lanes stopped setting it. The collector's base address is the
first line of the gitignored `scripts/native/pipeline-spans.local` (the main checkout's copy serves every pool slot and,
through the daemon's database, the pipeline's own checkouts, story 1949; `PIPELINE_TRACES` overrides it, empty for off).

- The trace id is the SHA-256 of the bead id (no newline), hex, first 32; the bead's top span id the SHA-256 of
  `<bead>:root`, first 16. A span with no `SPAN_PARENT` hangs under the top span, so another machine (Larry's Linux
  and wasm checks) joins the trace knowing only the bead. A wrapped command runs with `SPAN_PARENT` set to its span.
- Services by kind (story 1958), so Jaeger colours them apart: `pipeline` (the PR, run, steps, rounds), `codex` and
  `claude` (agent calls, model calls, commands), `check` (`just test`, each check, lanes, xcodebuilds), `wait` (gates,
  the merge wait, `queue: host slot` and `queue: build lane` before a job that waited, story 1960), `idle` (the Mac
  asleep from `pmset -g log`, or an agent silent a minute or more, story 1961) and `device` (installs).
- Sent without changing anything: `just test`'s checks (`just test`, story 1966), each host slot's job (named for what it ran, story 1960) and
  build lane's (`build lane: <what it ran>`), every `xcodebuild-log.sh` run (`xcodebuild <name>`, with its simulator), `just test-sim`
  (`sim-test`), `just pre-merge`, `just deploy`, `just ota`, and each install `record-deploy.sh` records (`install`,
  with device, kind and commit).
- By the worker, by hand: `span.py start <bead>` at the start and `span.py finish <bead> [exit]` at the end (the top
  span); `span.py "$BEAD" merge -- gh pr merge …`; a review round after the fact with
  `span.py mark <bead> review-round --start <unix ms> --exit <code> round=<n>`. `SPAN_ATTEMPT` sets the attempt.
- Attributes: bead, step, lane, host, exit_code, attempt, and simulator, device, kind or sha where known; never
  command lines, prompts, diffs or file contents. A span waits at most 2 s on the collector and never changes the exit code.
- The pipeline run, after the fact (story 1947, `scripts/native/pipeline-report.py`): `just pre-merge` starts it in the
  background with `--wait`; once the branch's no-mistakes run ends (at most an hour), it reads
  `~/.no-mistakes/state.sqlite` read only and sends the run, each step, each round, each agent turn, the part of a step
  before its first turn (the test step's is `just test`), each parked spell (a round's end to the next round's start or
  the step's end: waiting on a decision; not before a round the gate reran from the step's start) and the merge moment,
  under the bead's top span (sent once per bead); their names are below. The CI step runs from checks passing to the
  merge. A run not ended within the hour is not sent; the next report's sweep sends it once it ends. A branch with
  no bead is reported in a trace named "<repo>:<branch>". Story 1978 (bead context-grabber-r7pk): the waiting report
  moves to the main checkout and its own session, since `treehouse return` stops every process whose folder is in
  the slot (that stopped every after-merge report until 2026-12-14); each report then sweeps every repo's runs that
  ended in the last `SPAN_SWEEP_DAYS` (2) and were not yet sent, oldest first, each run claimed under a lock so two
  reports send it once, and the bead's top span sent with its branch's newest run once that run completed or its PR is merged or closed (bead context-grabber-iccs: a run cancelled or failed before its rerun no longer takes it), ending where that run ends (`pipeline-report.py --sweep` alone). Every report logs to `~/tmp/agent/spans/report.log` (`SPAN_REPORT_LOG`):
  its start (pid, group, folder), each run state the wait saw, each run sent (span count, trace) or why not, a failed
  send's error, a stop by signal; read it first when a merged PR has no trace. A run is reported once
  (`~/tmp/agent/spans/reported3-<run>`); `pipeline-report.py --run <run id>` reports an old one (a backfill).
- [On my devices](superpowers/specs/2026-12-14-on-my-devices-design.md) (stories 1983, 1984,
  `scripts/native/devices-page.py`): what is installed on each device per app, from the deploys ledger, the attempts
  log, the over-the-air upload log and `device-build-check.py`; `devices.html` and `devices.json` (a Cockpit tile's
  headline) are built into the week's folder by `pipeline-week.py` and published with it. A ledger row whose commit
  the app's checkout doesn't have is left out (`left_out_unknown_commits`). The week page's "Median merge to phone"
  tile links to it.
- The [pipeline week](superpowers/specs/2026-12-13-pipeline-week-design.md) (stories 1964, 1965) is next in that same
  background job: once the run is sent, the reporter itself runs the main checkout's `pipeline-week.py --publish`
  (`--week`), its output in the report log, and it rebuilds the page and JSON and attempts to publish both.
  Run `just pipeline-week` to rebuild by hand or `just pipeline-week --publish` to also copy them to the Cockpit.
  See the [script's usage](../scripts/native/pipeline-week.py) for paths and overrides.
- Installs (stories 1950, 1962, 1980-1982): each attempt is its own trace in the `device` service, keyed by app,
  device, full commit and start (`span.py installed <device> <kind> <sha> [start= end= build_start= build_end=
  install_end= reported_at= outcome= error= launch= reported=]`): "phone Grabber a85d6ae3 · #1799 · 10m after merge",
  or FAILED / UNCONFIRMED / MISMATCH / "offered" / OFFER FAILED first. Rows: one per PR merged since that device's
  previous install in the ledger (never an `ota_posted` offer), "#1799 · merged 10m before", linked to the PR's run
  span; then `build`, `install` and "app reported … (MATCH)" from `just deploy`'s timed output and its check. Tags:
  app, device, sha (40), sha_short (9), version, build, kind (install/offer), install_kind, outcome, error.type,
  launch, merge_to_device_s, max_merge_to_device_s. `just deploy` sends its trace once the session check ends (a
  failed deploy-all too, error from its exit: 78 no-account, 79 locked, 80 mac-locked, or the build); `just ota`
  sends an "OFFER FAILED" trace when it stops after choosing a commit. Every `just deploy` attempt is a line in
  `~/tmp/agent/notes/lead-times/deploy-attempts.jsonl` (`DEPLOY_ATTEMPTS`): device, outcome, error, launch, the
  check's line and the log pull's error. A commit the repo doesn't have is never sent. The merge moment carries
  `sha`, `sha_short` and `installs` (the device search for its PR). Bookmarks: `/search?service=device&lookback=7d&tags=%7B%22pr%22%3A%22<n>%22%2C%22kind%22%3A%22install%22%7D`
  (is #n on a device), `…%7B%22device%22%3A%22ipad%22%2C%22kind%22%3A%22install%22%7D` (what went on the iPad),
  `…%7B%22error%22%3A%22true%22%7D` (failed), `…%7B%22outcome%22%3A%22unconfirmed%22%7D`.
- Under 5 s is not a row (story 1966): a passed span under 5 s is a `short_children` count on its parent, live
  (`SPAN_SHORT_MS`, 5000; `SPAN_KEEP_SHORT=1` keeps them) and in the report, where short neighbours lasting 5 s together
  are one "N quick steps" span. `host-checks.sh` traces each check and runs it with `SPAN_CHILDREN_OFF=1`, so its
  fixtures' lanes and deploys send nothing. Outside the gate, with a bead found, `test-select.py` (the `just test`
  recipe) opens one "just test" span before swift-format and SwiftLint, so the lint and every host check, `--full`
  too, nest under it (bead context-grabber-n0rd); `host-checks.sh` opens one itself only when run on its own.
- In the gate's checkout, `span.py parent [command]` gives the report's span id for the step running now (story 1960),
  so the lanes and `just test`'s checks the gate runs (the lint among them: `test-select.py` names that span for all of
  them) nest under the report's "just test: N checks" as they run; once a
  round or agent turn of the step has finished, checks a later `just test` runs nest under the step instead.
- The names say what each part was (stories 1952-1963). The run's name is its verdict: "#1779 say the card stack drill
  aloud · 3h33 = 32m work + 1h54 merge wait + 56m idle + 10m gates"; the top span "#1779 <title>". Rounds: "round 2:
  fix 5, 9 open"; gates: "gate: fix 5 of 7 (agent)", "gate: declined 8, go on"; CI: "merge wait 1h54 (18m at gate)";
  agent calls: "codex review: 7 findings", "codex failed 13m → claude" (a covered fallback is not an error). Inside a
  call, from `~/.codex/sessions` and `~/.claude/projects`: one `chat <model> #n` per model call with its `gen_ai.usage.*`
  tokens, and one `execute_tool <tool>: <program>` per command with its exit code (red only when non-zero); idle
  stretches are "Mac asleep 42m (lid closed)" or "codex silent 9m". Every span has `kind` and its pipeline `step`, beside
  `cicd.*`, `gen_ai.*`, `wait.*` and `idle.cause`. `pipeline-report.py --all [--days N]` backfills every repo's ended
  runs once (`reported3-<run>`; a run the first, unversioned report sent is skipped).
- To look: the trace viewer is Jaeger on Larry's VM, at https://c-5004.squeaker-teeth.ts.net:8686/trace/<trace id>
  (no `/jaeger/` prefix; its search page lists service `pipeline`). `printf %s <bead> | shasum -a 256 | cut -c1-32`
  gives the id. The API is `/api/v3/traces/<trace id>` there. Larry's deep links: a bead's traces at
  `https://c-5004.squeaker-teeth.ts.net:8686/search?service=pipeline&tags=%7B%22bead%22%3A%22<bead>%22%7D&lookback=7d`,
  a PR's with `pr=<number>` in the search page's Tags. Tags: bead, pr, branch, step, round, attempt, active_ms,
  parked_ms, model, input_tokens, output_tokens. Long waits: `/search?service=wait&lookback=7d&minDuration=30m`; the Mac
  asleep and silent agents: `/search?service=idle&lookback=7d&minDuration=5m`; one repo:
  `/search?service=pipeline&lookback=7d&tags=%7B%22repo%22%3A%22bug-kit%22%7D`.

## Walking the store: `just walk` (story 1628)

The walk-the-store skill's Mac half. `just walk [OUT]` runs each rung once: the lint, ContextCore's `swift test` (a red
case gets one serial retry), each script check a story names, the Mac build, and the simulator rung with every UI class
(`test-ladder --all --rung 2` with `LADDER_KEEP_GOING=1`, so a red class doesn't stop the rest); the rung gets 240 minutes, `LADDER_SIM_MINUTES`, since every class takes longer than the usual 60. The whiteboard and
chat suite scripts aren't run a second time: each reads as the simulator rung's whiteboard or chat classes step, and
neither counts toward `just test`. It writes
`OUT/checks.json` and runs the skill's `walk.py judge` (set `WALK_PY` if the skill isn't installed). Refs only the Linux
VM runs (wasm, the Linux rung, board-ops, node and web checks) and recipes that aren't checks (installs, uploads, bug
filing) are written skipped with the reason. A named class, test, recipe or script missing from the tree is red. The
newest walk accepted by the judge is `~/tmp/agent/walks/context-grabber/latest`, the next walk's `--previous`.
Reusing that walk's output directory writes the new report to a sibling directory named in the walk's output.
The phone's steps run on `SIM`, the iPhone 17 unless it is set, and the iPad's on `WHITEBOARD_SIM`. A simulator
rung stopped at its time limit is a killed stage in `checks.json`'s `stages`. Completed results and recorded skips
keep their outcomes, unfinished checks read killed, the walk exits 2 and `latest` stays on the walk before it.
A completed rung that ran none of a class's cases reports a skip with its reason. File reds with
`walk.py file-reds OUT/walk.json --apply --parent <bead>`; a first walk files nothing (its reds are the baseline).

## Every UI test, once a day: `just nightly-ladder` (story 1626)

A change runs only the UI test classes its files touch, so a class no recent change picked can go untested for days.
`scripts/native/nightly-ladder.sh` climbs the whole ladder with `--all`, every class step even after one fails (story 1628), on a fresh copy of `origin/main` (a detached
worktree in `~/tmp/agent/nightly/checkout`) once a day, and only when the Mac is idle: it starts between 1:00 and 6:00
in the morning, on AC power, under 30% CPU over a minute, with no build lane held. A locked screen is fine; the wrapper skips only the
tests that open the mic. Each day's run is `~/tmp/agent/nightly/<date>.log`, and a failed one leaves its failures in
`<date>.fail` beside it; a checkout that can't reach `origin/main` writes its reason there and the next check
retries. `just nightly-ladder --dry-run` says whether it would start now and why not.
`just nightly-install` schedules the check every half hour as a LaunchAgent, which is installed by hand once from the
primary checkout (it refuses a worktree, such as a pool slot, that another branch or a prune would take away);
`just nightly-uninstall` removes it. `NIGHTLY_WINDOW` and `NIGHTLY_CPU_MAX` change the window and the ceiling.

## The phone

How a build gets to a device at all, the cable and network install, the over-the-air `just ota` and its watcher,
signing and adding a device, is [DEPLOYING.md](DEPLOYING.md).

`just device` builds, installs and launches; `just pull-logs` brings back the session logs, reports and
crashes. What only the phone can show: HealthKit and CoreLocation (and CoreLocation's silence while the phone is
still), the audio session — the Gym Timer's ducking window, a podcast resuming, echo cancellation on a call, the
keepalive with the screen locked — the Live Activity and the widgets, Shortcuts and Siri, the Cockpit page over the
tailnet, and everything visual on an OLED.

**Log before theorizing.** When a phone symptom is unexplained, the first change is a log line, not a fix. Every
session log and report carries the build it came from. [DEBUGGING.md](DEBUGGING.md) says what each holds and how to
get it.

## TestFlight: `just testflight`

The cable install stays the everyday path. `just testflight` is the lane beside it, for a build that has to reach the
phone or the iPad without the cable ([spec](superpowers/specs/2026-11-20-testflight-lane-design.md), stories
1011–1013, #1012). From a clean checkout of the commit to ship, it archives the app in Release with the same build
stamps as the device build (the commit, the branch, BugKit's commit), signs the package for App Store distribution,
and uploads it with an App Store Connect API key. The version is the
project's (2.0.0); the build number is `git rev-list --count HEAD`, so it grows with main and points back to its
commit (`--build-number <n>` or `BUILD_NUMBER` overrides it; App Store Connect refuses a number it has seen). Uncommitted
changes stop it before building (`--allow-dirty` overrides, and the BugKit commit then says `-dirty`). It takes the
Mac's one signing lock and BugKit's screen-lock guard, as `native-build-device` does. The archive and the package
stay under `native/Build/Archives` and `native/Build/Export`, named by version, build number and commit; the logs are
`native/Build/logs/testflight-{archive,export}.log`.

- `just testflight --export-only`: the archive and the signed package, no upload, and no key needed (one that is set up
  provisions instead of Xcode's Apple ID; [DEPLOYING.md](DEPLOYING.md), Signing). It is how a Release-only
  compile failure or a distribution-signing problem shows up before the day it matters.
- `just testflight --dry-run`: checks the key and the checkout and prints the plan. The host rung runs
  `scripts/native/test-testflight.sh` against it: each refusal above, the plan, that the key's values are never
  printed, and that macOS's `/bin/bash` 3.2 loads the key from the local file.

**The key** comes from the environment, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_PATH` (the `.p8` file), else from
the same three as `KEY=value` lines in `scripts/native/testflight.local`, which git ignores. The repository is public:
none of the three is committed, and the lane refuses a key file inside the checkout. A pool slot or other worktree
falls back to the main checkout's file. Without them, the upload stops before building and names what is missing.

**Once, by Igor:**

1. [App Store Connect](https://appstoreconnect.apple.com) → Apps → + → New App: iOS, bundle id
   `com.idvorkin.grabbernative` (registered already by the development builds), any name and SKU. The widgets
   (`.widgets`) and the share extension (`.share`) need no app records of their own.
2. Users and Access → Integrations → App Store Connect API → Team Keys → +: a key with the App Manager role. Download
   the `.p8` (it downloads once) to somewhere outside the repository, such as `~/.appstoreconnect/private_keys/`, and
   note its key id and the issuer id shown above the list.
3. Put the three values in your shell's environment or in `scripts/native/testflight.local`.
4. TestFlight → Internal Testing → +: a group with yourself in it, so every processed build is offered to the phone.
5. Archive and export provision with the key when it is set up, else with Xcode's signed-in account (Settings →
   Accounts), as the device build does ([DEPLOYING.md](DEPLOYING.md), Signing); the first export lets Xcode create the
   team's cloud-managed Apple Distribution certificate and the App Store profiles.

**What a TestFlight build gives up:**

- **`just pull-logs` can't read it.** A distribution-signed app's container is closed to `devicectl`, so its session
  logs, reports and crash files stay on the phone. Use the cable install to debug.
- **Reports and crashes go through BugKit's iCloud delivery, to the production database.** The Mac's listener reads
  the development one, so until BugKit's report schema is deployed to production and the Mac has a production reader
  (BugKit's `docs/integration.md`, "Mac reader and listener"), a TestFlight build's shake reports and crashes do not
  reach `~/tmp/agent/bugs/inbox.jsonl`.
- **Apple's processing takes 5–30 minutes** after the upload before TestFlight offers the build.
- **`#if DEBUG` code is absent.** Checked 2026-11-20 for #1012: the only such code is the Cockpit page's Safari Web
  Inspector (`isInspectable`), a development aid. The launch hooks are read from the launch environment, which a
  TestFlight install never sets; BugKit and ThinkACard have no debug-only code. A new `#if DEBUG` must be something
  the app can do without.
- **It is optimized.** Code that only works unoptimized (a timing that depended on it) shows up here first;
  `--export-only` is the cheap way to look.
