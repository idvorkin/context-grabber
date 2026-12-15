# The mirror: today and the week

Seeing who I have actually been being — today at a glance, the week on a tap — without flinching and without judging.

Part of the [user stories](README.md); persona and format are described there.

---

### User Story 001:

- **Summary:** Open the app and see where I am, my tally, and a way to reflect — before any tab tap
- **Status:** implemented in [54861c5](https://github.com/idvorkin/context-grabber/commit/54861c5), [ac11088](https://github.com/idvorkin/context-grabber/commit/ac11088), [fb33625](https://github.com/idvorkin/context-grabber/commit/fb33625); verified by `App.test.tsx`, `StylizedMap.test.tsx` and on the phone (daily use). The "day in a sentence" headline and the Fresh / Stale chip from the tabbed-app spec are not built; native app: not yet — Today has no map, tally or Reflect row (context-grabber-3ss.19).

#### Use Case:
- **As** someone opening the phone at the end of the day
- **I want to** land on a Today screen with today's map, my tally and the Reflect buttons
- **so that** the answer to "where am I, what did I do" is on the first screen, not behind a tab

#### Acceptance Criteria:
- **Scenario:** Opening the app after a day out
- **Given:** the app has grabbed at least once
- **When:** I open it
- **Then:** the Today tab shows a map of today's places and path with a "You" pin, the tally with +1 and reset, the Reflect row with today's counts, and the grab timestamp; the gear opens Settings

---

### User Story 002:

- **Summary:** Glance the body in one scroll, grouped the way Larry reads it
- **Status:** implemented in [cb58e1e](https://github.com/idvorkin/context-grabber/commit/cb58e1e), [11a9c11](https://github.com/idvorkin/context-grabber/commit/11a9c11), [54861c5](https://github.com/idvorkin/context-grabber/commit/54861c5); verified by `App.test.tsx` and on the phone (daily use). Supersedes DB-1 in `docs/user-needs.md`; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), verified by `just native-test` (`MirrorTextTests`) and a simulator screenshot; the week strip's gym-day dots not yet (context-grabber-3ss.20); the phone still to be checked by Igor.

#### Use Case:
- **As** someone checking in before bed
- **I want to** see Movement, Exercise, Heart Rate, HRV, Sleep, Meditation and Weight as cards with today's value and a range under each
- **so that** I know where I stand in two seconds without doing arithmetic

#### Acceptance Criteria:
- **Scenario:** Reading the Body tab
- **Given:** a grab has completed
- **When:** I open the Body tab
- **Then:** a week strip runs across the top with a dot on gym days, and the cards show each metric's value with its sublabel ("today", "latest", "last night"); a metric with no data reads "—" dimmed, never an error

---

### User Story 003:

- **Summary:** Tap any metric for its last seven days
- **Status:** implemented in [ad6c48c](https://github.com/idvorkin/context-grabber/commit/ad6c48c), [7363b9e](https://github.com/idvorkin/context-grabber/commit/7363b9e); verified by `weekly.test.ts` and on the phone (daily use). Supersedes DB-2; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), verified by `just native-test` (`WeeklyTests`) and a simulator screenshot; the phone still to be checked by Igor.

#### Use Case:
- **As** someone who noticed a low number
- **I want to** tap the card and see the week as a chart with a daily breakdown
- **so that** I can tell a one-off from a pattern

#### Acceptance Criteria:
- **Scenario:** Drilling into a metric
- **Given:** the Body tab is showing cards
- **When:** I tap Meditation
- **Then:** a sheet slides up with the metric's name, today's value, a seven-bar chart with today highlighted, an "Avg … /day" line, and seven daily rows newest first; the whole sheet scrolls as one and the handle or ✕ dismisses it

---

### User Story 004:

- **Summary:** See a metric's range, not just its average
- **Status:** implemented in [2f8aaa2](https://github.com/idvorkin/context-grabber/commit/2f8aaa2), [ae0c1d0](https://github.com/idvorkin/context-grabber/commit/ae0c1d0), [6d9b60b](https://github.com/idvorkin/context-grabber/commit/6d9b60b); verified by `stats.test.ts` and on the phone; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), verified by `just native-test` (`StatsTests`) and a simulator screenshot; the phone still to be checked by Igor.
- **Issues:** [#10](https://github.com/idvorkin/context-grabber/issues/10), [#30](https://github.com/idvorkin/context-grabber/issues/30)

#### Use Case:
- **As** an engineer who distrusts averages
- **I want to** see each card's week as a box plot with the endpoints written on the tile
- **so that** a wide week and a narrow week look different at a glance

#### Acceptance Criteria:
- **Scenario:** Reading a card's range
- **Given:** seven days of data for a metric
- **When:** I look at its card
- **Then:** a horizontal box plot shows p5 / p25 / p50 / p75 / p95 with the min and max as small numbers in the corners, and the Movement card stacks three mini plots (steps, distance, energy)

---

### User Story 005:

- **Summary:** Movement is one card, not three
- **Status:** implemented in [955611a](https://github.com/idvorkin/context-grabber/commit/955611a), [6d9b60b](https://github.com/idvorkin/context-grabber/commit/6d9b60b); verified by `weekly.test.ts` and on the phone; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), verified by `just native-test` (`testMovementOverlay`) and the simulator; the phone still to be checked by Igor.

#### Use Case:
- **As** someone asking "did I move today?"
- **I want to** see steps big with distance and energy underneath, and one chart with all three
- **so that** I answer one question instead of three, and can see the day I ran rather than walked

#### Acceptance Criteria:
- **Scenario:** Opening Movement
- **Given:** steps, walking distance and active energy for the week
- **When:** I tap the Movement card
- **Then:** the sheet shows three normalized lines on one chart with a legend giving each series' weekly max, and daily rows carrying all three absolute values; the export still carries the three fields separately

---

### User Story 006:

- **Summary:** Sleep is counted noon to noon and per source, so a Watch and a phone don't double the night
- **Status:** implemented in [14e81d0](https://github.com/idvorkin/context-grabber/commit/14e81d0), [7d2c9c9](https://github.com/idvorkin/context-grabber/commit/7d2c9c9), [2f8aaa2](https://github.com/idvorkin/context-grabber/commit/2f8aaa2), [7363b9e](https://github.com/idvorkin/context-grabber/commit/7363b9e); verified by `sleep.test.ts`, `health.test.ts`, `weekly.test.ts` and on the phone (issue reports from real nights); native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), verified by `just native-test` (`SleepTests`, `MirrorFixtureTests` with two sources) and a simulator screenshot; sources keep their Health names; the phone still to be checked by Igor.
- **Issues:** [#11](https://github.com/idvorkin/context-grabber/issues/11), [#6](https://github.com/idvorkin/context-grabber/issues/6)

#### Use Case:
- **As** someone whose Watch and phone both log sleep
- **I want to** see last night attributed to the day I went to bed, with a tab per source and an All view that merges overlaps
- **so that** a 7-hour night never reads as 14, and I can compare what each device saw

#### Acceptance Criteria:
- **Scenario:** Two sources logged the same night
- **Given:** Apple Watch and a second source both reported 11pm–6am
- **When:** I open the Sleep sheet
- **Then:** the source with the richest stage data is selected by default, "All" shows the merged night once (about 7 h), switching tabs re-renders the chart, average, stages and daily rows, and a sample before noon counts toward the previous night

---

### User Story 007:

- **Summary:** See how I slept, not only how long: stages, debt against a target, and bedtime consistency
- **Issues:** [#307](https://github.com/idvorkin/context-grabber/issues/307), [#306](https://github.com/idvorkin/context-grabber/issues/306), [#308](https://github.com/idvorkin/context-grabber/issues/308)
- **Status:** implemented in [18ed07b](https://github.com/idvorkin/context-grabber/commit/18ed07b); verified by `sleep.test.ts` and on the phone; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), verified by `just native-test` (`testSleepDebt`, `testConsistencyWrapsAroundMidnight`) and a simulator screenshot; the phone still to be checked by Igor; 7 h by default and changed on the Sleep sheet (#301): [d9c4d0d](https://github.com/idvorkin/context-grabber/commit/d9c4d0d), host-checked only (lint); the simulator and the phone in the next build turn; bedtime on top, the gap the time in bed (#307, #306): [0b73d30](https://github.com/idvorkin/context-grabber/commit/0b73d30), verified by `just native-test` (`testClockNightsPutBedtimeAboveWake`); the simulator and the phone in the next build turn; a tapped night's bed and wake (#308): [45c9026](https://github.com/idvorkin/context-grabber/commit/45c9026), verified by `just native-test` (`testBedAndWake`); the simulator and the phone in the next build turn

#### Use Case:
- **As** someone trying to keep a steady bedtime
- **I want to** see each night's Core / Deep / REM / Awake stack, a running sleep debt against my target, and a bedtime-and-wake line over the week
- **so that** a drifting schedule is visible before it becomes a bad week

#### Acceptance Criteria:
- **Scenario:** Reading the week's sleep
- **Given:** the sleep target is 7 h (the default)
- **and Given:** four nights were short
- **When:** I open the Sleep sheet
- **Then:** the bars are stacked by stage with totals under them, a "Sleep debt" line sums the shortfalls (oversleeping earns nothing back), a two-line chart shows bedtime and wake with "±" minutes under it, and each daily row carries a thin stage strip from bedtime to wake

- **Scenario:** Reading bedtime and wake as one night
- **Given:** I went to bed at 11pm and woke at 7am, and the next night 1am to 6am
- **When:** I look at the bedtime-and-wake chart
- **Then:** bedtime is the top line and wake the bottom one, the hours run down the side in even steps, and the first night's gap is wider than the second's

- **Scenario:** One night's times from its dots
- **Given:** the bedtime-and-wake chart shows Sunday, bed at 11pm and wake at 7am
- **When:** I tap Sunday's dots
- **Then:** under the chart it reads "Sun, Mar 15 · bed 11pm · wake 7am", Sunday is marked, and a second tap clears it

- **Scenario:** Changing the target where the debt is
- **Given:** the Sleep sheet is open with a target of 7 h
- **When:** I step the target under the sleep-debt line up to 8 h
- **Then:** it reads 8 h, the debt line counts against 8 h at once, and the next launch still has 8 h

---

### User Story 008:

- **Summary:** Zoom into one night
- **Status:** implemented in [7363b9e](https://github.com/idvorkin/context-grabber/commit/7363b9e); verified on the phone; native app: [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213) (tap a bar or a row), built and drawn on the simulator; the phone still to be checked by Igor.

#### Use Case:
- **As** someone who woke up rough
- **I want to** tap that night's bar and see its stages laid out large with the hours underneath
- **so that** I can see when the night broke, not just that it was short

#### Acceptance Criteria:
- **Scenario:** Inspecting a night
- **Given:** the Sleep sheet is open
- **When:** I tap Tuesday's bar
- **Then:** a card appears under the chart with the date, total and bedtime → wake, a large stage strip with hour labels, and that night's stage percentages; tapping the bar again closes it, tapping another night switches it, and a night with no data says so inside the card

---

### User Story 009:

- **Summary:** The sleep view never contradicts itself
- **Status:** implemented in [20245f9](https://github.com/idvorkin/context-grabber/commit/20245f9), [2897738](https://github.com/idvorkin/context-grabber/commit/2897738), [4c4ae84](https://github.com/idvorkin/context-grabber/commit/4c4ae84); verified by `sleep.test.ts` and on the phone (Igor's own nights, issue closed); native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), verified by `just native-test` (`testOnset`, `testTrackingGap`, `testMainSessionIgnoresNoise`, `MirrorTextTests`); the phone still to be checked by Igor.
- **Issues:** [#28](https://github.com/idvorkin/context-grabber/issues/28)

#### Use Case:
- **As** someone who caught the app claiming a 10.4 h average over 7 h bars
- **I want to** see a header in local short times, an average that equals the bars I am looking at, and the difference between time the tracker missed and time I lay awake
- **so that** I can trust the panel enough to act on it

#### Acceptance Criteria:
- **Scenario:** A noisy night with a stray afternoon sample
- **Given:** the Watch logged a bed-like blip at 3 pm and the real night 10:30 pm–5:19 am
- **When:** I open the Sleep sheet on that source
- **Then:** the header reads "10:30pm – 5:19am", the Avg equals the mean of the visible bars, the blip is excluded from bedtime and totals, an "onset Xm" tag shows pre-sleep awake time of ten minutes or more, and a "⚠ gap" tag appears only for truly untracked time

---

### User Story 010:

- **Summary:** Exercise shows the workouts themselves, by type, with the day's timeline
- **Status:** implemented in [238cd20](https://github.com/idvorkin/context-grabber/commit/238cd20), [b3f5146](https://github.com/idvorkin/context-grabber/commit/b3f5146), [a459445](https://github.com/idvorkin/context-grabber/commit/a459445), [03348f8](https://github.com/idvorkin/context-grabber/commit/03348f8); verified by `activity.test.ts`, `health.test.ts` and on the phone; native app: partly — the Exercise sheet lists each day's workouts ([cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213)); the activity timeline not yet (context-grabber-3ss.20).
- **Issues:** [#7](https://github.com/idvorkin/context-grabber/issues/7)

#### Use Case:
- **As** someone who did kettlebells in the morning and walked in the evening
- **I want to** see the day's workouts listed by type with duration, energy and distance, and a timeline of when the day was active
- **so that** "35 exercise minutes" turns back into what actually happened

#### Acceptance Criteria:
- **Scenario:** Reviewing a training day
- **Given:** HealthKit holds a Kettlebell workout and a Walk for today
- **When:** I tap the Exercise card
- **Then:** the sheet lists both workouts with their type, minutes, kcal and km, the selected day's total minutes is shown, and the activity timeline's bars are tappable by day

---

### User Story 011:

- **Summary:** Tap a workout and see the sets it contained, inferred from the heart rate alone
- **Status:** implemented in [a85c07e](https://github.com/idvorkin/context-grabber/commit/a85c07e), [f3d3ee9](https://github.com/idvorkin/context-grabber/commit/f3d3ee9), [bf819a0](https://github.com/idvorkin/context-grabber/commit/bf819a0), [dfb8217](https://github.com/idvorkin/context-grabber/commit/dfb8217), [c7fc808](https://github.com/idvorkin/context-grabber/commit/c7fc808); verified by `workoutAnalysis.test.ts` against the real two-day HR fixture (Igor's 10× swings recovered exactly) and on the phone. Phase 3 of the parent issue — handing the sets to Larry automatically — is not built; native app: not yet (context-grabber-3ss.20).
- **Issues:** [#34](https://github.com/idvorkin/context-grabber/issues/34), [#35](https://github.com/idvorkin/context-grabber/issues/35)

#### Use Case:
- **As** someone who never logs sets by hand
- **I want to** tap a workout and see the working sets, rests, rep estimates and a plain-language narrative
- **so that** a Kettlebility class is inspectable in two taps and obviously-wrong inferences are obvious before Larry sees them

#### Acceptance Criteria:
- **Scenario:** Opening yesterday's class
- **Given:** the workout has heart-rate samples
- **When:** I tap it in the Exercise sheet
- **Then:** within about a second the analysis screen shows the HR trace with set bands, one row per set with its time since start, rest before it, duration, peak and average HR, recovery floor, a rep estimate and a confidence dot, an inline sparkline per set, a narrative paragraph, and a Share JSON action; a workout with no HR says set inference is unavailable instead of erroring

---

### User Story 012:

- **Summary:** Heart rate by the hour, resting rate alongside, and the raw samples when I want them
- **Status:** implemented in [ffa18a7](https://github.com/idvorkin/context-grabber/commit/ffa18a7), [03e40a5](https://github.com/idvorkin/context-grabber/commit/03e40a5), [66c3a0f](https://github.com/idvorkin/context-grabber/commit/66c3a0f); verified by `stats.test.ts` and on the phone; native app: partly — resting heart rate in the Heart Rate sheet ([cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213)); hourly box plots and the raw HR export not yet (context-grabber-3ss.20).

#### Use Case:
- **As** someone wondering whether the afternoon spike was the gym or the meeting
- **I want to** see heart rate as hourly box plots with resting HR in the same sheet, and export the raw samples for a day or a week
- **so that** the day's shape is readable and the raw data is one tap away for a deeper look

#### Acceptance Criteria:
- **Scenario:** Reading a day's heart rate
- **Given:** a day of samples
- **When:** I open the Heart Rate sheet
- **Then:** hourly ranges render as box plots, resting heart rate is shown in the sheet rather than as its own card, and a 1d / 2d / 7d export shares the raw HR and workout samples as JSON

---

### User Story 013:

- **Summary:** Tiles never go blank, and they refresh themselves
- **Status:** implemented in [f318e94](https://github.com/idvorkin/context-grabber/commit/f318e94), [ae0c1d0](https://github.com/idvorkin/context-grabber/commit/ae0c1d0), [81434c4](https://github.com/idvorkin/context-grabber/commit/81434c4), [ec1acfc](https://github.com/idvorkin/context-grabber/commit/ec1acfc); verified by `snapshot.test.ts` and on the phone (issues closed after use); native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213): the last grab shows at once, grabs on open, foreground, every 30 min and on pull, past days from the same cache tables; verified by `just native-test` (`HealthCacheTests`, the warm-cache half of `MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); the phone still to be checked by Igor. [897d6ed](https://github.com/idvorkin/context-grabber/commit/897d6ed): the cache shares the file under WAL and a busy timeout, so a grab's cache writes wait for the trail instead of failing, and a cache failure is logged (`error` / `health_cache`) rather than counted as Health not answering; host-verified by `just native-test` (`SQLiteConnectionTests`). [b793993](https://github.com/idvorkin/context-grabber/commit/b793993): a past day cached within 36 hours of its end is asked again until it settles, and a day Health cannot answer keeps its cached value; [cae3a74](https://github.com/idvorkin/context-grabber/commit/cae3a74): a past day's sum Health cannot answer is a failed query, and the cache is stamped with the grab's own time; host-verified by `just native-test` (`MirrorWeeklyTests`).
- **Issues:** [#33](https://github.com/idvorkin/context-grabber/issues/33), [#31](https://github.com/idvorkin/context-grabber/issues/31), [#32](https://github.com/idvorkin/context-grabber/issues/32), [#540](https://github.com/idvorkin/context-grabber/issues/540), [#541](https://github.com/idvorkin/context-grabber/issues/541)

#### Use Case:
- **As** someone glancing at the phone between meetings
- **I want to** always see the last grab's numbers, with a fresh grab happening on foreground, every thirty minutes, or on pull
- **so that** the mirror is never empty and never stale enough to lie

#### Acceptance Criteria:
- **Scenario:** Cold start after a night
- **Given:** the app was killed overnight
- **When:** I open it in the morning
- **Then:** yesterday's snapshot renders at once, a re-grab starts on foreground with an elapsed-seconds pill and phase label in the header, past days come from the local cache once settled (a day cached within 36 hours of its end is asked again) while today is live, and pulling down on Today grabs again

---

### User Story 014:

- **Summary:** Meditation flatline is a card, not a buried number
- **Status:** implemented in [54861c5](https://github.com/idvorkin/context-grabber/commit/54861c5); verified on the phone. Supersedes the in-app half of CC-3; native app: not yet (context-grabber-3ss.20).

#### Use Case:
- **As** someone whose practice quietly stops when stress rises
- **I want to** see time since the last sit and a seven-day intensity strip at the top of Mind
- **so that** three days of nothing is noticed as a signal, in time-since language, not a broken streak

#### Acceptance Criteria:
- **Scenario:** A lapsed week
- **Given:** no mindful session for three days
- **When:** I open the Mind tab
- **Then:** the card reads the days since the last session with the week's strip mostly empty; no red, no "missed" wording anywhere on the tab

---

### User Story 015:

- **Summary:** Log mood and energy in two taps
- **Status:** implemented in [54861c5](https://github.com/idvorkin/context-grabber/commit/54861c5); verified by `moodLog.test.ts` and on the phone; native app: not yet (context-grabber-3ss.19).

#### Use Case:
- **As** someone noticing my energy dip at 3 pm
- **I want to** tap a number for mood and a number for energy and be done
- **so that** the self-report exists at all — anything longer would not get logged

#### Acceptance Criteria:
- **Scenario:** A quick check-in
- **Given:** the Mind tab is open
- **When:** I tap 2 on the mood row and 3 on the energy row
- **Then:** each tap saves immediately with no Save button, and the entries are still there after a relaunch

---

### User Story 016:

- **Summary:** A label-free daily tally, on Move and Today, that resets at midnight
- **Status:** implemented in [d00e45b](https://github.com/idvorkin/context-grabber/commit/d00e45b), [c6fc609](https://github.com/idvorkin/context-grabber/commit/c6fc609), [c48d01b](https://github.com/idvorkin/context-grabber/commit/c48d01b); verified by `counter.test.ts` and on the phone (widget +1 in daily use). The five-minute timer preset half of the issue is a Gym Timer story; native app: not yet (context-grabber-3ss.19).
- **Issues:** [#29](https://github.com/idvorkin/context-grabber/issues/29)

#### Use Case:
- **As** someone counting squats, or balloons, or gratitudes — whatever the day is
- **I want to** tap +1 and see tally marks grow, reset with a confirm, and start at zero each morning
- **so that** "I did a thing" costs one tap and never needs a label

#### Acceptance Criteria:
- **Scenario:** Counting through a day
- **Given:** the count read 24 at 11:30 pm
- **When:** I open the app at 12:30 am and tap +1
- **Then:** the tally shows 1 (the day reset without me), the marks render in groups of five with a diagonal strike, the same count shows on the Today tab and the home-screen widget, and ↺ asks before zeroing

---

### User Story 017:

- **Summary:** Move is where training starts: presets one tap away and the week's minutes as a ring
- **Status:** implemented in [55032c4](https://github.com/idvorkin/context-grabber/commit/55032c4), [54861c5](https://github.com/idvorkin/context-grabber/commit/54861c5); verified by `App.test.tsx` and on the phone (daily use). The timer's own behaviour is the Gym Timer journey; native app: not yet; the timer opens from the home screen (context-grabber-3ss.19).

#### Use Case:
- **As** someone walking into the gym
- **I want to** open Move, tap a preset, and be in the timer, with the week's exercise ring and recent workouts on the same screen
- **so that** starting a set is one tap and the week's effort is visible where I train

#### Acceptance Criteria:
- **Scenario:** Starting a session
- **Given:** the Move tab is open
- **When:** I tap the 1 MIN preset tile
- **Then:** the Gym Timer opens on that preset, and behind it Move shows the ring of this week's minutes against the weekly goal and the ten most recent workouts, each tappable for its analysis

---

### User Story 018:

- **Summary:** See what I reflected on in the last day, right where I log it
- **Status:** implemented in [c48d01b](https://github.com/idvorkin/context-grabber/commit/c48d01b); verified by `JournalRecentList.test.tsx` and on the phone; native app: not yet (context-grabber-3ss.19).

#### Use Case:
- **As** someone who just logged a gratitude
- **I want to** see the last 24 hours of entries under the Reflect buttons, playable, deletable, and taggable in place
- **so that** reflecting is a loop, not a one-way capture into an archive I never open

#### Acceptance Criteria:
- **Scenario:** After logging a gratitude
- **Given:** I saved "Sunny walk" a minute ago and a voice affirmation yesterday morning
- **When:** I look at the Mind tab
- **Then:** "Recent (24h)" lists the gratitude at the top with its time, the voice entry with a play control and its duration if it is within 24 hours, delete asks first, tapping the role avatars edits the roles in place, and an empty window shows a prompt pointing at Reflect

---

### User Story 019:

- **Summary:** Settings and About: tracking, retention, the sleep target, and what build is running
- **Status:** implemented in [7d2c9c9](https://github.com/idvorkin/context-grabber/commit/7d2c9c9), [18ed07b](https://github.com/idvorkin/context-grabber/commit/18ed07b), [2bb7f2b](https://github.com/idvorkin/context-grabber/commit/2bb7f2b), [bafc357](https://github.com/idvorkin/context-grabber/commit/bafc357), [d87ad0b](https://github.com/idvorkin/context-grabber/commit/d87ad0b), [0bb87bf](https://github.com/idvorkin/context-grabber/commit/0bb87bf); verified by `version.test.ts` and on the phone (every OTA); native app: the sleep target in Today's settings and the build in About ([cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213)); tracking and retention move with Places; no OTA in the native app, so no update check (dropped by the design spec).

#### Use Case:
- **As** someone who just got told "it's fixed, reload"
- **I want to** open Settings → About and see the commit message, build time, channel and runtime, and pull the update from there
- **so that** "what is my phone running?" has an answer without a Mac

#### Acceptance Criteria:
- **Scenario:** Confirming an update landed
- **Given:** a new OTA update was published
- **When:** I open Settings and tap About
- **Then:** Settings shows the sleep target, the background-tracking switch with retention days, and the diagnostics-upload section; About shows version, built time, the commit as a link, channel and runtime, "Check for Updates" fetches and reloads, and a downloaded update also shows a tap-to-reload banner on Today

---

### User Story 440:

- **Summary:** A short afternoon sleep reads as a nap, not as a night with a 1pm bedtime
- **Issues:** [#539](https://github.com/idvorkin/context-grabber/issues/539)
- **Status:** implemented in [11e7ec5](https://github.com/idvorkin/context-grabber/commit/11e7ec5); the rule and its boundaries verified on the host by `just native-test` (`testAShortAfternoonSleepIsANap`); the sheet's row and the tapped card not yet checked on the simulator or the phone

#### Use Case:
- **As** someone whose source logged only an afternoon nap one night
- **I want to** see that sleep labelled as a nap, with its time still counted
- **so that** a stray 1pm "bedtime" doesn't pull my bedtime-and-wake chart and its spreads out

#### Acceptance Criteria:
- **Scenario:** A nap isn't a night
- **Given:** on a source's tab, a night's main sleep is 0.4 h starting at 1pm
- **When:** I open the Sleep sheet and tap that night
- **Then:** its row and the tapped card read *Nap 0.4h*, the card doesn't say no sleep was recorded, the time still counts toward that night's hours, and it has no bedtime or wake, so it's off the bedtime-and-wake chart and out of its "±" spreads

---

### User Story 441:

- **Summary:** A metric's detail fills a wide window
- **Status:** implemented in `5b84dae0`; verified on the simulator (iPad Pro 11-inch, `MetricDetailUITests`, 1 of 1), not yet on the iPad itself or on the Mac; since story 770 one launch of `MetricDetailUITests` checks the detail's form, the shake's report over it and then the way it closes
- **Issues:** [#672](https://github.com/idvorkin/context-grabber/issues/672)
- **Spec:** [7-day metric detail](../superpowers/specs/2026-03-15-7-day-metric-detail-design.md)

#### Use Case:
- **As someone** reading a week of a metric on an iPad or the Mac
- **I want to** have the detail use the whole window
- **so that** the chart and the days aren't squeezed into a small dialog

#### Acceptance Criteria:
- **Scenario:** Opening a metric in a wide window
- **Given:** Today in a wide window: an iPad at full screen, a wide resizable iPad window, or the Mac
- **When:** I tap a metric
- **Then:** its detail fills the window, and the X closes it

---

### User Story 442:

- **Summary:** A metric's detail stays a sheet on an iPhone
- **Status:** implemented in `5b84dae0`; opening verified on the simulator (iPhone 17, `MetricDetailUITests`, 1 of 1), the drag is checked by that test but has not run yet; since story 770 one launch of `MetricDetailUITests` checks the detail's form, the shake's report over it and then the way it closes
- **Issues:** [#672](https://github.com/idvorkin/context-grabber/issues/672)
- **Spec:** [7-day metric detail](../superpowers/specs/2026-03-15-7-day-metric-detail-design.md)

#### Use Case:
- **As someone** glancing at a metric on an iPhone
- **I want to** drag its detail away as I always have
- **so that** closing it doesn't mean reaching for the X

#### Acceptance Criteria:
- **Scenario:** Opening a metric on an iPhone
- **Given:** Today on an iPhone
- **When:** I tap a metric and drag its detail down
- **Then:** it was a sheet, as before, and the drag closes it

---

### User Story 443:

- **Summary:** A metric's detail stays a sheet in a narrow iPad window
- **Status:** implemented in `5b84dae0`; not yet verified (no test sets up a narrow Split View, and not yet on the iPad itself)
- **Issues:** [#672](https://github.com/idvorkin/context-grabber/issues/672)
- **Spec:** [7-day metric detail](../superpowers/specs/2026-03-15-7-day-metric-detail-design.md)

#### Use Case:
- **As someone** with the app beside another in a narrow Split View
- **I want to** have the detail behave as it does on a phone
- **so that** a window the size of a phone acts like one

#### Acceptance Criteria:
- **Scenario:** Opening a metric in a narrow iPad window
- **Given:** Today on an iPad, in a narrow Split View
- **When:** I tap a metric
- **Then:** it opens as a sheet that can be dragged away, not a cover

---

### User Story 444:

- **Summary:** An open metric detail keeps its form when the window is resized
- **Status:** implemented on `native/metric-full-size` (#672); not yet verified (no test resizes a window with a detail open, and not yet on the iPad itself)
- **Issues:** [#672](https://github.com/idvorkin/context-grabber/issues/672)
- **Spec:** [7-day metric detail](../superpowers/specs/2026-03-15-7-day-metric-detail-design.md)

#### Use Case:
- **As someone** reading a metric on an iPad while rearranging windows
- **I want to** stay where I was in the detail
- **so that** the tab and night I picked aren't lost to a resize

#### Acceptance Criteria:
- **Scenario:** Resizing the window with a detail open
- **Given:** a metric's detail open in a wide window, on a source's tab
- **When:** I narrow the window past the point where a new detail would open as a sheet
- **Then:** the detail stays open as it was, on the same tab, and the next one opened follows the new width

---

### User Story 445:

- **Summary:** Settings → Updates: is a newer build on the Cockpit, what it brings, and Install
- **Issues:** [bug-kit#151](https://github.com/idvorkin/bug-kit/issues/151)
- **Status:** implemented in [b3efbc3b](https://github.com/idvorkin/context-grabber/commit/b3efbc3b) (BugKit 0.3.20); the address rule verified on the host (`ChatCockpitTests`), the row opening the screen with no Cockpit on the iPhone simulator (`SettingsUpdatesUITests`); newer builds and Install not yet seen on the phone; only main's builds listed, ordered by build number (BugKit 0.4.15, bug-kit bug-e2b): [e9ed792e](https://github.com/idvorkin/context-grabber/commit/e9ed792e), verified on bug-kit's host (`bug-kit:UpdatesTests`); not yet seen on the phone; a branch build running, or a Cockpit with only branch builds, is named as such (BugKit 0.4.19, bug-kit bug-0fb): [9449e25b](https://github.com/idvorkin/context-grabber/commit/9449e25b), verified on bug-kit's host and the Mac Catalyst build (rung 1.5); not yet seen on the phone; Install logs what iOS does with the tap and falls back to Safari's /builds page (BugKit 0.4.20): [da9d320e](https://github.com/idvorkin/context-grabber/commit/da9d320e), verified by the iPhone simulator build (rung 2, BUILD SUCCEEDED); device check pending

#### Use Case:
- **As** someone who just got told "a new build is on the Cockpit"
- **I want to** open Settings → Updates and see whether my phone is behind, what the newer builds bring, and install one
- **so that** I pick up the build I want without a Mac or a trip to the /builds page

#### Acceptance Criteria:
- **Scenario:** A newer build is waiting
- **Given:** the Cockpit keeps a build from main with a higher build number than the one running
- **When:** I open the cog's sheet and tap *Updates*, under *About*
- **Then:** it says how many newer kept builds there are, offers *Install* for the newest, and lists each newer build with its own *Install* and the stories it added

- **Scenario:** Already current
- **Given:** the Cockpit's newest kept build is the one running
- **When:** I open *Updates*
- **Then:** it says *Up to date*

- **Scenario:** A build from a branch
- **Given:** the running build was made from a branch, or the Cockpit lists only branch builds
- **When:** I open *Updates*
- **Then:** it says the running build is a branch build, or that only branch builds are on the Cockpit, rather than that the build isn't on the Cockpit or that there are no builds

- **Scenario:** No Cockpit
- **Given:** the phone can't reach the Cockpit
- **When:** I open *Updates*
- **Then:** it shows *Can't reach the Cockpit* as a copyable error with Retry, and files nothing

- **Scenario:** The Mac build
- **Given:** Grabber running on the Mac
- **When:** I open the cog's sheet
- **Then:** there is no *Updates* row

---

### User Story 447:

- **Summary:** A newer build on the Cockpit offers itself in a banner, without opening Updates
- **Status:** implemented in [0c2ef5ed](https://github.com/idvorkin/context-grabber/commit/0c2ef5ed) with BugKit 0.4.13, moved to 0.4.15 (only main's builds offered, ordered by build number: bug-kit bug-e2b) (bug-kit stories 036, 037; [spec](../superpowers/specs/2026-12-14-update-banner-design.md)); the check, the offer rule and dismissal verified on bug-kit's host (`bug-kit:UpdateMonitorTests`); a simulator checking only a Cockpit it was pointed at on the host (`ChatCockpitTests`); the app with the banner builds on rung 2's simulator build (`just native-build-sim`) and rung 0 lint; the banner on the phone not yet seen

#### Use Case:
- **As** someone who installs Grabber over the air from the Cockpit
- **I want** Grabber to tell me a newer build is there and install it in one tap
- **so that** I run the newest build without remembering to open Settings → Updates

#### Acceptance Criteria:
- **Scenario:** A newer build is waiting
- **Given:** the Cockpit keeps a Grabber build with a higher build number than the one running
- **When:** Grabber opens, or comes back to the foreground at least 30 minutes after its last check
- **Then:** a banner at the top says *Build N is ready* with *What's new*, *Install* and a close button

---

### User Story 448:

- **Summary:** A closed update banner stays closed for that build
- **Status:** implemented in [0c2ef5ed](https://github.com/idvorkin/context-grabber/commit/0c2ef5ed) with BugKit 0.4.13, moved to 0.4.15 (only main's builds offered, ordered by build number: bug-kit bug-e2b) ([spec](../superpowers/specs/2026-12-14-update-banner-design.md)); verified on bug-kit's host (`bug-kit:UpdateMonitorTests`); not yet seen on the phone

#### Use Case:
- **As** someone who installs Grabber over the air from the Cockpit
- **I want** closing the banner to hide that build until a later one
- **so that** a build I chose to skip doesn't nag me

#### Acceptance Criteria:
- **Scenario:** Closed for that build
- **Given:** I closed the banner for build N
- **When:** Grabber checks again or relaunches
- **Then:** no banner for build N; a later build shows it again

---

### User Story 449:

- **Summary:** No Cockpit, no update banner
- **Status:** implemented in [0c2ef5ed](https://github.com/idvorkin/context-grabber/commit/0c2ef5ed) with BugKit 0.4.13, moved to 0.4.15 (only main's builds offered, ordered by build number: bug-kit bug-e2b) ([spec](../superpowers/specs/2026-12-14-update-banner-design.md)); verified on bug-kit's host (`bug-kit:UpdateMonitorTests`); not yet seen on the phone

#### Use Case:
- **As** someone who installs Grabber over the air from the Cockpit
- **I want** Grabber to stay quiet when it can't reach the Cockpit
- **so that** being away from the tailnet shows me nothing to act on

#### Acceptance Criteria:
- **Scenario:** No Cockpit
- **Given:** the phone can't reach the Cockpit
- **When:** Grabber opens
- **Then:** nothing shows, and the session log has the check's reason and address

---

### User Story 450:

- **Summary:** The Mac build checks for no update
- **Status:** implemented in [0c2ef5ed](https://github.com/idvorkin/context-grabber/commit/0c2ef5ed) ([spec](../superpowers/specs/2026-12-14-update-banner-design.md)); BugKit compiles the check out of the Mac build, which builds on rung 0; not yet opened on the Mac

#### Use Case:
- **As** someone who installs Grabber over the air from the Cockpit
- **I want** the Mac app to check nothing
- **so that** a build that has no Updates row offers no install

#### Acceptance Criteria:
- **Scenario:** The Mac build
- **Given:** Grabber running on the Mac
- **When:** it opens
- **Then:** it checks nothing and shows no banner

---

### User Story 446:

- **Summary:** Locking the phone during a grab keeps Today's numbers and files no report
- **Issues:** [#1671](https://github.com/idvorkin/context-grabber/issues/1671), bead context-grabber-w2l3, bead context-grabber-7mh6
- **Status:** implemented in [9d0018b7](https://github.com/idvorkin/context-grabber/commit/9d0018b7), with the review's fixes in [f635fc62](https://github.com/idvorkin/context-grabber/commit/f635fc62), [826bea5c](https://github.com/idvorkin/context-grabber/commit/826bea5c) and [aeff522e](https://github.com/idvorkin/context-grabber/commit/aeff522e); a skipped unlock refresh ending the wait in [3f7d1014](https://github.com/idvorkin/context-grabber/commit/3f7d1014) (bead context-grabber-7mh6), host-tested (`MirrorUnlockWaitTests`: locked out, the timer is quiet; a skip for Health's sheet, an unknown answer or another error ends the wait; a refresh that grabs waits for its answer), the app on the Mac build; the lock's classification (all locked files nothing, mixed reports only the others, none reports nothing) verified on the host (`MirrorLockedTests`), the app on the Mac build; the phone is not yet verified (lock it during a grab: no report, the last numbers stay, fresh ones after unlock; a simulator cannot lock)
- **Spec:** [An error on screen files a report by itself](../superpowers/specs/2026-11-19-errors-file-themselves-design.md)

#### Use Case:
- **As** someone who opens the app and locks the phone a moment later
- **I want to** find Today's last numbers still there, and fresh ones once I unlock
- **so that** a locked phone, which hides Health on purpose, never reads as a failure, blanks my numbers or files a report

#### Acceptance Criteria:
- **Scenario:** Today recovers after a mid-grab lock
- **Given:** Today shows the numbers of an earlier grab
- **When:** the app grabs and I lock the phone before Health answers, so every question fails with *Protected health
  data is inaccessible*, and I later unlock it
- **Then:** Today keeps its earlier numbers until a fresh grab succeeds after unlock, without showing Health's access
  sheet. The blocked grab shows no error, files no automatic report, leaves the saved grab, usage tile and Larry's
  context as they were, and logs one `health_locked` with the number of questions Health turned away. While it
  waits for the unlock, the 30-minute grab stays quiet; if the grab after the unlock is skipped because it would need
  Health's access sheet, Health can't say, or Health fails for another reason, the wait ends and the 30-minute grab
  carries on (bead context-grabber-7mh6).

---

### User Story 451:

- **Summary:** A new build that empties the health cache never leaves it half old, half new
- **Status:** implemented in [b95d4923d](https://github.com/idvorkin/context-grabber/commit/b95d4923d): the cache-version purge is one transaction; host-verified by `just test` (`HealthCacheVersionTests` failed before the change with the rows purged under the old version)
- **Issues:** bead context-grabber-t1rx (the cache-version purge was not one transaction)

#### Use Case:
- **As** someone whose past days come from the local cache
- **I want to** a new build's emptying of that cache to happen all at once or not at all
- **so that** a day kept in the old format is never read as the new one

#### Acceptance Criteria:
- **Scenario:** A new build empties the cache, and is interrupted
- **Given:** a build whose cache format changed, and the emptying fails or the app is killed partway through
- **When:** the app next opens the cache
- **Then:** the old days and the old version mark are both still there, so the next open empties them again; no day
  of the old format is ever read as the new one
