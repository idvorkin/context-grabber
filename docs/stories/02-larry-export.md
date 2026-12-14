# Feeding Larry: the context export

Getting the week in front of the coach in one tap, shaped so a thoughtful human could give advice on it cold, and the archive that takes everything off the phone. The export is a contract: field names, units and structure stay stable across versions and across the Swift port.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 020:

- **Summary:** One tap sends Larry today's headline and the last seven days
- **Status:** implemented in [7b52df6](https://github.com/idvorkin/context-grabber/commit/7b52df6), [22bbf59](https://github.com/idvorkin/context-grabber/commit/22bbf59); verified by `share.test.ts`, `snapshot.test.ts` and on the phone (every coaching call). Supersedes CC-1 in `docs/user-needs.md`; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); the phone still to be checked by Igor.

#### Use Case:
- **As** Larry's client five minutes before the call
- **I want to** tap ↗ Summary and hand over a `today` object and a seven-entry `days` array
- **so that** Larry can reference specific days and numbers without me narrating the week

#### Acceptance Criteria:
- **Scenario:** Sharing before a call
- **Given:** a grab has completed
- **When:** I tap ↗ Summary on Today and pick a destination in the share sheet
- **Then:** the payload has `today` (date, day of week, steps, heart rate, resting HR, HRV, sleep hours with human bedtime and wake, meditation, exercise, weight in lbs, energy, distance, today's workouts) and `days` with seven entries newest first, each carrying the same daily fields with nulls where nothing was recorded

---

### User Story 021:

- **Summary:** The summary reads as a briefing, not a data dump
- **Status:** implemented in [22bbf59](https://github.com/idvorkin/context-grabber/commit/22bbf59); verified by `share.test.ts` and on the phone (payload fits in an iMessage); native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); the phone still to be checked by Igor.

#### Use Case:
- **As** someone pasting the export into a chat
- **I want to** send a compact payload with no coordinates, no unix timestamps, no percentile tables
- **so that** the coach reads health narrative, and the message is not 90 % location noise

#### Acceptance Criteria:
- **Scenario:** Checking what went out
- **Given:** thirty days of location history on the phone
- **When:** I open the shared summary
- **Then:** it is single-line JSON with no `latitude`, `longitude`, `center`, `radiusMeters`, `pointCount`, `firstVisit`, `lastVisit` or `weeklyStats` keys, and it is at least 60 % smaller than the pre-trim export was

---

### User Story 022:

- **Summary:** Where the week went, as text a coach can read
- **Status:** implemented in [06a20b0](https://github.com/idvorkin/context-grabber/commit/06a20b0), [ff18ef3](https://github.com/idvorkin/context-grabber/commit/ff18ef3), [22bbf59](https://github.com/idvorkin/context-grabber/commit/22bbf59); verified by `clustering_v2.test.ts` (real fixture) and on the phone. Supersedes CC-5; native app: [622b3e5](https://github.com/idvorkin/context-grabber/commit/622b3e5), [6c23307](https://github.com/idvorkin/context-grabber/commit/6c23307), this week and last from the trail at share time, a week labelled by how far back it is; [ae8db8d](https://github.com/idvorkin/context-grabber/commit/ae8db8d): a stay counts whole in the week it began in, the weeks matching the whole real trail on each of its last 14 days; host-verified by `just native-test` (`PlacesSummaryTextTests`, `PlacesFixtureTests`); the phone still to be checked by Igor.
- **Issues:** [#543](https://github.com/idvorkin/context-grabber/issues/543)

#### Use Case:
- **As** someone whose "home by 6pm" goal Larry checks
- **I want to** include a weekly per-place rollup and the last three days as named stays with local times
- **so that** Larry sees "Office Tue 9am–5pm (8h)" rather than a list of points

#### Acceptance Criteria:
- **Scenario:** A normal week
- **Given:** Home, Office and Gym are known places
- **When:** I share the summary
- **Then:** `places.weekly` reads like "This week: Home 92h, Office 28h, Gym 4h" with places in descending hours, `places.recent` has at most the last three days in 12-hour local time with transits of an hour or more, and with no location history `places` is null rather than the share failing

---

### User Story 023:

- **Summary:** Roles lead the export — who I have been being, before the numbers
- **Status:** implemented in [54861c5](https://github.com/idvorkin/context-grabber/commit/54861c5); verified by `roles.test.ts`, `share.test.ts` and on the phone; native app: not yet — the `roles` key is left out until roles move rather than sent as null ([622b3e5](https://github.com/idvorkin/context-grabber/commit/622b3e5), [#543](https://github.com/idvorkin/context-grabber/issues/543)) (context-grabber-3ss.18).

#### Use Case:
- **As** the eulogy version of me
- **I want to** open the export with each of the eleven roles, its week score, activity line, days since last shown, the roles needing attention with a reason, and this week's intentions
- **so that** Larry starts from "Husband to Tori, quiet, last shown May 14" and treats HealthKit as supporting evidence

#### Acceptance Criteria:
- **Scenario:** A week with one quiet role
- **Given:** no tagged moments for Husband to Tori in eight days
- **and Given:** an intention was set for Father to Amelia this week
- **When:** I share the summary
- **Then:** `roles` is the first key, its `roles` list has eleven entries with `qualifier` strong or quiet, `attention` names Husband to Tori with its reason, `intentions` carries the saved text, and an empty database yields `roles: null` without blocking the share

---

### User Story 024:

- **Summary:** The mobility work I logged after training rides along
- **Status:** implemented in [dc6546e](https://github.com/idvorkin/context-grabber/commit/dc6546e); verified by `accessoryLog.test.ts`, `share.test.ts` and on the phone; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store), from the native accessory log; the phone still to be checked by Igor.

#### Use Case:
- **As** someone who does the McGill Big 3 but never mentions it
- **I want to** have the accessory items I ticked in the Gym Timer appear in the summary with when I did them
- **so that** a day that ended with mobility work looks different to Larry from one that skipped it

#### Acceptance Criteria:
- **Scenario:** After a week with two mobility sessions
- **Given:** Half Lotus and Dead Hangs were logged on Tuesday and Pigeon Stretch on Friday
- **When:** I share the summary
- **Then:** `accessory` lists three entries, each with the item name, an ISO-8601 UTC timestamp and the local `date`, and a week with nothing logged carries an empty section rather than omitting the concept

---

### User Story 025:

- **Summary:** Sleep hours in the export are real sleep, noon to noon
- **Status:** implemented in [14e81d0](https://github.com/idvorkin/context-grabber/commit/14e81d0), [7d2c9c9](https://github.com/idvorkin/context-grabber/commit/7d2c9c9); verified by `health.test.ts`, `sleep.test.ts` and on the phone. Supersedes CC-7; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); the phone still to be checked by Igor.; native: a night counted once on the bed day (bead byo): [1f90c41](https://github.com/idvorkin/context-grabber/commit/1f90c41), verified by `testHoursByNightCountANightOnceOnTheBedDay` and the regenerated fixture parity tests (host)
- **Issues:** [#11](https://github.com/idvorkin/context-grabber/issues/11)

#### Use Case:
- **As** someone who was told "you slept 13 hours" by an app once
- **I want to** export the merged asleep hours, attributed to the night I went to bed
- **so that** Larry's sleep feedback is about sleep, not about two devices both watching me

#### Acceptance Criteria:
- **Scenario:** A night the Watch and phone both saw
- **Given:** overlapping samples from two sources for one night
- **When:** I share the summary
- **Then:** that day's `sleepHours` is the merged asleep total (Core + Deep + REM, not In Bed), a nap after noon counts toward the following night, and `bedtime` / `wakeTime` are human short times; in the native app a night that crosses midnight is one value, on the day I went to bed, never split across two days

---

### User Story 026:

- **Summary:** Meditation and exercise per day, with the zeros visible
- **Status:** implemented in [8361ad4](https://github.com/idvorkin/context-grabber/commit/8361ad4), [7b52df6](https://github.com/idvorkin/context-grabber/commit/7b52df6), [238cd20](https://github.com/idvorkin/context-grabber/commit/238cd20); verified by `health.test.ts`, `weekly.test.ts` and on the phone. Supersedes CC-2 and CC-3; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); the phone still to be checked by Igor.

#### Use Case:
- **As** someone whose practice stopping is the earliest stress signal
- **I want to** export meditation and exercise minutes for each of the seven days, including days that were zero
- **so that** Larry can spot the flatline and confirm gym days without asking

#### Acceptance Criteria:
- **Scenario:** A week that fell off
- **Given:** meditation Monday to Wednesday and nothing after
- **When:** I share the summary
- **Then:** Thursday to Sunday carry `meditationMinutes: 0`, not null, and each day's `exerciseMinutes` is the sum of that day's workout samples

---

### User Story 027:

- **Summary:** Weight in pounds, HRV and resting heart rate every day
- **Status:** implemented in [7b52df6](https://github.com/idvorkin/context-grabber/commit/7b52df6), [b3f5146](https://github.com/idvorkin/context-grabber/commit/b3f5146); verified by `share.test.ts` and on the phone. Supersedes CC-4 and closes Larry's "HRV always null" gap from `docs/user-needs.md`; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); the phone still to be checked by Igor.

#### Use Case:
- **As** someone tracking toward 180 lb with a coach who reads pounds
- **I want to** export daily weight in lbs, HRV in ms and resting heart rate
- **so that** the weight trend needs no conversion and recovery has a signal

#### Acceptance Criteria:
- **Scenario:** A day with a morning weigh-in
- **Given:** the scale wrote 82.1 kg to HealthKit
- **When:** I share the summary
- **Then:** that day's `weightLbs` is 181, `hrvMs` and `restingHeartRate` carry the day's values or null, and no day carries a kilogram figure

---

### User Story 028:

- **Summary:** Today's workouts in the headline, not just minutes
- **Status:** implemented in [b3f5146](https://github.com/idvorkin/context-grabber/commit/b3f5146), [22bbf59](https://github.com/idvorkin/context-grabber/commit/22bbf59); verified by `share.test.ts` and on the phone. The per-set breakdown from the workout-analysis spec is not in the summary export (the analysis screen's own Share JSON carries it); native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); the phone still to be checked by Igor.
- **Issues:** [#34](https://github.com/idvorkin/context-grabber/issues/34)

#### Use Case:
- **As** someone who did kettlebells and a walk today
- **I want to** have each of today's workouts in the export with its type, minutes, energy and distance
- **so that** "35 exercise minutes" arrives as what it was

#### Acceptance Criteria:
- **Scenario:** A two-workout day
- **Given:** a Kettlebell workout and a Walk ended today
- **When:** I share the summary
- **Then:** `today.workouts` lists both with activity type, duration, kcal and km where present, and a workout that started yesterday but ended today is included

---

### User Story 029:

- **Summary:** The raw share, for a machine
- **Status:** implemented in [381d143](https://github.com/idvorkin/context-grabber/commit/381d143), [c6c0106](https://github.com/idvorkin/context-grabber/commit/c6c0106), [7d2c9c9](https://github.com/idvorkin/context-grabber/commit/7d2c9c9); verified by `snapshot.test.ts` and on the phone; native app: [258a66b](https://github.com/idvorkin/context-grabber/commit/258a66b), [cb8e213](https://github.com/idvorkin/context-grabber/commit/cb8e213), byte-identical to the TypeScript export: verified by `just native-test` (`MirrorFixtureTests`) and `just native-test-sim` (fixture and the simulator's Health store); `location` and `locationClusters` are null until Places moves (step 5); the phone still to be checked by Igor; a day's and today's sums settled before rounding, so an exact half rounds the same from Health or the fixture: [f7b5135](https://github.com/idvorkin/context-grabber/commit/f7b5135), verified by `just native-test` (`MirrorBasicsTests` and `MirrorFixtureTests`' exact-half case) and `SMOKE_ONLY=mirror just native-test-sim` (fixture and Health-store exports byte-identical).
- **Issues:** bead context-grabber-0ch6 (2026-12-06: the simulator smoke's Health-store export said 1391.23 kcal for a day the fixture path said 1391.24; the samples added in another order came to 1391.2349999999997 and 1391.235)

#### Use Case:
- **As** an engineer debugging a number Larry questioned
- **I want to** share the full snapshot — every health field, the single coordinate, clustered places with their timeline — pretty-printed
- **so that** I can see exactly what the app saw without exposing the raw breadcrumb trail

#### Acceptance Criteria:
- **Scenario:** Checking a suspicious value
- **Given:** a grab has completed
- **When:** I tap ↗ Raw
- **Then:** the payload has `timestamp`, `health`, `location` and `locationClusters` (clusters, timeline, summary), is indented for reading, and contains no `locationHistory` point list. A day's or today's total that lands exactly on a half (a half cent of a kcal or km, half a kcal or step) rounds the same way whichever way the samples were added up: from the phone's Health store or from a fixture

---

### User Story 030:

- **Summary:** Copy my current coordinates, fresh, in one tap
- **Status:** implemented in [7d1b64d](https://github.com/idvorkin/context-grabber/commit/7d1b64d), [0e85a51](https://github.com/idvorkin/context-grabber/commit/0e85a51), [863631b](https://github.com/idvorkin/context-grabber/commit/863631b), [ae0c1d0](https://github.com/idvorkin/context-grabber/commit/ae0c1d0); verified on the phone (issues closed after use); native app: with Places (step 5).
- **Issues:** [#26](https://github.com/idvorkin/context-grabber/issues/26), [#14](https://github.com/idvorkin/context-grabber/issues/14)

#### Use Case:
- **As** someone about to text "here's where I am"
- **I want to** tap Copy and get a fix a few seconds old, or the cached one clearly marked when GPS will not answer
- **so that** I never paste an hour-old location, and never get nothing

#### Acceptance Criteria:
- **Scenario:** Copying after moving across town
- **Given:** the last grab was an hour ago at the office
- **When:** I tap Copy Coordinates in the Location sheet
- **Then:** the button reads "Refreshing…", the clipboard gets six-decimal coordinates from a fix under thirty seconds old and the button reads "Copied"; with permission denied or airplane mode it reads "Copied (cached)" and the clipboard still has the last fix; a double tap copies once

---

### User Story 031:

- **Summary:** Copy the daily places breakdown as plain text
- **Status:** implemented in [5f00862](https://github.com/idvorkin/context-grabber/commit/5f00862); verified by `places_summary.test.ts` and on the phone; native app: with Places (step 5).

#### Use Case:
- **As** someone answering "where did the week go?" in a chat
- **I want to** copy one line per day of named places and hours, newest first
- **so that** it pastes as something a person reads, not a table to decode

#### Acceptance Criteria:
- **Scenario:** Copying the week
- **Given:** three days of stays at known places
- **When:** I tap Copy Daily Summary
- **Then:** the clipboard reads like "Tue Apr 22: Home 10h, Office 7h, Gym 1h" per day with places by descending time, sub-hour stays as minutes, days without known places saying so, and the button shows "Copied" for a moment

---

### User Story 032:

- **Summary:** Copy the full location detail as JSON when I want the machine shape
- **Status:** implemented in [22bbf59](https://github.com/idvorkin/context-grabber/commit/22bbf59), [5f00862](https://github.com/idvorkin/context-grabber/commit/5f00862); verified on the phone; native app: with Places (step 5).

#### Use Case:
- **As** someone running my own analysis
- **I want to** copy clusters, the per-stay timeline and my fresh coordinates as JSON from the Location sheet
- **so that** the detail the coach briefing dropped is still one tap away

#### Acceptance Criteria:
- **Scenario:** Pulling the detail
- **Given:** location history exists
- **When:** I tap Copy Location Details
- **Then:** the clipboard holds JSON with `clusters`, `timeline`, the summary string and a `location` refreshed like the coordinate copy (falling back to cached), with the same Refreshing / Copied / Copied (cached) feedback

---

### User Story 033:

- **Summary:** This week against last week
- **Status:** not implemented (CC-6 in `docs/user-needs.md`, carried forward). No issue yet.

#### Use Case:
- **As** Larry's client asked "is that better or worse than usual?"
- **I want to** have the previous week's daily entries or per-metric medians beside this week's
- **so that** a trend is visible from the export alone

#### Acceptance Criteria:
- **Scenario:** Sharing with a comparison
- **Given:** fourteen days of cached health data
- **When:** I share the summary
- **Then:** the payload carries last week alongside this week for the same metrics, with the field names unchanged for this week

---

### User Story 034:

- **Summary:** The tally in the export
- **Status:** not implemented (promised in the tap-counter spec; `counter` is not in the summary today). No issue yet.

#### Use Case:
- **As** someone who counted 24 squats with the tally
- **I want to** have today's count in the summary
- **so that** the thing I tapped all day reaches the coach

#### Acceptance Criteria:
- **Scenario:** A counted day
- **Given:** the tally reads 24
- **When:** I share the summary
- **Then:** `today.counter` is 24, and a day with no taps carries null

---

### User Story 035:

- **Summary:** Reflections and mood in the export
- **Status:** not implemented (journal, gratitude and mood are logged but the summary carries none of them). No issue yet.

#### Use Case:
- **As** someone whose week's texture is in the gratitudes
- **I want to** have today's affirmations, gratitudes and mood / energy scores in the summary, voice notes as short transcripts or "voice note, 12s"
- **so that** Larry sees intention and feeling beside body and place

#### Acceptance Criteria:
- **Scenario:** A logged day
- **Given:** two gratitudes and a mood of 2 today
- **When:** I share the summary
- **Then:** the payload carries a journal section with both entries and a mood section with the scores, under stable field names

---

### User Story 036:

- **Summary:** Context reaches Larry without me tapping
- **Status:** not implemented; asks: [#84](https://github.com/idvorkin/context-grabber/issues/84). The Call tab already sends a location fix to the bridge at call start and on significant moves ([b88f34e](https://github.com/idvorkin/context-grabber/commit/b88f34e), [#107](https://github.com/idvorkin/context-grabber/issues/107)); the full summary does not travel that way yet.

#### Use Case:
- **As** someone who forgets to share before the call
- **I want to** have the summary pushed to Larry at call start, or on arrival at a known place
- **so that** the coach never starts cold because I did not tap

#### Acceptance Criteria:
- **Scenario:** Starting a call unprepared
- **Given:** I have not shared today
- **When:** the call connects
- **Then:** Larry has this week's summary before the first exchange

---

### User Story 037:

- **Summary:** What I finished — workouts and breathing sessions — rides along to Larry
- **Status:** native app only: implemented in [0ddda7b](https://github.com/idvorkin/context-grabber/commit/0ddda7b); verified by `ActivityLogTests` and `MirrorFixtureTests` (the fixture week's summary plus the trailing section, and the old export unchanged without it), and on the simulator (a 2 s × 2 breathing session and a one-round custom workout each wrote an `activity_logged` line and a row); a shared summary from the phone still to be checked by Igor
- **Issues:** [#139](https://github.com/idvorkin/context-grabber/issues/139)
- **Spec:** [Swift-native app — step 4](../superpowers/specs/2026-10-04-swift-native-app-design.md#the-mirror-and-grab-context-in-the-native-app-step-4)

#### Use Case:
- **As** Larry's client who trains with the Gym Timer and breathes with the circle
- **I want to** have every workout and breathing session I finish recorded and sent in the summary
- **so that** Larry knows what I actually did, not just what Health guessed

#### Acceptance Criteria:
- **Scenario:** A workout and a breathing session
- **Given:** this morning I ran the 30 SEC preset to *done* and a 5-minute box-breathing session to *Done*, and yesterday I reset a workout half way
- **When:** I share the summary from Today in Grabber Native
- **Then:** `activities` lists two entries, newest first, each with kind (`gym_timer` / `breathing`), a name such as *30 SEC · 6 rounds* or *Box breathing · 8 s · 9 cycles*, minutes, an ISO-8601 UTC timestamp and the local `date`; the reset workout is not there; and the session log has an `activity_logged` line for each


---

### User Story 270:

- **Summary:** Everything the app collects is archived off the phone on its own, once each
- **Status:** implemented in [5ffefb3a](https://github.com/idvorkin/context-grabber/commit/5ffefb3a), [b239e434](https://github.com/idvorkin/context-grabber/commit/b239e434) and [d9cee15d](https://github.com/idvorkin/context-grabber/commit/d9cee15d) (the phone half; the Cockpit's `POST /archive` is its story 124), plus the review round (the next slots asked for before a background run, Health skipped while the phone is locked); verified on the host (`just test`: `ArchiveTests`, swift-format, SwiftLint) and the simulator (`just native-test-sim` 45/45, the archive hook included). Not yet verified: the phone, and the Cockpit's `/archive` endpoint (cockpit's archive-endpoint branch); until it is live a run stops on the error and retries later. When a run is due, by how the last one ended (a run that never reached the Cockpit is due again at the next foreground; the run itself host-tested in `ArchiveTests`, smoke's archive relaunch dropped): [76152e1](https://github.com/idvorkin/context-grabber/commit/76152e1); verified on the Linux rung (host tests); the train's simulator pass on native/larry-train-1110 (iPhone 17, 2026-11-10: the Mac build and the UI tests green); the phone pending. Every heart-rate reading of a workout, the last 400 days newest-first, big pages in several batches (context-grabber-kseb): [dd9f31cf](https://github.com/idvorkin/context-grabber/commit/dd9f31cf); verified on the host (`just test`: `HealthSeriesTests`, `ArchiveTests`) and the Mac build; the Health queries themselves (series readings, the dated walk) only on the phone, pending. The review round (only separate readings expanded, a day of overlap on each walk forward, a stop between batches, the newest-first walk named in Settings): [db3fda46](https://github.com/idvorkin/context-grabber/commit/db3fda46); verified on the host (`HealthSeriesTests`, `ArchiveStatusTests`); the phone pending.
- **Why:** Igor, Cockpit chat 2026-10-19: "let's archive all the stats we can do it every four hours. Be sure to Delta stamp them somehow so we don't get duplicates. Should work for history as a one off, and then as habits happen. Then maybe final daily batch. Since all guid marked no duplicates"
- **Issues:** context-grabber-3il, context-grabber-kseb (Larry 82296d49b1fd, 2026-11-25: heart rate stopped at 2025-11-13, a 41-min HIIT held 4 readings)
- **Spec:** [Everything off the phone: the stats archive](../superpowers/specs/2026-10-19-native-stats-archive-design.md)

#### Use Case:
- **As** Larry's client whose phone keeps its trail thirty days and its Health history only on the phone
- **I want to** have everything the app collects copied to the Cockpit's archive on its own, a delta every few hours and the whole history the first time
- **so that** Larry has the whole record, and losing or replacing the phone loses none of it

#### Acceptance Criteria:
- **Scenario:** A delta every few hours, history the first time
- **Given:** Today has asked for Health, the Cockpit is reachable, and the trail and Health hold records the archive has not seen
- **When:** four hours pass since the last run (a background refresh, or the app comes to the front), or the end-of-day batch runs
- **Then:** every new point and sample goes to the Cockpit in pages, once each (a lost answer sends the same page again and the Cockpit counts it as already there), the cursor of each stream moves only after the Cockpit took the page, an unreachable Cockpit stops the run at its first page and the next run sends it again, and the log has one `archive` line per page with counts and never a record; launch remains safe with an existing database, and a simulator sends only to an explicitly supplied test destination; a run while the phone is locked sends the trail, says once that Health was skipped, and is not counted, so the app's next time in front sends Health's share; a run that could not reach the Cockpit holds nothing off, so the next time the app comes to the front runs again, while one that caught up or was refused holds the next foreground off four hours; a run iOS cuts short keeps every cursor a taken page moved; a delayed daily batch keeps its pending slot across midnight, and a rolled-back import cannot enter the archive or advance its cursor; a workout's heart rate arrives as every reading the Watch took, about one every 5 s, each once, not one value per stored sample; the last 400 days of heart rate, steps, active energy and walking distance arrive newest-first within a few runs even while the oldest-first history is still going over, and new readings keep coming after that; a page that grows past one batch goes as several, and the stream's place moves on only once all of them are taken; a workout's steps, active energy and distance stay one record each, not one more per reading; each walk forward goes back over the last day it sent, so heart rate the Watch syncs late still arrives; Settings names the newest-first walk apart from its stream ("Heart Rate, last 400 days"); a run iOS cuts short between the batches of a page stops there without moving the page's place

---

### User Story 271:

- **Summary:** The daily strip's days are archived too, each day as the strip shows it
- **Status:** implemented in [d06ac21](https://github.com/idvorkin/context-grabber/commit/d06ac21); verified on the host (`just test`: `ArchiveTests`, swift-format, SwiftLint) and the simulator (`just native-test-sim`, the archive hook included). Not yet verified: the phone. The run that carries the strip moved into the core in [76152e1](https://github.com/idvorkin/context-grabber/commit/76152e1) (the strip still goes while locked, `ArchiveTests`); verified on the Linux rung (host tests); the train's simulator pass on native/larry-train-1110 (iPhone 17, 2026-11-10: the Mac build and the UI tests green); the phone pending.
- **Why:** Igor, 2026-10-19, about story 270's archive: "Did it include when I did balloons and magic, not just health?"
- **Issues:** [#415](https://github.com/idvorkin/context-grabber/issues/415)
- **Spec:** [Everything off the phone: the stats archive](../superpowers/specs/2026-10-19-native-stats-archive-design.md), "The daily strip"

#### Use Case:
- **As** Larry's client who taps balloons, magic, gym, meditation and journal on the home screen's strip
- **I want to** have those days in the Cockpit's archive beside Health and the trail, with the values the strip shows
- **so that** Larry can read the whole history of what I did, not just what Health saw, and a changed day is never stuck at its first value

#### Acceptance Criteria:
- **Scenario:** The strip's history once, then each changed day
- **Given:** the strip holds days on this phone and days restored over iCloud from the iPad, and the Cockpit is reachable
- **When:** an archive run goes (the first one after this build, then every few hours and at the end of the day)
- **Then:** the first run sends every day each item has counted, one stream per item, with the value the strip shows (counts added up across devices, a check's latest change); later runs send only the days whose value has changed since the archive last took them, whatever their age (a backdated check, an edited week, the iPad's taps arriving late), each as a newer observation of that day, so the newest observation per day matches the strip; a day taken back to nothing goes as 0, a run with no strip change sends nothing for the strip, and the strip goes while the phone is locked

---

### User Story 304:

- **Summary:** Settings tells me whether everything reached the archive, and which stream did not
- **Status:** native app only: implemented in [5f8260c](https://github.com/idvorkin/context-grabber/commit/5f8260c), [c9b87d3](https://github.com/idvorkin/context-grabber/commit/c9b87d3) (a locked run leaves the line alone), [208c2a2](https://github.com/idvorkin/context-grabber/commit/208c2a2) (red only after a day without progress, so a backfill is never red; the section follows a run that ends while it is open); host-verified by `just native-test` (`ArchiveStatusTests`, `ArchiveTests` refusal status); the simulator and the phone not yet. The headline and "is a run due" read one state, and the stored stop reasons read back unchanged: [76152e1](https://github.com/idvorkin/context-grabber/commit/76152e1); verified on the Linux rung (host tests); the train's simulator pass on native/larry-train-1110 (iPhone 17, 2026-11-10: the Mac build and the UI tests green); the phone pending
- **Issues:** [#547](https://github.com/idvorkin/context-grabber/issues/547)
- **Spec:** [Everything off the phone — In Settings](../superpowers/specs/2026-10-19-native-stats-archive-design.md#in-settings)

#### Use Case:
- **As** Larry's client whose week the Cockpit reads from the archive
- **I want to** see in Settings whether the archive is caught up, and why a stream is not
- **so that** a Cockpit out of reach or a refused page is fixed before it becomes a gap in what Larry sees

#### Acceptance Criteria:
- **Scenario:** The Cockpit has been out of reach
- **Given:** the archive last caught up two days ago and the last run could not reach the Cockpit
- **When:** I open Settings
- **Then:** the Archive section says *Cockpit out of reach · tried … · last caught up 2 days ago* in red, with a line for each stream that did not catch up and why; a refused stream shows the Cockpit's status in red, and a run that caught everything up says *Caught up* with when

- **Scenario:** The first backfill is still going
- **Given:** a fresh install whose archive runs are still sending years of history, a few pages a run, or were cut short by iOS
- **When:** I open Settings, or a run ends while it is open
- **Then:** the Archive section says *Behind* and *still sending its history* for those streams, in the ordinary colour, never red, and it changes when the run ends

---

### User Story 1611:

- **Summary:** Each day of the week goes to Larry as one record: sleep, movement, workouts, places by name, habits
- **Status:** native app: implemented in 5f3f4fe4; verified by ContextCore's host tests (DailyPushTests), the Mac build and the iPad simulator smoke; the iPhone (Health, the trail, the Cockpit's /daily) still to check
- **Issues:** Igor, 2026-11-24 09:07, via Larry (Cockpit thread igor2-88g.1620, msg faf3017bc6cd); shape agreed in msg 567ab576db57; Cockpit side cockpit-61m
- **Spec:** [The day, summed up, to Larry](../superpowers/specs/2026-11-24-daily-summary-to-larry-design.md)

#### Use Case:
- **As** Igor, writing my weekly report with Larry
- **I want to** have every day of the week already with him, summed up as the app reads it
- **so that** the report starts from real numbers without either of us working them out again

#### Acceptance Criteria:
- **Scenario:** The week goes, once
- **Given:** the switch *Send the day to Larry* is on and the Cockpit takes the records
- **When:** I open Today, and then open it again with nothing changed
- **Then:** each of the last seven days was sent once, oldest first, with sleep asleep and in bed kept apart, where the sleep was measured, steps, exercise minutes, heart rate, weight, workouts, the minutes per named place and every strip habit by its own name; the second opening sent nothing

---

### User Story 1612:

- **Summary:** A day that changes later is sent again, and only that day
- **Status:** native app: implemented in 5f3f4fe4; verified by ContextCore's host tests (DailyPushTests), the Mac build and the iPad simulator smoke; the iPhone (Health, the trail, the Cockpit's /daily) still to check
- **Issues:** Igor, 2026-11-24 09:07, via Larry (Cockpit thread igor2-88g.1620, msg faf3017bc6cd)
- **Spec:** [The day, summed up, to Larry](../superpowers/specs/2026-11-24-daily-summary-to-larry-design.md), *When it goes*

#### Use Case:
- **As** Igor, ticking yesterday's journal this morning, or with last night's sleep syncing from the Watch late
- **I want to** have Larry see the corrected day
- **so that** the weekly report reads the week as it really was, not as it first looked

#### Acceptance Criteria:
- **Scenario:** A habit ticked for yesterday
- **Given:** yesterday's record already went with the journal not done
- **When:** I tick the journal for yesterday and Today grabs again
- **Then:** yesterday goes again with the journal done by a tap, and no other day goes

---

### User Story 1613:

- **Summary:** No coordinates, nothing from the iPad, and a reading Health refused leaves only that reading empty
- **Status:** native app: implemented in 5f3f4fe4; a refused steps reading no longer empties the habits in a9f7b40e (host test DailyPushTests testAFailedStepsReadingKeepsTheHabits); verified by ContextCore's host tests (DailyPushTests), the Mac build and the iPad simulator smoke; the iPhone (Health, the trail, the Cockpit's /daily) still to check
- **Issues:** Igor, 2026-11-24 09:07, via Larry (Cockpit thread igor2-88g.1620, msg faf3017bc6cd); review finding habits-dates-diverge (a failed steps reading sent every day with no habits)
- **Spec:** [The day, summed up, to Larry](../superpowers/specs/2026-11-24-daily-summary-to-larry-design.md), *Goals*

#### Use Case:
- **As** Igor, whose day says where I live and work
- **I want to** send only place names and only from the phone, and never lose a whole day to one failed reading
- **so that** what Larry keeps is private, counted once, and as complete as Health allows

#### Acceptance Criteria:
- **Scenario:** A day with an unnamed stay and a refused reading
- **Given:** a day with a stay at a place I never named, and Health refusing that day's weight
- **When:** the day's record goes
- **Then:** the unnamed stay counts only as minutes, no latitude, longitude or circle is in the record, the weight is empty and every other reading is there; on the iPad nothing is sent at all

---

### User Story 1619:

- **Summary:** Meditation in the day's record counts as the strip counts it: Health's mindful minutes only for today
- **Status:** native app: implemented in a9f7b40e; verified by ContextCore's host test DailyPushTests testMindfulMinutesCountMeditationForTodayOnly; the iPhone (Health's mindful minutes) still to check
- **Issues:** review finding meditation-health-past-days (a past day's mindful minutes marked meditation done while the strip showed it not done)
- **Spec:** [The day, summed up, to Larry](../superpowers/specs/2026-11-24-daily-summary-to-larry-design.md), *What a day's record says*

#### Use Case:
- **As** Igor, reading the week's habits with Larry
- **I want to** have the record say meditation was done exactly when my strip says so
- **so that** the weekly report and the strip I see never disagree

#### Acceptance Criteria:
- **Scenario:** Mindful minutes on a past day and today
- **Given:** Health has mindful minutes for Monday and for today, and I neither tapped meditation nor ran Box breathing on either day
- **When:** the week is sent on Tuesday
- **Then:** today's meditation is done by Health, Monday's is not done, and both days still carry their mindful minutes
---

### User Story 1702:

- **Summary:** New heart rate reaches the Cockpit soon after the phone gets it, not at the next four-hourly run
- **Status:** implemented in [b1443ac0](https://github.com/idvorkin/context-grabber/commit/b1443ac0), [6c9dddae](https://github.com/idvorkin/context-grabber/commit/6c9dddae); a locked wake kept across a suspension or relaunch and sent at the next unlocked wake, launch or foreground, a wake during a run riding along, and the wake's run held to its background time in [ac857188](https://github.com/idvorkin/context-grabber/commit/ac857188); host-verified by `just test` (`HeartRateWakeTests`: a locked wake waits for the unlock, wakes within a minute share one run, a flush while still locked keeps waiting, and `testAWaitKeptAcrossARelaunchRunsAtTheNextUnlockedFlush`) and the Mac build (rung 1.5). Background delivery only happens on the phone: the real cadence is read from its `hr_wake` lines after the next install
- **Issues:** context-grabber-jimz (Igor, on a call 2026-11-25 11:56 via Larry d55e5d6cc81c: "Can Context Grabber be grabbing and uploading my heart rate whenever it gets a new reading?"); bead context-grabber-8mzd (a run's `hr_wake` line was written after its sample count, so wakes turned away meanwhile sorted before it: the decision is now logged when made, the counts on a `counted` line with `decided_t`)
- **Spec:** [Stats archive — Heart rate as it comes](../superpowers/specs/2026-10-19-native-stats-archive-design.md#heart-rate-as-it-comes)

#### Use Case:
- **As** Igor, whose Watch records his heart rate all day
- **I want to** have new readings go to the Cockpit's archive as the phone receives them
- **so that** Larry sees today's heart rate within minutes, not hours later

#### Acceptance Criteria:
- **Scenario:** The Watch syncs new heart rate while the phone sits locked in my pocket
- **Given:** Grabber installed, Health access granted, the phone locked
- **When:** the Watch's new readings reach the phone and I unlock it a while later
- **Then:** the readings go to the Cockpit's archive the next time Grabber runs with the phone unlocked (a later Health wake, the unlock itself while Grabber is still awake, opening Grabber, or a background refresh), without waiting for the four-hourly run, and a locked wake is not forgotten when iOS suspends or relaunches Grabber; the session log has an `hr_wake` line saying how many new readings there were and how old the newest was; and nothing is sent twice

---

### User Story 2054:

- **Summary:** Points or heart rate that arrive while an archive run goes aren't left behind when it ends
- **Status:** implemented in [98326569](https://github.com/idvorkin/context-grabber/commit/98326569); host-verified by `just test` (`ArchiveFollowUpTests`: nothing skipped nothing follows, a skip after its stream started followed up once with each trigger once, a skip before its stream started covered by the pass, a skip with no run going not kept, a follow-up never followed up, the follow-up's streams only the kept triggers'; `ArchiveTests`: a follow-up pass reads only its streams and records nothing, a run reports each stream as it starts) and the Mac build (rung 1.5). Background runs happen only on the phone: read `archive` follow_up lines after the next install
- **Issues:** bead context-grabber-0439 (review of story 2052: a delivery during a run that had already sent the location stream waited for the next delivery, Health wake or opening; the lead, 2026-12-08: one rule for location and heart-rate wakes, after the watch lane found a heart-rate gap)
- **Spec:** [Stats archive — Places as they come](../superpowers/specs/2026-10-19-native-stats-archive-design.md#places-as-they-come)

#### Use Case:
- **As** Igor, travelling with location tracking on
- **I want to** have points and heart rate recorded while an upload was already going reach the archive right after it
- **so that** the last places before I stop moving, and the heart rate behind them, don't sit on the phone for hours

#### Acceptance Criteria:
- **Scenario:** Points or a Health wake arrive while a run goes, then nothing more comes
- **Given:** an archive run going, and new location points stored or a Health wake turned away while it goes
- **When:** that run ends
- **Then:** if the run had already started that trigger's streams when it was turned away, it makes one more pass straight away, under the same background time, over those streams only (the trail's points; heart rate, resting heart rate and HRV), that sends them; one turned away before the run reached its streams is sent by the run itself with no extra pass; the extra pass is never followed by another, and the session log says it followed up, for which triggers and which streams

---

### User Story 2052:

- **Summary:** Background location points reach the archive within about 15 minutes while they keep arriving, without a Health wake
- **Status:** implemented in [ba05305d](https://github.com/idvorkin/context-grabber/commit/ba05305d); host-verified by `just test` (`LocationArchiveTriggerTests`: a run with none yet, nothing on screen, during a run, one per 15 minutes whatever started the last, skipped deliveries counted) and the Mac build (rung 1.5). Background location only runs on the phone: the delay is read from its `location_archive` and `archive` lines after tonight's install
- **Issues:** Larry, 2026-12-06 (Igor in New York on trip mode): today's background points waited a median 23 min and up to 7.5 h for the archive; every background run was a Health wake
- **Spec:** [Stats archive — Places as they come](../superpowers/specs/2026-10-19-native-stats-archive-design.md#places-as-they-come)

#### Use Case:
- **As** Igor, travelling with location tracking on
- **I want to** have where I've been reach the Cockpit's archive soon after the phone records it
- **so that** Larry sees today's places within minutes, even overnight or with the Watch off

#### Acceptance Criteria:
- **Scenario:** Points arrive while Grabber is in the background
- **Given:** location tracking on and Grabber not on screen, locked or not
- **When:** new points are stored and the last archive run began 15 minutes or more ago
- **Then:** a short run sends them to the Cockpit's archive (nothing twice; the last points before the phone stops moving, when no run was going, go up with the next delivery, Health wake or opening of Grabber; story 2054 covers those that came during a run), and the session log says whether a run went, was too soon or came during a run, with the battery's level and charging state
