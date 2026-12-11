# Feeding Larry: the context export

Getting the week in front of the coach in one tap, shaped so a thoughtful human could give advice on it cold.

Part of the [user stories](README.md); persona and format are described there. The export is a contract: field names, units and structure stay stable across versions and across the Swift port.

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

### User Story 038:

- **Summary:** Share anything to Grabber Native and it waits in my Inbox
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); verified by `InboxTests` (host: newest first, the count, sent and refused leaving it, delete taking the image, an empty note, an unreadable file named not fatal; previews are bounded thumbnails since [8589513](https://github.com/idvorkin/context-grabber/commit/8589513)); the simulator build, the `GRABBER_INBOX_FIXTURE` Inbox and a swipe in the next build turn; sharing from Safari, Notes and Photos in aeroplane mode on the phone still for Igor; any text the share sheet offers (RTF and HTML turned plain) and a copyable reason when a share cannot be read, in [d5095e8](https://github.com/idvorkin/context-grabber/commit/d5095e8); the tile's picture, the raccoon posting a letter (#395): [3efd0b8](https://github.com/idvorkin/context-grabber/commit/3efd0b8), verified by `scripts/native/test-tile-art.sh` (host: transparent, square, filling the tile) and by eye on light and dark; the phone in the next build turn; #673: the card's field is headed *Message*, in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3)
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305), [#395](https://github.com/idvorkin/context-grabber/issues/395) (the tile's picture), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*)
- **Spec:** [Share into Grabber Native, and Larry's inbox](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who comes across things worth talking about all day
- **I want to** share a link, some text or a photo from any app to Grabber Native, with a message
- **so that** it is kept for Larry the moment I see it, even with no signal

#### Acceptance Criteria:
- **Scenario:** Sharing from three apps in aeroplane mode
- **Given:** the phone is in aeroplane mode
- **When:** I share a Safari link, a Notes text and a Photos image to *Grabber Native*, adding a message to one and tapping *Add to Inbox* (*Start a chat* since #438, story 275) each time
- **Then:** each card closes at once, the Inbox lists the three newest first with what each is, the message, the link's site and when, the Inbox tile (the raccoon posting a letter) counts three not yet sent, a swipe deletes one and the count follows, and when I next open the app the log has an `inbox` added line for each with its kind and size but never its content

---

### User Story 039:

- **Summary:** What is in my Inbox reaches Larry, once each
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); verified by `InboxTests` (host: the request per cockpit#63 with the Cockpit's Origin and no token, every answer class, a HEIC as JPEG, an image over the cap made smaller, oldest first and stopping at the first unreachable, an unreadable image refused without asking, a fixture never sent; an item deleted while the send is out is not sent, in [8589513](https://github.com/idvorkin/context-grabber/commit/8589513)); a share made while a send is out goes in one more pass when it ends, in [3bf50ec](https://github.com/idvorkin/context-grabber/commit/3bf50ec); a send over the tailnet from the phone still for Igor; since #438 an item goes to the Cockpit's chat, not its inbox (stories 274, 275); since context-grabber-gp7, one send at a time and the extra pass for a share made meanwhile are `InboxOutboxTests` (host, a held transport); the host test wait was fixed in [33f5b7d8](https://github.com/idvorkin/context-grabber/commit/33f5b7d8). On the host, a 500 ms delay before the second request reproduced the failure with the original wait. The revised test passed with the same delay. A forced one-second timeout reported two of five requests. All 25 repeats of `InboxOutboxTests` passed, and `just test` passed.
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305), bead context-grabber-9lbn (the host test failed under load)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client with things waiting in the Inbox
- **I want to** have them reach Larry's inbox on their own when the phone can reach the Cockpit
- **so that** Larry sees what I shared, the message and when, without me sending anything

#### Acceptance Criteria:
- **Scenario:** Back on the tailnet
- **Given:** three items wait in the Inbox, one of them a HEIC photo
- **When:** I open Grabber Native with the Cockpit reachable
- **Then:** each goes to Larry once, oldest first, and reads *sent to Larry* with the time, the photo arrives as a JPEG, and the log has an `inbox` sent line for each with the Cockpit's answer

---

### User Story 260:

- **Summary:** An item Larry's inbox refuses says why and is never resent
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); verified by `InboxTests` (host: a 4xx answer recorded as refused with the Cockpit's reason and not sent again, an unreadable image refused without asking); the copyable reason on the phone still for Igor; a 408 or 429 no longer counts as refused in [8bdd0381](https://github.com/idvorkin/context-grabber/commit/8bdd0381) (#1452, story 261): host `ChatTests`
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client with something in the Inbox the Cockpit cannot take
- **I want to** see the Cockpit's reason, copyable, instead of it trying forever
- **so that** I can fix it or delete it, and nothing else waits behind it

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses an item
- **Given:** an item waits in the Inbox that the Cockpit will answer with a 4xx that says the item is wrong (too big,
  an unreadable image), not one that says to try later (a timeout reading the upload, or too many at once)
- **When:** I open Grabber Native with the Cockpit reachable
- **Then:** the item reads *Larry's inbox refused it* with the Cockpit's reason, copyable, it is not sent again on later opens, the items after it still go, and the log has an `inbox` refused line with the status and the reason

---

### User Story 261:

- **Summary:** With the Cockpit out of reach, the Inbox waits for the next open
- **Status:** native app only: implemented in [99b308e](https://github.com/idvorkin/context-grabber/commit/99b308e); #406's wording and the failed-send regression in [7efc955](https://github.com/idvorkin/context-grabber/commit/7efc955); verified by `InboxTests` (host: no answer or a 5xx leaves the item waiting and stops the send, oldest first; a transport failure retains the item and a later success sends it once); off the tailnet on the phone still for Igor; a 408 or 429 on a send waits rather than reads refused (#1452) in [8bdd0381](https://github.com/idvorkin/context-grabber/commit/8bdd0381): host `ChatTests` testATimeoutOrBusyAnswerWaitsRatherThanRefuses and testATimedOutUploadWaitsWithoutHoldingUpTheRestButTooManyStopsThem (rung 1); a slow upload on the phone not yet
- **Issues:** [#305](https://github.com/idvorkin/context-grabber/issues/305), [#406](https://github.com/idvorkin/context-grabber/issues/406), [#1452](https://github.com/idvorkin/context-grabber/issues/1452) and [#1453](https://github.com/idvorkin/context-grabber/issues/1453) (a 408 on a photo's upload read as refused, and the photo was lost)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client away from the tailnet
- **I want to** have what I shared wait, not fail
- **so that** it reaches Larry by itself once the phone can reach the Cockpit again

#### Acceptance Criteria:
- **Scenario:** Off the tailnet
- **Given:** three items wait in the Inbox
- **When:** I open Grabber Native with the Cockpit unreachable or answering 5xx
- **Then:** all three stay *Not sent yet*, the log has one `inbox` failed line with the reason and the rest of that send waits, and on the next open with the Cockpit reachable they go, oldest first

- **Scenario:** The Cockpit timed out reading a photo (#1452)
- **Given:** a photo waits in the Inbox, and the Cockpit answers its upload with 408 (it gave up waiting for the
  body, as a 2.2 MB photo on a slow link did on 2026-11-25) or 429 (too many at once)
- **When:** it is sent
- **Then:** it stays *Not sent yet*, never *Larry refused it*, and goes again with the next send; no automatic report
  is filed for it, and the log has the `chat` failed line with the status and the reason
- **And:** after a 408 the items behind it still go in that send, so one photo that keeps timing out never holds up
  the rest; after a 429 the rest of that send waits, like an unreachable Cockpit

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

### User Story 269:

- **Summary:** My Inbox waits offline and sends itself when the network returns
- **Status:** native app only: implemented in [7efc955](https://github.com/idvorkin/context-grabber/commit/7efc955); the retry on a path change after a failed send (Codex on #409) in [22c36ef](https://github.com/idvorkin/context-grabber/commit/22c36ef), and for a change that came while the failing send was out in [77d67d6](https://github.com/idvorkin/context-grabber/commit/77d67d6); a network that comes up on demand (an on-demand VPN) counts as available in [4be2267](https://github.com/idvorkin/context-grabber/commit/4be2267); verified by `InboxSendPolicyTests` and `InboxTests` with the full `just test` (host); the offline line and the send on the network's return on the phone not yet; #565, a failed send tried again on its own while the app is open (30 s doubling to 5 min) in [5a76646](https://github.com/idvorkin/context-grabber/commit/5a76646), verified by `InboxSendPolicyTests` (host) and a simulator build; the `inbox` backoff line on the phone not yet; #633, a refused file goes again on *Send again* in [e149294](https://github.com/idvorkin/context-grabber/commit/e149294), verified by `ChatFileTests` (host); since context-grabber-gp7, the send's timing (waiting for the first path reading, offline skipped, the network's return, a new route's half-second retry, the backoff's 30 s then 60 s and what stops it) is `InboxOutboxTests` (host, an injected clock, timers and transport)
- **Issues:** [#406](https://github.com/idvorkin/context-grabber/issues/406), [#565](https://github.com/idvorkin/context-grabber/issues/565), [#633](https://github.com/idvorkin/context-grabber/issues/633)
- **Spec:** [Share into Grabber Native, and Larry's inbox — phase 2](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client sharing things away from a network
- **I want to** see that my items have not been sent and have them send when I am back online
- **so that** I trust they are kept without remembering to reopen the app

#### Acceptance Criteria:
- **Scenario:** The network returns with the app running
- **Given:** items wait in the Inbox after losing the network or failing to reach the Cockpit, each reads *Not sent yet* and the tile counts them; while the phone is offline the screen quietly says “No network — these go to Larry when you're back online” without attempting a send
- **When:** the network returns while the app is running, including a tailnet reconnect after a failed send while Wi-Fi or cellular stayed available
- **Then:** the offline line disappears if shown and waiting items send automatically without overlapping sends; a network that comes up on demand (an on-demand VPN) counts as available, so the send is tried and no offline line shows; after a failure (or during the send that then fails), a changed interface or metered/constrained access retries once after a burst settles for half a second, identical updates and an empty Inbox never retry; a failed send leaves its item waiting and counted, and the log records `inbox` offline_skipped, network_back and network_changed events as applicable

- **Scenario:** The Cockpit is away while the app stays open (#565)
- **Given:** the phone is online but the Cockpit is not answering, and a message waits after a send that did not get through
- **When:** the app stays open
- **Then:** the message is tried again on its own after 30 seconds, then a minute, two, four, and every five minutes after that, each wait logged as an `inbox` backoff line; the wait starts over after a send gets through, and the tries stop once nothing waits or the phone goes offline; a refused message is never tried again on its own (a file goes again on *Send again*, story 488)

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

### User Story 275:

- **Summary:** A share with *New chat* ticked starts its own thread with Larry
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: a new thread's title from the note, the text, the link's site or *Photo, <date>*; one `POST /chat` with the item's id), a share itself not yet made on any rung; sharing from Safari on the phone not yet. #587: a new thread is now the card's ticked *New chat* row rather than every share, in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); the tick is the card's own state, not yet seen on any rung, on the phone still for Igor; #673: the card's field is headed *Message*, in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3)
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*)
- **Spec:** [Chat with Larry in Grabber Native](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who shares things worth talking about all day
- **I want to** have a share with *New chat* ticked become its own conversation
- **so that** Larry and I can talk about it on its own thread

#### Acceptance Criteria:
- **Scenario:** Sharing a link
- **Given:** I share a Safari link to *Grabber Native* with the message "worth a read"
- **When:** I tap *Start a chat*
- **Then:** the card closes at once, Chat lists a thread titled "worth a read" under *Not sent yet* until it reaches the Cockpit, and then as a thread whose first message is the link and the message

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

### User Story 277:

- **Summary:** What I shared before Chat is still there, under Earlier shares
- **Status:** native app only: implemented in [ff6e3b8](https://github.com/idvorkin/context-grabber/commit/ff6e3b8); verified by `ChatTests` (host: an item sent before Chat, and a file from before Chat with no thread fields, read as an earlier share); on the phone with its real Inbox not yet
- **Issues:** [#438](https://github.com/idvorkin/context-grabber/issues/438)
- **Spec:** [Chat with Larry in Grabber Native — What was in the Inbox](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client with things already in the Inbox when Chat arrives
- **I want to** find them, and have the unsent ones go on as chats
- **so that** nothing shared before the change is lost

#### Acceptance Criteria:
- **Scenario:** The first launch with Chat
- **Given:** the Inbox held two items already sent to Larry's inbox and one not yet sent
- **When:** I open Chat
- **Then:** the unsent one goes out as a new thread, and the two sent ones are under *Earlier shares (2)* at the bottom, read-only, each removable with a swipe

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
- **Given:** a thread is open, nothing is recording, and the row is visible under the rules in [story 1716](#user-story-1716)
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

### User Story 307:

- **Summary:** Archive a chat with a swipe, and undo it
- **Status:** native app only: implemented in [61e7f30](https://github.com/idvorkin/context-grabber/commit/61e7f30), a list read racing an archive in [88a194c](https://github.com/idvorkin/context-grabber/commit/88a194c), reading a thread no longer un-archiving it in [efd55da](https://github.com/idvorkin/context-grabber/commit/efd55da); verified by host tests (`ChatTests`: the archived field, the request, the answers) and the simulator (`ChatArchiveUITests` against the fake Cockpit); the simulator not re-run since the request gained its `Content-Type` in [9ff3ded](https://github.com/idvorkin/context-grabber/commit/9ff3ded); against the real Cockpit on the iPad not yet; bead `context-grabber-t8i`: the row moving at once, a refusal putting it back, Undo and the five seconds, and a list read racing a change are `ChatArchiverTests` (host, run on Linux), with the real swipe and Undo kept in `ChatArchiveUITests`; since [a1bc4765](https://github.com/idvorkin/context-grabber/commit/a1bc4765) the `ChatArchiverTests` host tests wait for each request and each five-second wait on a signal from their fakes, not a count of yields (bead context-grabber-lzhm), verified on the host: with every request held back 50 ms in order, the old waits failed 15 of 34 tests and the new ones passed all 34.
- **Issues:** [#589](https://github.com/idvorkin/context-grabber/issues/589), [#591](https://github.com/idvorkin/context-grabber/issues/591), bead context-grabber-lzhm (the host tests counted yields and could race a loaded host)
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

### User Story 495:

- **Summary:** The share card offers my recent chats beside New chat
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); verified by `ShareThreadsTests` (host: five live chats, the pinned one first, Done and archived left out, read from the chat route) and `ShareCardUITests` (simulator: the fake's pinned chat is listed on a Safari link's card with *New chat* still the choice; [#1620](https://github.com/idvorkin/context-grabber/issues/1620)); the five-chat limit and order are not checked on screen, and a share from Safari on the phone is still for Igor
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing something that belongs to a conversation already going
- **I want to** see my recent chats on the share card
- **so that** I can pick the one it belongs to instead of opening another thread

#### Acceptance Criteria:
- **Scenario:** The card with the Cockpit in reach
- **Given:** I have eight live chats, the always-on one among them, plus a Done chat and an archived one
- **When:** I share a Safari link to *Grabber Native*
- **Then:** the card shows *New chat* ticked and five chats below it, the always-on one first and then newest activity, each with its title and age, and neither the Done nor the archived chat

---

### User Story 496:

- **Summary:** A share goes into the chat I pick, once
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); verified by `ShareThreadsTests` (host: a link and a picture go to that thread's path with the note and the item's id, and no title); the app and the extension build for the simulator; simctl cannot drive a share sheet, so picking a chat on the card and the message landing in the real Cockpit are still for Igor on the phone; #673: the card's field is headed *Message*, in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3)
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who picked a recent chat on the share card
- **I want to** have the shared thing land as that chat's next message
- **so that** Larry reads it in context and no extra thread appears

#### Acceptance Criteria:
- **Scenario:** Sending a link into a chat
- **Given:** the card lists my chat "Should the phone chat poll?" and I wrote the message "worth a read"
- **When:** I tap that chat, then *Send*
- **Then:** the card closes at once, and the app sends one message into that chat holding the link and the message, with no new thread; while it waits it reads *Not sent yet* in the thread, and resending after a lost answer still makes one message

---

### User Story 497:

- **Summary:** With the Cockpit out of reach, the card offers New chat alone and says why
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7), with Retry in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048) and immediate failure display in [bbc365d80](https://github.com/idvorkin/context-grabber/commit/bbc365d80). `ShareThreadsTests` covers failure responses and timeouts on the host. `ShareCardUITests` exercised Retry after a 502 for a Safari link on iPhone 17 and iPad Pro 11-inch simulators. Aeroplane mode, text, picture and file shares on screen, and devices remain unverified.
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587), [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing in aeroplane mode or off the tailnet
- **I want to** still share at once and know why my chats are not listed
- **so that** nothing I share waits on the network and a missing list is not a mystery

#### Acceptance Criteria:
- **Scenario:** The list cannot be read
- **Given:** the Cockpit does not answer, or answers with an error
- **When:** the card's chat list request fails
- **Then:** the card immediately offers *New chat* alone with a selectable reason and *Copy* beside *Retry*, even if the shared item is still loading. Once the item is ready, *Start a chat* closes the card at once and keeps the share on the phone.

---

### User Story 498:

- **Summary:** A share into a chat the Cockpit no longer has stays visible and says why
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7); verified by `ShareThreadsTests` (host: a 404 is refused once and never resent, and the list keeps what no thread could show); `ChatNewThreadUITests` still pass on the simulator against the fake Cockpit with the list's wider rule; the row for a gone chat is not yet seen on any rung, on the phone still for Igor
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who shared into a chat that has since gone
- **I want to** see that the share was refused and why
- **so that** it does not disappear into a thread I can never open

#### Acceptance Criteria:
- **Scenario:** The chat has gone
- **Given:** a share waits on the phone for a chat the Cockpit no longer lists
- **When:** the app sends it and the Cockpit answers that it has no such chat
- **Then:** Chat's list shows it under *Not sent yet* with *Larry refused it* and the reason, copyable, it is not sent again, and a swipe deletes it

---

### User Story 499:

- **Summary:** The card never waits for the list, and the list never moves my choice
- **Status:** native app only: implemented in [c362df7](https://github.com/idvorkin/context-grabber/commit/c362df7), with the *Message* label in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3) and the typing and selection behavior covered in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048). `ShareCardStateTests` covers Send independence and selection on the host. `ShareCardUITests` exercised typing and selection with a four-second list delay for a Safari link on iPhone 17 and iPad Pro 11-inch simulators. Text, picture and file shares on screen and devices remain unverified.
- **Issues:** [#587](https://github.com/idvorkin/context-grabber/issues/587), [#673](https://github.com/idvorkin/context-grabber/issues/673) (the card's *Message*), [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing in a hurry
- **I want to** send as soon as I have the thing on the card, whatever the list is doing
- **so that** a slow Cockpit neither holds me up nor sends my share somewhere I did not choose

#### Acceptance Criteria:
- **Scenario:** The list arrives late
- **Given:** the card is open with *New chat* ticked and the Cockpit has not answered yet
- **When:** the recent chats arrive while I write my message
- **Then:** my words and cursor stay in *Message* and *New chat* stays ticked until I tap something else. Once the shared item is ready, tapping *Start a chat* starts a new chat even while the list is pending.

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

### User Story 543:

- **Summary:** The share card's field says Message
- **Status:** native app only: implemented in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3); verified by the iPhone 17 simulator build of the app and the extension (it compiled; nothing was run then) and since [#1620](https://github.com/idvorkin/context-grabber/issues/1620) by `ShareCardUITests` (simulator: a Safari link's card takes the words in the field named *Message*); the *Optional* placeholder, VoiceOver and a share from Safari on the phone are still for Igor
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673)
- **Spec:** [Chat with Larry in Grabber Native — Sharing in](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page to a chat
- **I want to** see the card's field called *Message*
- **so that** I know what I write lands as a chat message, not a note kept somewhere

#### Acceptance Criteria:
- **Scenario:** Opening the card
- **Given:** I am reading a page in Safari
- **When:** I share it to *Grabber Native*
- **Then:** the card's field is headed *Message* with *Optional* inside it, VoiceOver reads it as *Message*, and the word *note* is nowhere on the card

---

### User Story 544:

- **Summary:** A shared link reaches the message whole, down every path of the card
- **Status:** native app only: implemented before this issue, checked and instrumented in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3); verified by `ShareLinkTests` (host: new chat and a picked chat, with and without words, the whole request body, query and fragment kept, a long message cut only in the title, the log line holding neither link nor words); a share from Safari reaching Larry on the phone still for Igor, the `chat` line's link_in_message settling it
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673)
- **Spec:** [Chat with Larry in Grabber Native — The shared link on the message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sending a page to Larry
- **I want to** have the link to the page on the message every time
- **so that** Larry can go back to the page I meant, whatever else I wrote

#### Acceptance Criteria:
- **Scenario:** One link, each way out of the card
- **Given:** a page shared from Safari at an address with a query and a fragment
- **When:** I send it to *New chat* and then to a picked chat, each with and without a message
- **Then:** all four messages start with the whole address exactly as shared, my words after it when there are any, and the log's `chat` line says link_in_message: true and holds neither the address nor my words

---

### User Story 545:

- **Summary:** The card finds the link however the other app hands it over
- **Status:** native app only: implemented in [48534a3](https://github.com/idvorkin/context-grabber/commit/48534a3); verified by `ShareLinkTests` (host, with real item providers; three of its tests failed against the card's old logic: a file before the link, a link as words or bytes, and a provider made from a URL answering with bytes on the Mac; also a link as plain words behind a picture or a text, and behind an email address; a link as marked-up text behind a picture, a text or an email address, also driven through the real card source on the Mac); what apps really hand over on the phone not yet seen, the `inbox` added line's share_types will show it
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673)
- **Spec:** [Chat with Larry in Grabber Native — The shared link on the message](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing from an app that hands links over its own way
- **I want to** get the link all the same
- **so that** the card never says it can't read a share that had a link in it

#### Acceptance Criteria:
- **Scenario:** A file attachment ahead of the link
- **Given:** an app shares a file first and a web link after it
- **When:** the card opens
- **Then:** the card previews the web link, the message carries it, and the `inbox` added line's share_types names what the app offered

- **Scenario:** A link as words, behind something else
- **Given:** an app shares a picture or a line of text first, and after it a web link as plain words or as marked-up text whose words are the link
- **When:** the card opens
- **Then:** the card previews the web link and the message carries it

- **Scenario:** An address that is not a web link
- **Given:** an app shares an email address first and a web link after it
- **When:** the card opens
- **Then:** the card previews the web link and the message carries it; shared with no web link, the email address is the link as before

---

### User Story 546:

- **Summary:** Speaking a message on the share card
- **Status:** changed 2026-11-22 (#1135): the card's own mic button is gone, since iOS refused the share extension the microphone on every tap (the iPad, 2026-11-11 and twice on 2026-11-22, both permissions allowed), and the keyboard's dictation key speaks the message, in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); verified by the host rung (`just native-test`: format and lint, the card is not compiled there) and the simulator rung's Xcode build of the share extension; speaking with the keyboard's key on the phone not yet. Before: native app only: a mic button on the card's *Message* field, the problem report's dictation, implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet: Apple's guidance is that an app extension cannot use the microphone (an iMessage app excepted), so the first tap on the phone settles whether it can. Stopping, sending, cancelling and a refusal are stories 555–558
- **Issues:** [#673](https://github.com/idvorkin/context-grabber/issues/673), [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135) (the card's mic: *Voice input could not start*, avfaudio error 2003329396, on every tap)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page with my hands full
- **I want to** say my message on the card instead of typing it
- **so that** what I think about the page goes with it without typing

#### Acceptance Criteria:
- **Scenario:** Saying the message
- **Given:** the share card is open on a page from Safari
- **When:** I tap the keyboard's dictation key in the *Message* field and speak
- **Then:** my words appear in the *Message* field after anything I typed, and nothing is sent until I tap *Start a chat* or *Send*; the field has no mic button of its own, and the card never asks for the microphone or speech recognition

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

### User Story 555:

- **Summary:** Stopping the share card's dictation
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** a tap on the stop button to end the recording
- **so that** I can read and fix the message before it goes

#### Acceptance Criteria:
- **Scenario:** Stopping
- **Given:** the card is listening
- **When:** I tap the stop button
- **Then:** the last words settle in the field, the mic button comes back, and the field takes typing again

---

### User Story 556:

- **Summary:** Sending from the share card while it listens
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** *Start a chat* or *Send* to work while the card is still listening
- **so that** I do not have to stop the recording first

#### Acceptance Criteria:
- **Scenario:** Sending while it listens
- **Given:** the card is listening and some words are in the field
- **When:** I tap *Start a chat* or *Send*
- **Then:** the share goes with the words heard so far, the recording stops, and the card closes

---

### User Story 557:

- **Summary:** Closing the share card while it listens
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** *Cancel*, or a swipe down, to stop the recording
- **so that** nothing keeps listening after the card has gone

#### Acceptance Criteria:
- **Scenario:** Cancelling while it listens
- **Given:** the card is listening
- **When:** I tap *Cancel* or swipe the card away
- **Then:** the recording stops, the card closes and nothing is kept

---

### User Story 558:

- **Summary:** The share card says why it cannot listen
- **Status:** removed 2026-11-22 with the card's mic button (#1135: iOS refused the share extension the microphone on every tap, so it never listened), in [a56ca99e](https://github.com/idvorkin/context-grabber/commit/a56ca99e); the keyboard's dictation key speaks the message (story 546). Before: native app only: implemented in [92850cd9](https://github.com/idvorkin/context-grabber/commit/92850cd9) and [9b5a4d07](https://github.com/idvorkin/context-grabber/commit/9b5a4d07); host `just native-test` (format and lint only: the card is not compiled there) and the simulator rung's Xcode build of the branch, the share extension included, against BugKit 0.3.12; speaking on the phone not yet
- **Issues:** [#793](https://github.com/idvorkin/context-grabber/issues/793), [#1135](https://github.com/idvorkin/context-grabber/issues/1135)
- **Spec:** [Chat with Larry in Grabber Native — Speaking on the card](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client speaking a message on the share card
- **I want** a copyable line when the card cannot listen
- **so that** one paste shows what stopped it, and I can still type the message

#### Acceptance Criteria:
- **Scenario:** The phone will not let the card listen
- **Given:** a permission is off, or iOS refuses the card the microphone
- **When:** I tap the mic button
- **Then:** a line under the field says what stopped it, with a *Copy error* button whose copy names where it stopped, the build and both permissions' state, and I can still type the message and send it

---

### User Story 559:

- **Summary:** The share card recommends the chat this link started
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: a link sent as a new chat is remembered with the chat it started, that chat is recommended for the same link and listed first within the five, even from past the fifth place, and the `offered` log field names it); the card is not compiled on the host, and simctl cannot drive a share sheet, so the row on the card is not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page again with a second thought
- **I want to** have the chat my first share of that link started recommended on the card
- **so that** the follow-up lands where Larry already has the page instead of in a twin chat

#### Acceptance Criteria:
- **Scenario:** Sharing the same link again an hour later
- **Given:** an hour ago I shared a Safari link as a new chat, the app sent it, and that chat is still live
- **When:** I share the same link to *Grabber Native* again
- **Then:** that chat is the first row under *New chat*, above the always-on chat, with *Same link* under its title, *New chat* is still ticked, and one tap on the row then *Send* puts the share in that chat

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

### User Story 740:

- **Summary:** The same page is recognised however the other app dressed its address
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: `http` and `https`, capitals in the site, `www.`, a trailing slash, a `#` part, the order after the `?` and tracking tags all give one page; another path, port, site, `?v=` or `#/` route gives another, and `si` is a tag only on YouTube and Spotify); not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a page from an app that tags its links
- **I want to** have the card recognise the page I already shared whatever was added to its address
- **so that** a tracking tag or a trailing slash does not hide the chat it belongs to

#### Acceptance Criteria:
- **Scenario:** The second share carries tracking tags
- **Given:** a live chat I started an hour ago from `https://idvork.in/eulogy`
- **When:** I share `http://www.idvork.in/eulogy/?utm_source=share#roles`
- **Then:** the card recommends that chat, where sharing `https://idvork.in/eulogy/roles` would recommend none

---

### User Story 741:

- **Summary:** A link's chat is recommended for eight hours, and only while it is live
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: a chat started eight hours ago is recommended and one a little older is not; a Done or gone chat is not; the phone's note of a start is not read past eight hours and is dropped the next time the app comes to the front; text, a picture and an unread list recommend nothing); not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing a link I shared yesterday
- **I want to** be offered a fresh chat once the old one has gone cold or been closed
- **so that** a new look at a page is not steered into yesterday's conversation

#### Acceptance Criteria:
- **Scenario:** The chat is older than eight hours
- **Given:** a chat I started from a link nine hours ago, still live
- **When:** I share the same link again
- **Then:** the card shows *New chat* and my recent chats as usual, no row is marked *Same link*, and no line says why

---

### User Story 742:

- **Summary:** Of several chats one link started, the newest live one is recommended
- **Status:** native app only: implemented in [4de55fa](https://github.com/idvorkin/context-grabber/commit/4de55fa); verified by `ShareSameLinkTests` (host: of three chats from one link the most recently started live one is chosen, a newer Done one passed over); not yet seen on the simulator or the phone
- **Issues:** [#794](https://github.com/idvorkin/context-grabber/issues/794)
- **Spec:** [Chat with Larry in Grabber Native — The chat this link already started](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client who started more than one chat from the same link today
- **I want to** have only the latest of them recommended
- **so that** the card points at the conversation I am most likely still in

#### Acceptance Criteria:
- **Scenario:** Two chats from one link
- **Given:** I started a chat from a link five hours ago and another from the same link two hours ago, both live
- **When:** I share that link again
- **Then:** the chat from two hours ago is the first row and the only one marked *Same link*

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
- **Then:** that chat's row shows under a copyable problem naming the search and the 502; with no chat and no ask matching at all the list says *No chats match.* ([story 2055](#user-story-2055)); emptying the box brings back the list, its *All*/*New* choice and *Decisions* as they were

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

### User Story 1717:

- **Summary:** Grabber on the Apple Watch opens on the chats
- **Status:** built in 6f985495d and 532b1eb8f, its icon in 735e1b13c; the Chats screen verified on the watchOS simulator; the icon verified in the watchOS simulator build's bundle (CFBundleIcons names AppIcon, with the 1024 rendition), its look on the app grid and app list needs Igor's wrist; the full live and Done lists from the iPhone need a paired check (bead context-grabber-16dt) and Igor's wrist; rows without their time since in 3f6e2e83b (bead context-grabber-1c0o), the app built and launched on the watchOS simulator (a headless watch simulator can't scroll to show a whole row), the rows' look needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599), bead context-grabber-yzxr (no icon on the watch)

#### Use Case:
- **As** Igor, with Grabber on my iPhone and an Apple Watch paired
- **I want to** open Grabber on my wrist and see my chats with Larry in the iPhone's order
- **so that** I can follow a conversation without taking out the phone

#### Acceptance Criteria:
- **Scenario:** Opening Grabber on the watch
- **Given:** Grabber on my iPhone and my paired watch, with the iPhone nearby and able to reach the Cockpit
- **When:** I open Grabber from the watch's app grid or app list
- **Then:** its icon there is the same as on my iPhone, never a blank circle, and its first screen lists all Cockpit
  threads from the iPhone's *All* view in the same order, pinned first, then newest first, with finished and archived threads under *Done*. Rows show the title and the last speaker when a
  message exists, with no time since (bead context-grabber-1c0o), and an unread mark when applicable.

### User Story 1718:

- **Summary:** A thread's last messages on the wrist
- **Status:** built in 62421c18b, its *Reply* in 637fbbaf3 (story 1719); host-tested (WatchMessagesTests) and previewed; reading a real thread through the iPhone needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, on my Apple Watch
- **I want to** open a thread and read its last messages
- **so that** I know where the conversation stands

#### Acceptance Criteria:
- **Scenario:** Opening a thread
- **Given:** the Chats list on the watch
- **When:** I tap a thread
- **Then:** its last messages (about ten) show oldest at the top and newest at the bottom, scrolled to the newest, each saying who wrote it, long ones wrapped, with *Reply* below

### User Story 1719:

- **Summary:** Replying to Larry by voice from the wrist
- **Status:** built in 637fbbaf3; the states host-tested (WatchOutboxTests) and previewed; dictation and the reply reaching the Cockpit needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, reading a thread on my Apple Watch
- **I want to** reply by speaking
- **so that** I can answer Larry without the phone

#### Acceptance Criteria:
- **Scenario:** Dictating a reply
- **Given:** a thread open on the watch, with the iPhone nearby and able to reach the Cockpit
- **When:** I tap *Reply*, speak, and tap Done
- **Then:** my reply shows in the thread at once, marked as sending, then as sent; it appears on the iPhone and in the Cockpit as my message, as if typed on the iPhone

### User Story 1720:

- **Summary:** Answering a decision with one tap on the wrist
- **Status:** built in 8b7ab2dd6; the answer rule host-tested (WatchDecisionsTests) and previewed; answering for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with decisions waiting in my Inbox
- **I want to** answer an open ask on my watch with one tap
- **so that** Larry isn't left waiting for me to reach the phone

#### Acceptance Criteria:
- **Scenario:** Answering an ask
- **Given:** an open ask showing its options on the watch, with the iPhone and the Cockpit reachable
- **When:** I tap an option
- **Then:** the ask is answered with that option, and it leaves the list on the watch, the iPhone and the Cockpit

### User Story 1721:

- **Summary:** The watch falls back to the iPhone on its own
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, using Grabber on my Apple Watch
- **I want to** keep using it when my direct endpoint fails
- **so that** I never have to choose a way

#### Acceptance Criteria:
- **Scenario:** The direct endpoint can't serve
- **Given:** the watch has a direct endpoint that doesn't answer, gives something other than the Cockpit's reply, or rejects the key; and my iPhone is nearby and reaches the Cockpit
- **When:** I open Grabber on the watch
- **Then:** the chats load through the iPhone and the screen looks as it always does

### User Story 1722:

- **Summary:** A decision notification opens that ask on the wrist
- **Status:** built in 8b7ab2dd6; the alert's ask id host-tested (WatchDecisionsTests); a mirrored alert's tap needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, wearing my Apple Watch while my iPhone is put away
- **I want to** tap a "New decision" notification on the watch and land on that ask
- **so that** I can answer it right there

#### Acceptance Criteria:
- **Scenario:** Tapping a mirrored notification
- **Given:** a "New decision" alert for an open ask mirrored from my iPhone to my watch, with the iPhone and the Cockpit reachable
- **When:** I tap it on the watch
- **Then:** Grabber opens on the watch directly on that ask, with its options, with no other screen first

### User Story 1766:

- **Summary:** On the watch, a tap aimed at the last decision never answers the one a tapped alert put in its place
- **Status:** implemented in [8cfdf8db](https://github.com/idvorkin/context-grabber/commit/8cfdf8db); `WatchTapGuardTests` passed on the host (rung 1) and the watch app builds for the watchOS simulator; the swap under a finger needs Igor's wrist (an alert can't be tapped on a watch simulator from the command line)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** context-grabber-sczt

#### Use Case:
- **As** Igor, about to tap an option on a decision on my watch
- **I want to** a tap that lands just as a tapped alert puts another decision on the screen to do nothing, and to feel that it did nothing
- **so that** one tap never records a decision I didn't see, as on the iPhone (story 1763)

#### Acceptance Criteria:
- **Scenario:** A tapped alert swaps the decision under my finger
- **Given:** a decision's options on my watch
- **When:** I tap a "New decision" alert for another decision, and my tap on an option lands within 0.6 seconds of the new decision appearing
- **Then:** nothing is answered, the options dim briefly and my wrist gets a light tap, and a tap on the new decision's option after that moment answers it

### User Story 1771:

- **Summary:** On the watch, a decision that comes back to the ask screen answers the first tap
- **Status:** implemented in [8cfdf8db](https://github.com/idvorkin/context-grabber/commit/8cfdf8db); `WatchTapGuardTests.testTheSameDecisionComingBackIsReadyAtOnce` passed on the host (rung 1)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** context-grabber-sczt

#### Use Case:
- **As** Igor, opening a decision on my watch that I've already seen there
- **I want to** its options to answer my first tap
- **so that** the guard against a swapped decision (story 1766) never drops a tap on one that didn't change

#### Acceptance Criteria:
- **Scenario:** The same decision comes back
- **Given:** a decision I last saw on the watch's ask screen
- **When:** it opens on that screen again, from *Decisions* or its alert
- **Then:** its options answer the first tap, with no wait

### User Story 1723:

- **Summary:** Installing Grabber on the iPhone puts it on the watch
- **Status:** built in 6f985495d; the watch app is embedded in the iOS build with the iPhone's build number (simulator build, and a keyed archive at build 4310); installing from /builds needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with an Apple Watch paired to my iPhone
- **I want to** get Grabber on the watch with the phone's install
- **so that** I never install it twice

#### Acceptance Criteria:
- **Scenario:** Installing from /builds
- **Given:** my watch paired, with the iPhone nearby
- **When:** I install Grabber on the iPhone from /builds
- **Then:** Grabber is on the watch without a separate install, with the same build number as the iPhone

### User Story 1724:

- **Summary:** Pulling down refreshes the watch's chats
- **Status:** built in 6f985495d; the watchOS pull gesture and refresh against the iPhone need a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, looking at my chats on my Apple Watch
- **I want to** refresh the list
- **so that** I know it's current

#### Acceptance Criteria:
- **Scenario:** Pulling to refresh
- **Given:** the Chats list on the watch, with the iPhone and the Cockpit reachable, and a new message available
- **When:** I pull down from the top and release, including when the list is empty
- **Then:** the list matches the iPhone's chat list as it is now

### User Story 1725:

- **Summary:** Replying without speaking from the wrist
- **Status:** built in 637fbbaf3; the quick replies and scribble previewed; sending one needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, reading a thread on my Apple Watch where I can't speak
- **I want to** reply by scribble or a quick reply
- **so that** I can answer quietly

#### Acceptance Criteria:
- **Scenario:** Sending a quick reply or scribble
- **Given:** the watch's reply input open, offering scribble and quick replies (Yes, No, Later, Thanks)
- **When:** I pick a quick reply or finish a scribble
- **Then:** it is sent as my message, just as a dictated reply is

### User Story 1726:

- **Summary:** A wrist reply waits on the iPhone while the Cockpit is away
- **Status:** built in 637fbbaf3; waiting host-tested (WatchOutboxTests); the iPhone holding it off the Cockpit needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, replying from my Apple Watch
- **I want to** have the iPhone hold a reply the Cockpit can't take yet
- **so that** I don't have to send it again

#### Acceptance Criteria:
- **Scenario:** The iPhone is near but the Cockpit can't be reached
- **Given:** a thread open on the watch, no direct endpoint (or one that doesn't answer), and the iPhone nearby and unable to reach the Cockpit
- **When:** I send a reply
- **Then:** it shows as waiting on the iPhone, and goes by itself once the iPhone reaches the Cockpit
- **And:** while it waits, opening its thread with the iPhone out of reach still shows it as waiting
- **And:** if I delete it on the iPhone before it goes, it is never sent, and the watch says "Not sent: Deleted on the iPhone" when the thread next opens with the Cockpit in reach

### User Story 1727:

- **Summary:** A reply made out of reach says it couldn't send
- **Status:** built in 637fbbaf3; "Couldn't send" with Retry host-tested (WatchOutboxTests) and previewed; out of reach for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, replying on my Apple Watch with no way to the Cockpit
- **I want to** be told my reply didn't go and keep its words
- **so that** I can send it later without saying it again

#### Acceptance Criteria:
- **Scenario:** Replying out of reach
- **Given:** a thread open on the watch, no direct endpoint (or one that doesn't answer), and my iPhone out of reach
- **When:** I send a reply
- **Then:** it shows in the thread marked "Couldn't send", with *Retry*, and stays there while Grabber stays running on the watch

### User Story 1728:

- **Summary:** Retrying a wrist reply posts it once
- **Status:** built in 637fbbaf3; Retry keeps the id (WatchOutboxTests) and the phone never adds an id it holds; posting once for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with a reply marked "Couldn't send" on my Apple Watch
- **I want to** retry it without doubling it
- **so that** Larry reads it once

#### Acceptance Criteria:
- **Scenario:** Retrying a reply
- **Given:** a reply marked "Couldn't send", whether or not it had got through either way, and a way to the Cockpit again (the direct endpoint, or the iPhone)
- **When:** I tap *Retry*
- **Then:** the message is in the thread exactly once, and the watch marks it sent

### User Story 1729:

- **Summary:** A decision shows its options on the wrist
- **Status:** built in 8b7ab2dd6; order and marks host-tested (WatchDecisionsTests) and previewed; the Decisions row seen on the watchOS simulator
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with decisions waiting in my Inbox
- **I want to** open one on my Apple Watch and see its options
- **so that** I know what I'm choosing between

#### Acceptance Criteria:
- **Scenario:** Opening an ask
- **Given:** the watch's Decisions screen listing the open asks in the Cockpit's order
- **When:** I tap one
- **Then:** it shows its question, its context shortened, and one button per option: the recommended one first, marked "Recommended", and a different default marked "Default" in its own place

### User Story 1730:

- **Summary:** A wrist answer that is refused says why
- **Status:** built in 8b7ab2dd6; the refusal shown and the ask kept (previewed); a real refusal needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, answering an ask on my Apple Watch
- **I want to** know my answer didn't go
- **so that** I can tap again

#### Acceptance Criteria:
- **Scenario:** A refused or failed answer
- **Given:** an open ask on the watch, and either the Cockpit refusing the answer or the iPhone, carrying it, offline
- **When:** I tap an option
- **Then:** the watch says why, the ask stays with its options, and nothing is sent later by itself

### User Story 1731:

- **Summary:** A wrist answer to an ask already answered says so
- **Status:** built in 8b7ab2dd6; "Already answered elsewhere" from the phone's outcome; for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with an ask open on my Apple Watch
- **I want to** know it was already answered
- **so that** I don't think my tap counted

#### Acceptance Criteria:
- **Scenario:** Already answered elsewhere
- **Given:** an ask on the watch that has since been answered or closed
- **When:** I tap an option
- **Then:** the watch says "Already answered elsewhere" and the ask leaves the list

### User Story 1732:

- **Summary:** A wrist answer to a changed ask shows it again
- **Status:** built in 8b7ab2dd6; the version the watch showed decides changed, and the ask shows again (previewed); for real needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with an ask open on my Apple Watch
- **I want to** see what changed before answering
- **so that** I don't answer the wrong question

#### Acceptance Criteria:
- **Scenario:** The ask changed
- **Given:** an ask on the watch that has been edited since it loaded and is still open
- **When:** I tap an option
- **Then:** the watch says "This decision changed since it loaded — look again" and shows the ask as it now is, for a fresh tap

### User Story 1733:

- **Summary:** A tapped alert for a finished ask shows its answer
- **Status:** built in 8b7ab2dd6; "No longer open" with Decisions previewed; the recorded answer shows only when the Cockpit gives one, which its open-asks list doesn't today; a real alert needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, tapping an older "New decision" alert on my Apple Watch
- **I want to** see how that ask ended
- **so that** I'm not left on an empty screen

#### Acceptance Criteria:
- **Scenario:** The ask is no longer open
- **Given:** a mirrored alert for an ask already answered or closed, with the iPhone and the Cockpit reachable
- **When:** I tap it on the watch
- **Then:** that ask's screen says it is no longer open, shows its recorded answer when the Cockpit has one, and offers *Decisions*

### User Story 1734:

- **Summary:** A tapped alert whose ask can't be read offers Retry
- **Status:** built in 8b7ab2dd6; the "Can't reach…" line and Retry previewed; a real alert needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, tapping a "New decision" alert on my Apple Watch
- **I want to** be told when the ask can't be read
- **so that** I can try again

#### Acceptance Criteria:
- **Scenario:** The ask can't be read
- **Given:** a mirrored alert, and no way to the Cockpit (neither the direct endpoint, if any, nor the iPhone)
- **When:** I tap it on the watch
- **Then:** that ask's screen shows the "Can't reach…" line for what can't be reached and offers *Retry* for the same ask

### User Story 1735:

- **Summary:** The watch refreshes when the iPhone is back
- **Status:** built in 6f985495d; reconnect overlapping an earlier refresh needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with a line saying it can't reach my iPhone on my Apple Watch
- **I want to** have it catch up by itself
- **so that** I'm not left with a stale screen

#### Acceptance Criteria:
- **Scenario:** The iPhone comes back
- **Given:** Grabber open on the watch, saying it can't reach the iPhone, and the Cockpit reachable from the iPhone
- **When:** the iPhone comes back in reach
- **Then:** the line goes away and the lists, and the thread on screen, refresh. An older request finishing afterward leaves the new result in place.

### User Story 1736:

- **Summary:** An answer made out of reach says it couldn't send
- **Status:** built in 8b7ab2dd6; not sent with no way host-tested (WatchDecisionsTests); out of reach for real needs Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, answering on my Apple Watch with no way to the Cockpit
- **I want to** know my answer didn't go
- **so that** I tap it again later

#### Acceptance Criteria:
- **Scenario:** Answering out of reach
- **Given:** an open ask on the watch, no direct endpoint (or one the watch can't connect to), and my iPhone out of reach
- **When:** I tap an option
- **Then:** the watch says it couldn't send, the ask stays with its options, and nothing is sent later by itself

### User Story 1737:

- **Summary:** With a direct endpoint, the watch loads chats without the iPhone
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with my iPhone at home and my Apple Watch on my wrist
- **I want to** open Grabber on the watch and see my chats with Larry
- **so that** I can leave the phone behind

#### Acceptance Criteria:
- **Scenario:** The iPhone left at home
- **Given:** a direct Cockpit endpoint set up, its address and key passed to the watch by my iPhone once, and my
  iPhone now out of reach
- **When:** I open Grabber on the watch on its own Wi-Fi or cellular
- **Then:** the chats load and look exactly as they do through the iPhone, with no address or key typed on the watch

### User Story 1738:

- **Summary:** The watch says so when neither way works
- **Status:** built in 6f985495d and 532b1eb8f; the three lines host-tested (WatchRouteTests), and "Can't reach your iPhone" seen on the watchOS simulator with no iPhone; first-failure and offline relaunch behavior need a paired check (bead context-grabber-16dt); the line without the time since the last refresh in 3f6e2e83b (bead context-grabber-1c0o), seen on the watchOS simulator with a saved list and no iPhone
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, using Grabber on my Apple Watch
- **I want to** see when it can't reach anything
- **so that** a stale screen never fools me

#### Acceptance Criteria:
- **Scenario:** Neither way works
- **Given:** no way to the Cockpit, with chats loaded earlier
- **When:** I open Grabber on the watch or the next refresh fails
- **Then:** it shows the last list saved locally on this watch, with no time since it last updated (bead
  context-grabber-1c0o), and a line:
  "Can't reach your iPhone" with no direct endpoint, "Can't reach the Cockpit or your iPhone" when the endpoint failed
  too, or "Can't reach the Cockpit" when the iPhone was reached but can't reach it.

### User Story 1739:

- **Summary:** Replying without the iPhone
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with my iPhone at home and my Apple Watch on my wrist
- **I want to** reply to Larry
- **so that** I can leave the phone behind

#### Acceptance Criteria:
- **Scenario:** A direct reply
- **Given:** a direct Cockpit endpoint set up, and my iPhone out of reach, with a thread open on the watch
- **When:** I send a reply
- **Then:** it shows as sending, then as sent, and is in the Cockpit as my message

### User Story 1740:

- **Summary:** Answering a decision without the iPhone
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with my iPhone at home and my Apple Watch on my wrist
- **I want to** answer an ask
- **so that** Larry isn't left waiting

#### Acceptance Criteria:
- **Scenario:** A direct answer
- **Given:** a direct Cockpit endpoint set up, and my iPhone out of reach, with an open ask on the watch
- **When:** I tap an option
- **Then:** the ask is answered with that option and leaves the list on the watch and in the Cockpit

### User Story 1741:

- **Summary:** A wrist answer that may have got through is checked, not resent
- **Status:** built in 8b7ab2dd6; unconfirmed, never resent, host-tested (WatchDecisionsTests); the ask read again after it needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, answering an ask on my Apple Watch
- **I want to** know when my answer is uncertain
- **so that** it isn't sent twice

#### Acceptance Criteria:
- **Scenario:** The answer is sent but not confirmed
- **Given:** an open ask on the watch, and a way that takes my answer but gives no certain reply
- **When:** I tap an option
- **Then:** the watch says "Couldn't confirm your answer", sends nothing more, and shows the ask read again: its options if still open, that it's no longer open if not (with its recorded answer when the Cockpit has one), or the ask as it was if that read fails

### User Story 1742:

- **Summary:** The watch tries the direct endpoint again on a pull
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, with a "Can't reach…" line on my Apple Watch and my iPhone away
- **I want to** pull to try again
- **so that** I can catch up once the endpoint is back

#### Acceptance Criteria:
- **Scenario:** The endpoint is back
- **Given:** Grabber open on the watch with a "Can't reach…" line, and the direct endpoint answering again
- **When:** I pull the list down
- **Then:** the line goes away and the list refreshes

### User Story 1743:

- **Summary:** A wrist reply that falls back posts once
- **Status:** specced; not built yet (waits for Igor's direct Cockpit endpoint)
- **Spec:** [Grabber on the Apple Watch — How the watch reaches the Cockpit](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, replying on my Apple Watch
- **I want to** have a reply sent both ways count once
- **so that** Larry reads it once

#### Acceptance Criteria:
- **Scenario:** The endpoint posts the reply but doesn't answer
- **Given:** a thread open on the watch, a direct endpoint that posts a reply but is never heard back from, and my iPhone nearby and reaching the Cockpit
- **When:** I send a reply
- **Then:** the message is in the thread exactly once, and the watch marks it sent

### User Story 1744:

- **Summary:** Refreshing a thread on the wrist
- **Status:** built with story 1718 (62421c18b); the problem line staying in sight and the latest read winning need a paired check (bead context-grabber-16dt) and Igor's wrist; the problem line and messages without their time since in 3f6e2e83b (bead context-grabber-1c0o), a fixture thread's messages seen with no age on the watchOS simulator
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** [#1599](https://github.com/idvorkin/context-grabber/issues/1599)

#### Use Case:
- **As** Igor, reading a thread on my Apple Watch
- **I want to** read it again with a tap
- **so that** I see what was said since I opened it

#### Acceptance Criteria:
- **Scenario:** Tapping *Refresh*
- **Given:** a thread open on the watch
- **When:** I tap *Refresh* below its messages
- **Then:** its last messages show as the Cockpit now has them. If the read fails, the messages stay, and the reason
  shows without scrolling, with no time since they last updated (bead context-grabber-1c0o). An older read finishing afterward changes nothing.

---

### User Story 1745:

- **Summary:** Share a file of any type to Grabber Native and it waits in my Inbox under its own name
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c); verified by `ChatFileTests` (host: copied in under its own name and sent with its name, a failed copy keeps no item) and `ShareLinkTests` (host: a text file is never read for a link), and the simulator build (rung 2 build); sharing from Files on the phone still for Igor
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who gets PDFs, voice memos, spreadsheets and zips from other people and apps
- **I want to** share one file of any type from the share sheet to Grabber Native, with a message
- **so that** Larry sees the file itself, not just my description of it

#### Acceptance Criteria:
- **Scenario:** Sharing a file from Files
- **Given:** a PDF, an audio file, a zip or a text file such as a CSV in Files
- **When:** I share it to *Grabber Native*, add a message and tap *Start a chat*
- **Then:** the card showed the file's name and size with a document icon, it closes at once, and the Inbox has one
  file item under that name with my message; a share that also offers a link, an image or text that is not a file keeps that instead

---

### User Story 1746:

- **Summary:** A shared file reaches Larry under its name, whatever its type
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c); verified by `ChatFileTests` (host: the upload carries `X-Attachment-Name`, any name percent-encoded); the Cockpit keeping unknown types is Larry's side of the contract
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who shared a file the Cockpit has no preview for
- **I want** the file to go to Larry with its original name
- **so that** he can keep it as a download and knows what it is

#### Acceptance Criteria:
- **Scenario:** Sending a file the Cockpit does not recognise
- **Given:** a shared `.m4a` or `.zip` waiting in the Inbox
- **When:** the app sends it
- **Then:** it is uploaded with its original name beside the bytes, and the chat message carries it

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

### User Story 1747:

- **Summary:** A file too big for the Cockpit is refused on the share card
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c); verified by `ChatFileTests` (host: too big, empty or unreadable judged before reading) and the simulator build (rung 2 build); the card on the phone still for Igor
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client sharing a big file
- **I want to** be told on the card that it is over the cap
- **so that** I don't wait for a file that can never arrive

#### Acceptance Criteria:
- **Scenario:** A file too big for the Cockpit
- **Given:** a file over 100 MB that is not a picture
- **When:** I share it to *Grabber Native*
- **Then:** the card says its size and the 100 MB cap, selectable with *Copy*, *Start a chat* stays disabled, and
  nothing is kept

---

### User Story 1748:

- **Summary:** A shared file the Cockpit refuses stays on the phone
- **Status:** native app only: implemented in [df69b2c5c](https://github.com/idvorkin/context-grabber/commit/df69b2c5c), on the refusal of stories 487–488; verified by `ChatFileTests` (host: a refused document keeps its bytes and can go again)
- **Issues:** [#1605](https://github.com/idvorkin/context-grabber/issues/1605)
- **Spec:** [Share into Grabber Native, and Larry's inbox — Sharing a file](../superpowers/specs/2026-10-17-native-share-inbox-design.md)

#### Use Case:
- **As** Larry's client who shared a file of a type the Cockpit does not take
- **I want** the file kept with the reason
- **so that** I can send it again once the Cockpit takes it

#### Acceptance Criteria:
- **Scenario:** The Cockpit refuses the file's type
- **Given:** a shared file waiting in the Inbox and a Cockpit that does not take its type
- **When:** the app sends it
- **Then:** it reads *The Cockpit can't take …* with the reason, and the file stays on the phone with *Send again*

---

### User Story 1749:

- **Summary:** Starting a new chat with Larry from the wrist
- **Status:** built in 17262d14c, opening only from Chats in ff06f67fe; the states host-tested (WatchNewChatTests); *New chat* on Chats seen on the watchOS simulator; dictation, the phone starting the thread and the thread opening need a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, with my Apple Watch and something new to tell Larry
- **I want to** start a new chat by speaking its first message
- **so that** I don't need the phone to start a conversation

#### Acceptance Criteria:
- **Scenario:** Starting a chat by voice
- **Given:** Chats open on the watch, with the iPhone nearby and able to reach the Cockpit
- **When:** I tap *New chat*, speak, and tap Done
- **Then:** the watch says "Starting a chat…", then opens the new thread with my message in it if I'm still on Chats; the iPhone and the
  Cockpit show one new chat whose first message is mine, as if started with *Start a chat* on the iPhone

### User Story 1750:

- **Summary:** Retrying a new chat makes one thread
- **Status:** built with story 1749 (17262d14c); the state host-tested (WatchNewChatTests); one thread on the Cockpit needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** send a new chat again when it couldn't go
- **so that** nothing I said is lost or said twice

#### Acceptance Criteria:
- **Scenario:** The answer is lost and I retry
- **Given:** I started a chat and the watch said it couldn't send
- **When:** I tap *Retry*, once or more
- **Then:** at most one new chat exists, holding my message once

### User Story 1751:

- **Summary:** A new chat waits on the iPhone
- **Status:** built with story 1749 (17262d14c); the state host-tested (WatchNewChatTests); the chat starting by itself needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** leave a chat with my iPhone while it is offline
- **so that** I don't have to say it again later

#### Acceptance Criteria:
- **Scenario:** The iPhone can't reach the Cockpit
- **Given:** the iPhone is near but offline
- **When:** I start a chat
- **Then:** the watch says "Waiting on your iPhone", and the chat starts by itself once the iPhone is back online

### User Story 2051:

- **Summary:** Reading a thread doesn't lose a waiting new chat
- **Status:** built in [8cad76bf2](https://github.com/idvorkin/context-grabber/commit/8cad76bf2). The rule is [host-tested](../TESTING.md#apple-watch-verification) since [c2dac811f](https://github.com/idvorkin/context-grabber/commit/c2dac811f) (bead context-grabber-3hcl). The watch build compiles. The paired check is tracked in bead context-grabber-16dt. Since [187d39b3](https://github.com/idvorkin/context-grabber/commit/187d39b3) the host test waits for each fetch on a signal from its gate, failing after 30 s rather than hanging (bead context-grabber-qret).
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-72yo (a read mark's list reload skipped the ask), bead context-grabber-qret (the host test spun yields with no bound)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** read a thread while a new chat waits on my iPhone
- **so that** the new chat still opens by itself once the iPhone has it

#### Acceptance Criteria:
- **Scenario:** Reading a thread while a new chat waits
- **Given:** a new chat waiting on the iPhone, and a refresh of Chats under way
- **When:** reading a thread to its end starts a reload before that refresh finishes
- **Then:** only the reload can update Chats and ask the iPhone about the waiting chat, whichever response arrives first. The new chat opens once the Cockpit has it if I'm on Chats.

### User Story 1752:

- **Summary:** A new chat the iPhone can't place
- **Status:** built with story 1749 (17262d14c); the state host-tested (WatchNewChatTests); the list refreshing needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** be told where to look when my iPhone can't say which thread it made
- **so that** I find the chat instead of starting it twice

#### Acceptance Criteria:
- **Scenario:** The iPhone no longer has the message
- **Given:** a chat waiting on the iPhone that was sent while the watch wasn't asking, or deleted on the iPhone
- **When:** Chats refreshes on the watch
- **Then:** the watch says "Look for it in Chats" and reads the list again

### User Story 1753:

- **Summary:** A new chat never replaces one that hasn't gone
- **Status:** built in ff06f67fe; which states hold *New chat* off host-tested (WatchNewChatTests); the button needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** keep the chat I just spoke until my iPhone has it
- **so that** a second one never loses the first

#### Acceptance Criteria:
- **Scenario:** *New chat* while one is starting or couldn't send
- **Given:** a chat that says "Starting a chat…" or "Couldn't send"
- **When:** I tap *New chat*
- **Then:** nothing opens, and the first chat keeps its message and its *Retry*; *New chat* works again once the iPhone has it

### User Story 1754:

- **Summary:** A new chat landing leaves me where I am
- **Status:** built in ff06f67fe; Igor confirmed the behaviour on 2026-12-02; not yet seen on a watch: needs a paired check (bead context-grabber-16dt) and Igor's wrist
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-m2ov (Igor, 2026-12-02, through Larry on igor2-88g.2006)

#### Use Case:
- **As** Igor, starting a chat from my Apple Watch
- **I want to** stay on what I'm reading or saying when an earlier chat starts
- **so that** my screen never changes under me

#### Acceptance Criteria:
- **Scenario:** The chat lands while I'm elsewhere
- **Given:** a chat waiting on the iPhone, and I have opened another screen or am speaking another new chat
- **When:** the Cockpit makes its thread
- **Then:** my screen stays as it is, and the new thread is in Chats

### User Story 1755:

- **Summary:** The decisions waiting, on my watch face
- **Status:** built in 593ebc5e1; the count's rules host-tested (WatchGlanceTests) and its faces seen on the watchOS simulator through the gallery launch hook; on a real face it needs Igor's watch (simctl can't edit a face)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9 (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, glancing at my watch
- **I want to** see how many decisions are waiting for me
- **so that** I know whether Larry is blocked on me without opening anything

#### Acceptance Criteria:
- **Scenario:** A count on the face
- **Given:** the *Decisions* complication on my watch face and three asks open in the Inbox
- **When:** I look at my watch
- **Then:** it shows 3; in the wide spot, "3 decisions waiting" and how long ago it was counted

### User Story 1756:

- **Summary:** Starting a chat from my watch face in one tap
- **Status:** built in 593ebc5e1, holding off a blocked chat in 263e92f2b; its link host-tested (WatchGlanceTests) and its faces seen on the watchOS simulator through the gallery launch hook; the tap opening dictation needs Igor's watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, with something to tell Larry
- **I want to** tap a complication and start speaking
- **so that** a new chat is one tap from the face

#### Acceptance Criteria:
- **Scenario:** One tap into dictation
- **Given:** the *New chat* complication on my watch face
- **When:** I tap it
- **Then:** Grabber opens the new-chat input directly, dictation first; what I say starts a new chat as in story 1749

### User Story 1757:

- **Summary:** The face's count keeping up with the iPhone
- **Status:** built in 593ebc5e1, each count stamped when its read began in 263e92f2b; newest-count-wins host-tested (WatchGlanceTests); the iPhone's push needs a paired phone and watch (transferCurrentComplicationUserInfo doesn't run on simulators; bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, answering decisions on the phone, the laptop or the watch
- **I want** the watch face's count to follow
- **so that** it never tells me a decision waits after I answered it

#### Acceptance Criteria:
- **Scenario:** Answered elsewhere
- **Given:** the face shows 2 and the iPhone is near
- **When:** I answer one on the laptop and the iPhone's Grabber learns of it
- **Then:** the face shows 1 within about a minute, or as soon as Apple's limit on face updates allows

### User Story 1758:

- **Summary:** Never a made-up 0 on my watch face
- **Status:** built in 593ebc5e1 and 263e92f2b; the dash host-tested (WatchGlanceTests)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, glancing at my watch
- **I want to** see a dash when nothing has been counted
- **so that** a 0 always means no decisions wait

#### Acceptance Criteria:
- **Scenario:** Before any count
- **Given:** Grabber has never counted the decisions on this watch
- **When:** I add the complication
- **Then:** it shows a dash, not 0

### User Story 1759:

- **Summary:** Tapping the count opens Decisions
- **Status:** built in 593ebc5e1 and 263e92f2b; its link host-tested (WatchGlanceTests); the tap needs Igor's watch (simctl can't open a watch link)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, seeing decisions waiting on my watch face
- **I want to** tap the count and be on the list
- **so that** I can answer without finding my way there

#### Acceptance Criteria:
- **Scenario:** Tapping it
- **Given:** the complication on my face
- **When:** I tap it
- **Then:** the watch opens *Decisions* directly, with no screen between

### User Story 1760:

- **Summary:** The face's count following the watch's own read
- **Status:** built in 593ebc5e1 and 263e92f2b; newest-count-wins host-tested (WatchGlanceTests); the read needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9

#### Use Case:
- **As** Igor, reading *Decisions* on my watch
- **I want** the face to show the same number
- **so that** the two never disagree

#### Acceptance Criteria:
- **Scenario:** The watch reads the list itself
- **Given:** the face shows 2
- **When:** I open *Decisions* on the watch and it lists 1
- **Then:** the face shows 1

### User Story 1775:

- **Summary:** A slow, old count never leaves my watch face wrong
- **Status:** built in 3d73446bb, with the correcting push in 6b1dd17a8; host-tested (WatchGlanceFeedTests, failing on the old rule) with the watch's own keep rule; the iOS app builds for the simulator; the push itself needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-4yjb

#### Use Case:
- **As** Igor, glancing at my watch while the iPhone's reads overlap
- **I want** the face to recover from a count that arrives late
- **so that** a wrong number never stays until the count happens to change again

#### Acceptance Criteria:
- **Scenario:** A late older count, then a current one
- **Given:** the face shows 3, and a slower read that began before that count then finishes with 2
- **When:** the iPhone next reads the decisions and finds 2
- **Then:** the face shows 2

### User Story 1776:

- **Summary:** My watch's own slow read never leaves the face wrong
- **Status:** built in 6b1dd17a8; since 23185a0f7 and 966d6c365 the iPhone drops the slow read itself (story 1791), so the correcting push is only a backstop; the push host-tested (WatchGlanceFeedTests, failing without the correcting push) with the watch's own keep rule; the push itself needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-4yjb

#### Use Case:
- **As** Igor, opening *Decisions* on my watch while the iPhone is also reading
- **I want** my watch to get the newer count
- **so that** the face doesn't go wrong while the real count stays the same

#### Acceptance Criteria:
- **Scenario:** The watch's read ends late
- **Given:** the face shows 3, and the iPhone finds 3 again while a slower read for the watch is still running
- **When:** the slower read ends with 2
- **Then:** the watch gets the newer list, and the face stays at 3

### User Story 1777:

- **Summary:** The New chat tap never loses a chat already under way
- **Status:** built in 263e92f2b; which states hold *New chat* off host-tested (WatchNewChatTests); the tap needs Igor's watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, with a chat that is starting or couldn't send
- **I want** the *New chat* complication to leave it alone
- **so that** its message and its *Retry* are never lost

#### Acceptance Criteria:
- **Scenario:** Tapping it while a chat is under way
- **Given:** a chat on the watch that is starting or couldn't send (story 1753)
- **When:** I tap the *New chat* complication
- **Then:** Chats opens and shows that chat, with its *Retry* if it couldn't send; no input opens

### User Story 1778:

- **Summary:** Going offline never turns my watch face to 0
- **Status:** built in 263e92f2b; seeing it needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, glancing at my watch while the iPhone can't reach the Cockpit
- **I want** the last real count to stay
- **so that** a 0 always means no decisions wait

#### Acceptance Criteria:
- **Scenario:** The iPhone goes offline
- **Given:** the face shows 3
- **When:** the iPhone goes offline or loses its Cockpit address
- **Then:** the face still shows 3

### User Story 1779:

- **Summary:** Tapping the count closes an input left open
- **Status:** built in 263e92f2b; the tap needs Igor's watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, with a reply or new-chat input left open on my watch
- **I want** a tap on the count to land on *Decisions*
- **so that** nothing covers the list

#### Acceptance Criteria:
- **Scenario:** An input is open
- **Given:** an input left open in Grabber on the watch, and the *Decisions* complication on my face
- **When:** I tap the complication
- **Then:** the input closes and *Decisions* shows

### User Story 1780:

- **Summary:** A new complication gets the count at once
- **Status:** built in 263e92f2b; seeing it needs a paired phone and watch (bead context-grabber-16dt)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-r3k9; split out in bead context-grabber-yzb0

#### Use Case:
- **As** Igor, putting Grabber on my watch face
- **I want** the count the iPhone already knows
- **so that** the face isn't empty until something changes

#### Acceptance Criteria:
- **Scenario:** Adding the complication
- **Given:** the iPhone has counted 3 decisions
- **When:** I install the watch app or add a Grabber complication, and the iPhone learns of it
- **Then:** the iPhone sends the watch that count without waiting for it to change

### User Story 1791:

- **Summary:** An older decisions read never replaces a newer one
- **Status:** built in 23185a0f7, 966d6c365; the rule host-tested (ChatReadClockTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md), [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-sv12

#### Use Case:
- **As** Igor, with two decisions open
- **I want** a slow, older read to change nothing
- **so that** answering one never hides the other

#### Acceptance Criteria:
- **Scenario:** A late older read
- **Given:** a newer read shows two decisions, and a slower read that began before it
- **When:** the slower read ends with only one decision or fails
- **Then:** the phone and watch can still use the newer list of both decisions

### User Story 1792:

- **Summary:** Answering a decision doesn't make the list look newly read
- **Status:** built in 23185a0f7, 966d6c365; the rule host-tested (ChatReadClockTests; WatchGlanceFeedTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md), [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-sv12

#### Use Case:
- **As** Igor, glancing at my watch face
- **I want** the count's age to be when the decisions were last read
- **so that** an old count never looks fresh

#### Acceptance Criteria:
- **Scenario:** Answering with an old list
- **Given:** the decisions were last read 40 minutes ago and another read is on its way
- **When:** I answer one on the phone
- **Then:** the number goes down by one at the same age, and the in-flight read can't restore the decision or show an error

### User Story 1793:

- **Summary:** Marking a chat read doesn't hide a newer list
- **Status:** built in 23185a0f7, 966d6c365; the rule host-tested (ChatReadClockTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md), [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-sv12

#### Use Case:
- **As** Igor, opening a chat while the list is being read
- **I want** that read to still show its new chats
- **so that** I never miss one

#### Acceptance Criteria:
- **Scenario:** A list read is on its way
- **Given:** a list read that began before I opened a chat
- **When:** it ends with a new chat
- **Then:** opening the chat clears its unread count at the old list's age, and the new chat shows at the new read's age

### User Story 1781:

- **Summary:** My decisions and chats on a large widget
- **Status:** built in d1b1c4979; host-tested (LarryWidgetSnapshotTests); seen on the iPhone and iPad simulators, light and dark (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, looking at my iPhone or iPad home screen
- **I want** to see the waiting decisions and my recent chats
- **so that** I know whether Larry needs me without opening anything

#### Acceptance Criteria:
- **Scenario:** The large widget
- **Given:** two decisions open, the Larry widget in its large size, and Grabber has just read the Cockpit
- **When:** I look at the home screen
- **Then:** it shows 2 decisions, the newest one's title, and up to four chats with who spoke last and how long ago, the unread ones marked

### User Story 1782:

- **Summary:** A chat on the widget opens that chat
- **Status:** built in d1b1c4979; host-tested; the tap and its link tested on the iPhone simulator, the link on the iPad's (LarryWidgetUITests); not yet on a device; the large widget's chat-tap flake fixed in 2117e1f49 (bead context-grabber-j1ls): `testTheLargeWidgetShowsDecisionsAndChatsAndEachTapLandsDirectly` passed 20 of 20 repeats on the iPhone 17 simulator at low load and 20 of 20 with two thirds of the Mac's cores kept busy, 2026-12-11
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-j1ls (the UI test tapped the widget's chat while SpringBoard was still closing Grabber, and under load the tap was lost)

#### Use Case:
- **As** Igor, seeing a chat on the Larry widget
- **I want** a tap on it to open that chat
- **so that** I never find my way there from a list

#### Acceptance Criteria:
- **Scenario:** Tapping a chat
- **Given:** the Larry widget showing a chat
- **When:** I tap it
- **Then:** that chat opens, and neither the chat list nor the home screen of Grabber shows on the way

### User Story 1783:

- **Summary:** The decision on the widget opens its card
- **Status:** built in d1b1c4979; the tap tested on the iPhone simulator (LarryWidgetUITests); not yet on a device; the fix for words carried to another decision's card, bead context-grabber-rr2y, is in 1b4c18a62 and passed on the iPhone 17 simulator in the pipeline's review turn, not yet run by the lane
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-rr2y (words typed on one decision's card stayed when another's opened over it)

#### Use Case:
- **As** Igor, seeing the newest decision's title on the large Larry widget
- **I want** a tap on it to open that decision
- **so that** I can answer at once

#### Acceptance Criteria:
- **Scenario:** Tapping the decision
- **Given:** the large Larry widget showing a decision's title
- **When:** I tap it
- **Then:** that decision's card opens directly

### User Story 1784:

- **Summary:** The decisions count opens Decisions
- **Status:** built in d1b1c4979; host-tested; the tap tested on the iPhone simulator, the link on the iPad's (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, with decisions waiting
- **I want** a tap on the widget's count to open Decisions
- **so that** I see them all

#### Acceptance Criteria:
- **Scenario:** Tapping Decisions
- **Given:** the Larry widget on my home screen
- **When:** I tap *Decisions*
- **Then:** the Decisions screen opens, and the chat list never shows on the way

### User Story 1785:

- **Summary:** A new chat from the Larry widget
- **Status:** built in d1b1c4979; the tap tested on the iPhone simulator (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, with something to tell Larry
- **I want** *New chat* on the Larry widget
- **so that** I can start typing in one tap

#### Acceptance Criteria:
- **Scenario:** Tapping New chat
- **Given:** the Larry widget on my home screen
- **When:** I tap *New chat*
- **Then:** a new, empty chat opens directly, the keyboard up

### User Story 1786:

- **Summary:** The Larry widget never shows a made-up 0
- **Status:** built in d1b1c4979; host-tested (LarryWidgetSnapshotTests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, glancing at the Larry widget
- **I want** an unknown or old count to look unknown or old
- **so that** a 0 means no decisions wait

#### Acceptance Criteria:
- **Scenario:** An old 0
- **Given:** the widget last read 0 decisions, over an hour ago
- **When:** I look at it
- **Then:** the count is a dash, and how long ago it was read shows in orange

### User Story 1787:

- **Summary:** A trimmed Larry widget in medium
- **Status:** built in d1b1c4979; host-tested; seen on the iPhone and iPad simulators, light and dark (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-gly9 (its UI test read the home screen's widgets straight after the home button, before SpringBoard had drawn the large widget already there, so a medium add read as adding a decision title; it now counts once the page has settled)

#### Use Case:
- **As** Igor, with less room on a home screen
- **I want** the Larry widget in its medium size
- **so that** I still see the count and my top chats

#### Acceptance Criteria:
- **Scenario:** The medium widget
- **Given:** the Larry widget in its medium size, with chats in the Cockpit
- **When:** I look at the home screen
- **Then:** it shows *New chat*, *Decisions* with its count, and two chats

### User Story 2011:

- **Summary:** A widget tap lands when its destination is covered
- **Status:** built in 22ae77274, and 7b60789ee for the screens' owners and the list in front; host-tested (ScreenOwnerTests); by link, for Decisions, a card and a chat, LarryWidgetUITests passed on the iPhone 17 simulator in the pipeline's review turn; 7705f3fa5 adds every tap from a chat opened in the list, in Decisions and in Chat's own iPad window, run by the lane on the iPad (24 of 24) and iPhone (22 of 24, the two failures the fast-tap case below, now expected failures) simulators; not yet on a device; the chat list tap from a chat opened in the list, in Decisions or in Chat's own iPad window, and right after a chat tap, fixed for bead context-grabber-ght3 in 130118598 (LarryWidgetUITests on the iPhone 17 and iPad Pro 11-inch simulators)
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-ght3 (the list tap, fixed)

#### Use Case:
- **As** Igor, with Decisions, a decision's card or a chat open under another Chat screen
- **I want** a widget tap on it to bring it to the front
- **so that** I land where I tapped, not on what covered it

#### Acceptance Criteria:
- **Scenario:** The destination is open under a chat
- **Given:** Decisions, a decision's card or a chat, opened from the widget, with another chat over it
- **When:** I tap that same destination on the widget
- **Then:** it is in front, and the chat over it is gone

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

### User Story 2012:

- **Summary:** A widget tap closes the sheet that is up
- **Status:** built in 22ae77274; each of the three host-tested (HomeStackTests); Settings only, by link, LarryWidgetUITests passed on the iPhone 17 simulator in the pipeline's review turn, not yet run by the lane; What's new, and the song and its sheet, not run on a simulator; not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, with Settings, What's new or the eulogy song's sheet open in Grabber
- **I want** a widget tap to close it
- **so that** what I tapped is what I see

#### Acceptance Criteria:
- **Scenario:** A sheet is up
- **Given:** Settings without its PaperKit board open, What's new or the eulogy song's sheet is open in Grabber (with
  the board open, story 2060)
- **When:** I tap *Decisions* on the widget
- **Then:** it closes and Decisions is in front; a song that was playing plays on

### User Story 2060:

- **Summary:** A widget tap never throws away the PaperKit board's ink
- **Status:** built in [55aa2eeec](https://github.com/idvorkin/context-grabber/commit/55aa2eeec); `HomeStackTests.testAWidgetsTapNeverClosesSettingsWhileItsBoardHoldsInk` (host) and `ChatLinkDirectUITests.testOverThePaperKitBoardAWidgetTapOrAnyLinkKeepsItsInk` (simulator rung 2, iPad Pro 11-inch (M5), 2026-12-10, failed on the code before it), with `LarryWidgetUITests.testALinkFromSettingsLandsDirectly` still passing there; not yet on a device. Other links (the plain `grabbernative://chat` link, the timer and every other route) already left Settings and the board up before this change; pinned by `HomeStackTests.testEveryOtherLinkLeavesSettingsAndItsBoardUp` (host) and `ChatLinkDirectUITests.testOverThePaperKitBoardAWidgetTapOrAnyLinkKeepsItsInk` and `testOverThePaperKitBoardATimerLinkWaitsBehindIt` (simulator rung 2, iPad Pro 11-inch (M5), 2026-12-10)
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-urvl

#### Use Case:
- **As** Igor, drawing on the PaperKit trial board from Settings
- **I want** a widget tap to leave the board and Settings up, with what I tapped behind them
- **so that** a tap never throws away my ink: the trial board saves nothing

#### Acceptance Criteria:
- **Scenario:** Settings is holding ink
- **Given:** Settings with its PaperKit trial board open
- **When:** I tap *Decisions* on the widget
- **Then:** the board, its ink and Settings stay up, and Decisions is in front once I put them away

### User Story 2013:

- **Summary:** A widget tap never loses a report being written
- **Status:** built in 22ae77274; host-tested (HomeStackTests); by link, LarryWidgetUITests passed on the iPhone 17 simulator in the pipeline's review turn, not yet run by the lane; not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, part way through a problem report, with Chat not open
- **I want** a widget tap to leave the report alone
- **so that** I never lose what I typed

#### Acceptance Criteria:
- **Scenario:** A report is being written
- **Given:** a problem report with my words in it, over Settings, and Chat not open
- **When:** I tap *Decisions* on the widget
- **Then:** the report, its words and Settings stay, and Decisions is open behind them

### User Story 2014:

- **Summary:** A widget tap while a report is over Chat or Settings opens behind it
- **Status:** built in 7b60789ee as a hint only; opens behind the report in d19a65156 (bead context-grabber-lsu3); verified by HomeStackTests, LarryWidgetUITests on the iPhone 17 (23 of 23) and iPad Pro 11-inch (25 of 25) simulators, including testALinkWhileAReportIsWrittenOverAChatOpensBehindIt with GRABBER_CHAT_DRAFTS=fresh, and just test; iPad own-window case is story 2033; not yet on a device. The report-over-Settings case was rewritten in 3b693ef38 (bead context-grabber-kih2). On the iPhone 17 simulator on 2026-12-11, `testALinkWhileAReportIsWrittenOverSettingsOpensBehindIt` passed in the LarryWidgetUITests run (20 passed, 3 skipped).
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-lsu3; bead context-grabber-hr13 (the iPad own-window case, story 2033); bead context-grabber-kih2 (the Settings case's test built Settings over Chat with a plain chat link, which story 738 now makes close Settings: bisected to PR #1719, the test rewritten for Settings over home)

#### Use Case:
- **As** Igor, part way through a problem report over a half-written chat or the home screen's Settings
- **I want** a widget tap to open what I tapped behind the report
- **so that** the tap still lands and I keep the report's words and any unsent chat draft

#### Acceptance Criteria:
- **Scenario:** A widget tap opens a chat behind a report
- **Given:** I have written words in a problem report over a chat with an unsent draft or over the home screen's Settings
- **When:** I tap a chat on the widget, choosing a different one if Chat is already open
- **Then:** the report and its words stay in front. Over Chat, closing the report reveals the tapped chat, and the
  first chat still holds its draft when I reopen it. If Chat has its own iPad window, that window comes forward
  with the tapped chat once the report closes. Over Settings, Cancel reveals Settings, and closing Settings goes
  straight to the tapped chat without showing the home screen or chat list.
- **What's new:** a Larry widget tap while a problem report is being written now opens the chat behind the report
  and keeps both sets of words.

### User Story 2033:

- **Summary:** On the iPad, a widget tap while a report is in Chat's own window stays in that window
- **Status:** built in 29d895534 (the window holding the report takes the app's links); verified on the iPad Pro 11-inch simulator by LarryWidgetUITests (23 of 23, including testALinkWhileAReportIsWrittenOverChatsOwnWindowOpensBehindIt), on the iPhone 17 simulator by the report tests (3 of 3), and by the session log (open_url in Chat's scene, which held the report; the home scene stayed in the background); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-hr13; bead context-grabber-vmyc (open: a report in another screen's own window, such as Places, with Chat not in a window of its own, still brings the home window forward)

#### Use Case:
- **As** Igor, on the iPad, part way through a problem report in Chat's own window
- **I want** a widget tap to stay in that window, behind the report
- **so that** the report stays in front and the home window doesn't cover it

#### Acceptance Criteria:
- **Scenario:** On the iPad, the report is in Chat's own window
- **Given:** Chat in a window of its own, half-written words in a chat there, and a problem report with my words in
  it over that chat, in that window
- **When:** I tap another chat on the widget
- **Then:** that window stays in front with the report and its words, and the home window does not come forward;
  when I close the report, the chat I tapped is in that window, and the first chat still holds its words
- **What's new:** on the iPad, a Larry widget tap while a report is up in Chat's own window opens the chat behind the
  report in that window; the home window no longer comes forward over it.

### User Story 1761:

- **Summary:** Unread chats with Larry, on my watch face
- **Status:** built in ce7980413; the count and its words host-tested (WatchGlanceTests); its faces seen in the watch simulator's gallery; not yet seen on a watch face
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, glancing at my watch
- **I want** to see how many chats have a reply I haven't read
- **so that** I know Larry answered without opening anything

#### Acceptance Criteria:
- **Scenario:** A count on the face
- **Given:** the *Unread* complication on my face, and Larry replied in two chats I haven't opened
- **When:** I look at my watch
- **Then:** it shows 2; in the wide spot, "2 unread chats" and how long ago it was counted; a dash before any count

### User Story 2000:

- **Summary:** A chat read on the phone, the laptop or the watch lowers the unread count on my watch face
- **Status:** built in ce7980413 and e0bae8b1; host-tested (rung 1) in WatchGlanceFeedTests for the push rule and WatchSeenTests for watch read marks. The watch-to-phone relay and the face update still need paired devices.
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"; reading on the watch counts since stories 2027–2030, bead context-grabber-7mlv: Larry, 2026-12-03)

#### Use Case:
- **As** Igor, glancing at my watch
- **I want** a chat I read elsewhere to leave the count
- **so that** the face never sends me to a reply I have seen

#### Acceptance Criteria:
- **Scenario:** Read elsewhere
- **Given:** the face shows 2 and the iPhone is near
- **When:** I read one of those chats on the phone, the laptop or the watch, and the iPhone's Grabber learns of it
- **Then:** the face shows 1 within about a minute, or as soon as Apple's limit on face updates allows, and the
  decisions count beside it keeps its own time

### User Story 2001:

- **Summary:** A late, older chat read never leaves an old unread count
- **Status:** built in ce7980413; host-tested (rung 1) in ChatReadClockTests for selection of the newer list and WatchGlanceFeedTests for late counts. Since 20d561b11 an overtaken phone refresh still reads decisions and goes on retrying. Since 25aafc39c only a failure the phone's list shows stops an older read, one only the watch or the background check heard stopping nothing (ChatReadClockTests). Overlapping reads still need an app check.
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, glancing at my watch
- **I want** a slow, older read to change nothing
- **so that** the number on the face is the newest one known

#### Acceptance Criteria:
- **Scenario:** A late older read
- **Given:** the face shows 3, and the iPhone finds 3 again while a slower Chats read for the watch is still running
- **When:** the slower read ends with 2
- **Then:** the face ends at 3, and the watch is given the newer list

### User Story 2002:

- **Summary:** Tapping the unread count opens Chats
- **Status:** built in ce7980413; its link host-tested (WatchGlanceTests); the tap not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-lv6d (Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)")

#### Use Case:
- **As** Igor, with a reply waiting
- **I want** the unread count to open Chats directly
- **so that** I am one tap from the reply

#### Acceptance Criteria:
- **Scenario:** Tapping it
- **Given:** the complication on my face
- **When:** I tap it
- **Then:** the watch opens Chats directly

### User Story 2003:

- **Summary:** A reply I saw never notifies again because of a slow read
- **Status:** built in 69eb5723, e06b7637; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, hearing back from Larry
- **I want** each reply to notify me at most once
- **so that** a notification always means something new

#### Acceptance Criteria:
- **Scenario:** A background check's read ends late
- **Given:** a background read that began before the chat list showed me Larry's newest reply
- **When:** that older read ends
- **Then:** that reply notifies neither now nor at the next check

### User Story 2004:

- **Summary:** A slow background check still tells me about the newest reply
- **Status:** built in 69eb5723, e06b7637; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, away from Grabber
- **I want** the check to use the newest list read
- **so that** a reply isn't held back by a slow read

#### Acceptance Criteria:
- **Scenario:** A newer list arrived behind Home
- **Given:** a background read on its way, and a newer read behind Home that found a reply I haven't seen
- **When:** the older read ends
- **Then:** that newest reply notifies

### User Story 2005:

- **Summary:** A late answer or failure never sets the chat list back
- **Status:** built in 69eb5723; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, opening my chats
- **I want** the next read to start from the newest list
- **so that** an old list never comes back

#### Acceptance Criteria:
- **Scenario:** An older read ends last
- **Given:** a newer read has already brought the list
- **When:** an older read ends with an old list or a failure
- **Then:** the next read that finds nothing changed still shows the newer list

### User Story 2006:

- **Summary:** The watch gets the newest chat list
- **Status:** built in 69eb5723, e06b7637; the rule host-tested (ChatListCacheTests); the overlapping reads themselves not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, reading my chats on the watch
- **I want** the newest list the phone has
- **so that** a slow read doesn't show me old chats

#### Acceptance Criteria:
- **Scenario:** The watch's read ends after a newer one
- **Given:** the watch asked for the chats, and a read begun later has already got through
- **When:** the watch's read ends
- **Then:** the watch gets the newer list

### User Story 2025:

- **Summary:** A reply I see in a list opened from memory never notifies
- **Status:** built in e06b7637; no test covers it; not yet seen in the app
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, opening my chats while a slow read is on its way
- **I want** the replies on screen to count as seen at once
- **so that** I'm not notified about what I'm looking at

#### Acceptance Criteria:
- **Scenario:** The list opens from memory
- **Given:** a read behind Home already brought a new reply, and a slower background read is on its way
- **When:** I open the chat list and see that reply, then the background read ends
- **Then:** that reply doesn't notify, even if the read started by opening the list hasn't finished or fails

### User Story 2026:

- **Summary:** A failed newer read doesn't give the watch an old list
- **Status:** built in e06b7637, 119982ab and ebefdab6 (the watch's list published only after the read order is settled); the watch's answer host-tested through the phone's read order and list cache together (ChatReadClockTests, the three reads in order); the watch's request for its chats run on the iPhone simulator through the phone's real handler against the fake Cockpit (`GRABBER_WATCH_REQUEST=threads` in the chat smoke, 898dda24: it passes on ebefdab6 and fails on 119982ab, which aborted on Swift's exclusivity check); the overlapping reads not yet seen in the app, and a real watch not yet tried
- **Spec:** [Chat](../superpowers/specs/2026-10-25-native-chat-design.md)
- **Issues:** bead context-grabber-zzri

#### Use Case:
- **As** Igor, reading my chats on the watch
- **I want** never an older list than one that got through, even after a failed read
- **so that** a failure doesn't bring back old chats

#### Acceptance Criteria:
- **Scenario:** A still newer read failed
- **Given:** three reads, of which the newest failed and the middle one brought the list
- **When:** the watch's read, the oldest, ends
- **Then:** the watch gets nothing, never the oldest read's list, and the next refresh shows the newest list

### User Story 2027:

- **Summary:** A reply I read on the watch counts as read
- **Status:** built in e0bae8b1 and 715e54df; ordered marks and the request body host-tested (rung 1) in WatchSeenTests and ChatTests. The dwell still needs a simulator check and the relay needs paired devices.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** a reply to count as read once I have seen its end
- **so that** the unread count never sends me to a reply I have read

#### Acceptance Criteria:
- **Scenario:** A reply I read on the watch counts as read
- **Given:** a chat with one unread reply
- **When:** its end stays on screen a moment while I look at the thread
- **Then:** the Cockpit has it read, and the watch, the phone and the laptop stop showing the chat as unread

### User Story 2028:

- **Summary:** A reply I haven't seen to its end stays unread
- **Status:** built in e0bae8b1; skipped, hidden and attachment-only replies host-tested (rung 1) in WatchSeenTests. The Cockpit's same-second refusal still needs a paired relay check.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** a reply I skipped to stay unread
- **so that** I never miss one

#### Acceptance Criteria:
- **Scenario:** A reply I haven't seen to its end stays unread
- **Given:** a chat with two unread replies
- **When:** I see the end of the newer one only
- **Then:** both stay unread

### User Story 2029:

- **Summary:** A read mark that couldn't go goes again
- **Status:** built in e0bae8b1; offering a failed mark again host-tested (rung 1) in WatchSeenTests. Timed rereads after a connection failure still need paired devices.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** a mark that failed to go by itself later
- **so that** a lost connection never leaves a read reply unread

#### Acceptance Criteria:
- **Scenario:** A read mark that couldn't go goes again
- **Given:** a reply whose end I saw while the Cockpit was out of reach
- **When:** the watch retries while the thread is open and can read it again
- **Then:** the reply is marked read

### User Story 2030:

- **Summary:** A cut reply says there is more
- **Status:** built in e0bae8b1 and 715e54df; the cut indicator host-tested (rung 1) in WatchSeenTests. The line's dwell still needs the simulator launch hook check.
- **Spec:** [Grabber on the Apple Watch](../superpowers/specs/2026-12-02-watch-app-design.md), *A thread*
- **Issues:** bead context-grabber-7mlv (Larry, 2026-12-03)

#### Use Case:
- **As** Igor, reading a chat on my watch
- **I want** to see that a long reply goes on
- **so that** I know to read the rest on the phone

#### Acceptance Criteria:
- **Scenario:** A cut reply says there is more
- **Given:** a reply too long for the watch
- **When:** I reach the end of what the watch shows
- **Then:** it ends with "… more on phone", and the reply counts as read once that line has been on screen a moment

### User Story 2041:

- **Summary:** Snoozing a decision from the wrist in two taps
- **Status:** built in [611b97adb](https://github.com/idvorkin/context-grabber/commit/611b97adb); the request, the phone's answer and the wrist's landing host-tested (WatchSnoozeTests), the screens seen in the watch simulator from the GRABBER_WATCH_SNOOZE hook; snoozing for real needs Igor's wrist (bead context-grabber-utv3)
- **Spec:** [Grabber on the Apple Watch — Snoozing a decision](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-utv3

#### Use Case:
- **As** Igor, with a decision on my watch that I can't settle right now
- **I want to** snooze it from the wrist with the same choices the iPhone gives me
- **so that** it leaves my lists until a better time without my reaching for the phone

#### Acceptance Criteria:
- **Scenario:** Snoozing an open ask
- **Given:** an open ask on the watch, with the iPhone and the Cockpit reachable
- **When:** I tap *Snooze* and then *Tomorrow morning* (or *Later today*, or *Next week*, the iPhone's three)
- **Then:** the ask is snoozed as the iPhone's Inbox snoozes it, the watch says "Snoozed until …" with when it wakes, and the ask leaves the list on the watch, the iPhone and the Cockpit until it wakes

### User Story 2042:

- **Summary:** A wrist snooze with the iPhone out of reach says not sent
- **Status:** built in [611b97adb](https://github.com/idvorkin/context-grabber/commit/611b97adb); "— not sent" and the ask kept host-tested (WatchSnoozeTests) and seen in the watch simulator; for real needs Igor's wrist (bead context-grabber-utv3); one outcome mapper and one landing shared with an answer in [95512b20d](https://github.com/idvorkin/context-grabber/commit/95512b20d) (bead context-grabber-85wi), host-tested (WatchTapTests: both taps say and land the same but for a taken tap's line), the phone and watch apps built for the simulator
- **Spec:** [Grabber on the Apple Watch — Snoozing a decision](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-utv3

#### Use Case:
- **As** Igor, snoozing a decision on my watch
- **I want to** be told plainly when the snooze didn't go
- **so that** I never think a decision is put off when it isn't

#### Acceptance Criteria:
- **Scenario:** No way to the Cockpit
- **Given:** an open ask on the watch, and the iPhone out of reach or unable to reach the Cockpit
- **When:** I snooze it
- **Then:** the watch says "Can't reach your iPhone — not sent" (or "Can't reach the Cockpit — not sent"), the ask stays with its options and *Snooze*, and nothing is sent later by itself

### User Story 2043:

- **Summary:** A wrist snooze that may have gone is checked, not sent twice
- **Status:** built in [611b97adb](https://github.com/idvorkin/context-grabber/commit/611b97adb); host-tested (WatchSnoozeTests: read again, never resent, never "not sent"); for real needs Igor's wrist (bead context-grabber-utv3); one outcome mapper and one landing shared with an answer in [95512b20d](https://github.com/idvorkin/context-grabber/commit/95512b20d) (bead context-grabber-85wi), host-tested (WatchTapTests: both taps say and land the same but for a taken tap's line), the phone and watch apps built for the simulator
- **Spec:** [Grabber on the Apple Watch — Snoozing a decision](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-utv3

#### Use Case:
- **As** Igor, snoozing a decision on my watch
- **I want to** know when the watch can't tell whether my snooze went
- **so that** I'm not told "not sent" about a snooze that landed

#### Acceptance Criteria:
- **Scenario:** Sent, but nothing certain came back
- **Given:** an open ask on the watch, and a snooze the iPhone or the Cockpit took without the watch hearing back
- **When:** the wait runs out
- **Then:** the watch says "Couldn't confirm your snooze", reads the ask again without resending, and shows it open with its options or no longer open

### User Story 1799:

- **Summary:** My daily habits at the bottom of the watch's Chats
- **Status:** built in f5622a60 and 639c1595; host-tested (WatchHabitsTests: the phone's answer, its order and notes, the wire bodies), seen on the watchOS simulator from fixtures (GRABBER_WATCH_HABITS=1) and read from the iPhone simulator's strip through GRABBER_WATCH_REQUEST (habits → all five); the phone's real strip on the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, with my watch on and the phone in a bag
- **I want to** see at a glance which of my daily habits today already counts and how long since the others
- **so that** I know what's left today without taking out the phone

#### Acceptance Criteria:
- **Scenario:** Scrolling to the bottom of Chats
- **Given:** the phone in reach, with Gym checked today, Journal last written three days ago and two balloons today
- **When:** I open Grabber on the watch and scroll past *Done*
- **Then:** the last line shows Gym, Meditation, Journal, Balloons and Magic in the phone's order and drawings: Gym
  green with ✓, Journal grey with *3d*, Balloons with 2, and the others as the phone shows them

### User Story 2044:

- **Summary:** Before the phone has answered, the watch's habits say unknown
- **Status:** built in f5622a60 and 639c1595; host-tested (WatchHabitsTests: only the watch's own today is today), seen on the watchOS simulator with no paired iPhone (GRABBER_WATCH_HABITS=0: real Chats, *?* before a first answer); on the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, opening Grabber on my watch first thing
- **I want** the habit line never to invent values
- **so that** I don't mistake yesterday's or made-up habits for today's

#### Acceptance Criteria:
- **Scenario:** Before the phone has answered today
- **Given:** the watch has never read the strip, or last read it on an earlier day
- **When:** I scroll to the habit line
- **Then:** each habit shows its drawing with *?*, and VoiceOver says unknown, never yesterday's values as today's

### User Story 2039:

- **Summary:** A tap on the watch checks a habit on the phone
- **Status:** built in f5622a60, 639c1595 and 2367798e; the wire bodies host-tested (WatchHabitsTests); the iPhone simulator smoke through GRABBER_WATCH_REQUEST (habits, habit:journal, habits again: journal 0 → 1, logged daily_strip via watch); a real tap from the wrist reaching the phone and the iPad needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, just back from my desk with only my watch to hand
- **I want to** tap a habit on my wrist to mark it
- **so that** recording it takes a second, and the phone and the iPad agree

#### Acceptance Criteria:
- **Scenario:** Checking a habit from the wrist
- **Given:** the phone in reach and Journal not yet written today
- **When:** I tap Journal on the watch's habit line
- **Then:** Journal turns green on the watch, the phone's strip shows Journal done, and the iPad follows as it does for
  a tap on the phone

### User Story 2045:

- **Summary:** A tap on the watch counts one more of a counter habit
- **Status:** built in f5622a60 and 639c1595; the counter's value in the phone's answer and the tap's wire body host-tested (WatchHabitsTests); a counter tap not yet run on a simulator; a real tap from the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, having just blown a balloon
- **I want to** add it from my wrist
- **so that** the count on the phone is right without reaching for it

#### Acceptance Criteria:
- **Scenario:** Counting a balloon from the wrist
- **Given:** the phone in reach and two balloons today
- **When:** I tap Balloons on the watch's habit line
- **Then:** the watch and the phone's strip both show three balloons

### User Story 2046:

- **Summary:** A second tap on the watch takes a check back
- **Status:** built in f5622a60 and 639c1595; the phone takes it back with the strip's own tap; not yet run on a simulator; a real second tap from the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, who tapped Journal on my watch by mistake
- **I want to** tap it again to undo it
- **so that** a slip of the finger doesn't leave a false check

#### Acceptance Criteria:
- **Scenario:** Taking a check back from the wrist
- **Given:** the phone in reach and Journal checked today by a tap
- **When:** I tap Journal on the watch's habit line
- **Then:** Journal is no longer checked on the watch or the phone's strip

### User Story 2047:

- **Summary:** A check the timer, breathing or Health supplied stays on a watch tap
- **Status:** built in f5622a60 and 639c1595; the fixed check in the phone's answer host-tested (WatchHabitsTests); the wrist's failure tap needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, who finished a Gym Timer workout today
- **I want** the watch not to let me undo what the timer recorded
- **so that** the strip stays true to what I actually did

#### Acceptance Criteria:
- **Scenario:** Tapping a check the Gym Timer supplied
- **Given:** the phone in reach and Gym checked today by the Gym Timer
- **When:** I tap Gym on the watch's habit line
- **Then:** Gym stays checked on the watch and the phone, and the wrist gives a light failure tap

### User Story 2040:

- **Summary:** With the phone out of reach, the habit line says so and a tap changes nothing
- **Status:** built in f5622a60 and 639c1595; the greyed line and 'Can't reach your iPhone' seen on the watchOS simulator (GRABBER_WATCH_HABITS=away); the real out-of-reach tap needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, on a run with the phone at home
- **I want** the watch to be honest about what it can't record
- **so that** I never think a habit counts when the phone never got it

#### Acceptance Criteria:
- **Scenario:** Tapping a habit with no phone
- **Given:** the phone out of the watch's reach
- **When:** I scroll to the habit line and tap Gym
- **Then:** the line shows what it last read, greyed, naming what it can't reach; the tap says it wasn't sent, Gym
  doesn't turn green, and nothing is sent later by itself

### User Story 2048:

- **Summary:** A watch tap with no answer is checked, never sent twice
- **Status:** built in f5622a60, 639c1595 and 2367798e; not host-tested (the watch's link to the phone has no host test) and not run on a simulator (the watch simulator has no paired iPhone, bead 16dt); a lost reply on the wrist needs Igor's watch (bead context-grabber-m6fn)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md), "Today's habits"
- **Issues:** bead context-grabber-m6fn (Igor via Larry, 2026-12-06)

#### Use Case:
- **As** Igor, tapping Balloons as the phone drops the answer
- **I want to** know the watch can't tell whether my tap landed
- **so that** a balloon is never counted twice or a check undone by a retry

#### Acceptance Criteria:
- **Scenario:** A tap that left with no answer
- **Given:** the phone in reach as I tap Balloons, but its answer never comes back
- **When:** the wait runs out
- **Then:** the line says *Not confirmed — check the phone*, greyed, never sends the tap again, and reads the phone's
  strip again shortly, or once the phone is back in reach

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

---

### User Story 2007:

- **Summary:** The Smart Stack card shows the top decision and its recommended option
- **Status:** built in 9a49eb572 and 38190c717, its push capped in bytes as well as characters in 52a8fd838; host-tested (WatchDecisionCardTests); drawn at the 46 mm Smart Stack size in the watch simulator's gallery (a long title keeps one line beside the option); not yet seen in a watch's Smart Stack
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, looking at my watch
- **I want** the first waiting decision and what Larry recommends on a card
- **so that** I know what's being asked without opening anything

#### Acceptance Criteria:
- **Scenario:** A decision waits
- **Given:** a decision read within the hour, with a recommended option
- **When:** I see the *Top decision* card
- **Then:** it shows the decision's title, the recommended option, how many wait and how long ago they were read

---

### User Story 2008:

- **Summary:** An old reading on the card says it is old
- **Status:** built in 9a49eb572; host-tested (WatchDecisionCardTests); its old card seen in the watch simulator's gallery; not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, with my iPhone out of reach for a while
- **I want** the card to say when its reading is old
- **so that** I never take an old recommendation for a current one

#### Acceptance Criteria:
- **Scenario:** The reading is over an hour old
- **Given:** the card's last reading is over an hour old
- **When:** I see the card
- **Then:** it says "As of" with the reading's age and shows no recommended option

---

### User Story 2049:

- **Summary:** An unchanged decision stays current on the card while the iPhone reads
- **Status:** built in [62bf0edc2](https://github.com/idvorkin/context-grabber/commit/62bf0edc2), [f81fe9a9](https://github.com/idvorkin/context-grabber/commit/f81fe9a9), [4990403a](https://github.com/idvorkin/context-grabber/commit/4990403a) and [867d36ff](https://github.com/idvorkin/context-grabber/commit/867d36ff) (no separate 55-minute wait for the face: every resend above the reserve wakes it); host-tested (WatchGlanceResendTests: the resend at 45 minutes, the card never old while the iPhone reads, nor on the face above the reserve, at most about 32 a day); not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-1yhr

#### Use Case:
- **As** Igor, with the same decision waiting all afternoon
- **I want** the *Top decision* card to keep showing it as current, with its recommended option
- **so that** "As of" means my iPhone really is out of reach, not that nothing changed

#### Acceptance Criteria:
- **Scenario:** The same decision for over an hour
- **Given:** the iPhone in reach and reading the decisions, the same top decision for over an hour, and more than 20 of the day's complication updates left
- **When:** I look at the card on the face
- **Then:** it shows the decision and its recommended option, never "As of", because the iPhone tells the watch again once what it last sent is 45 minutes old, at most one more message about every 45 minutes

---

### User Story 2053:

- **Summary:** A resend keeps 20 of the face's daily updates for real changes
- **Status:** built in [f81fe9a9](https://github.com/idvorkin/context-grabber/commit/f81fe9a9), [4990403a](https://github.com/idvorkin/context-grabber/commit/4990403a) and [867d36ff](https://github.com/idvorkin/context-grabber/commit/867d36ff) (every resend above the reserve wakes the face, about every 45 minutes); host-tested (WatchGlanceResendTests: a resend plain at 20 left, on the complication above that, a real change still on it, and a whole day on the face never "As of" above the reserve); not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** bead context-grabber-1yhr

#### Use Case:
- **As** Igor, with a Grabber complication on the face and the same decision waiting all day
- **I want** the iPhone's resends to spend only part of the face's 50 complication updates a day
- **so that** a new decision or a new unread chat still wakes the face late in the day

#### Acceptance Criteria:
- **Scenario:** The same top decision told again
- **Given:** a Grabber complication on the face, and the same top decision told again after 45 minutes
- **When:** the iPhone sends it
- **Then:** it wakes the face about every 45 minutes until 20 of the day's complication updates remain (at most 30 a day, fewer when real changes use some), with about 32 resends in all; otherwise it goes as an ordinary message that refreshes the card when the watch app next runs

---

### User Story 2009:

- **Summary:** The card says calmly when nothing waits
- **Status:** built in 9a49eb572; host-tested (WatchDecisionCardTests); its empty card seen in the watch simulator's gallery; not yet seen on a watch
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, with nothing to decide
- **I want** the card to say so plainly
- **so that** an empty card doesn't look broken

#### Acceptance Criteria:
- **Scenario:** None waiting
- **Given:** a reading within the hour with no decisions
- **When:** I see the card
- **Then:** it says "No decisions waiting"

---

### User Story 2010:

- **Summary:** Tapping the card opens that decision
- **Status:** built in 9a49eb572; its link host-tested (WatchDecisionCardTests); the tap not yet seen on a watch (`simctl openurl` fails on watchOS)
- **Spec:** [Grabber on the Apple Watch — What Igor sees](../superpowers/specs/2026-12-02-watch-app-design.md)
- **Issues:** Igor, 2026-12-02, through Larry on igor2-88g.2007: "All but (d)"

#### Use Case:
- **As** Igor, ready to answer
- **I want** a tap on the card to open the decision it shows
- **so that** I am on it with no screen between

#### Acceptance Criteria:
- **Scenario:** Tapping it
- **Given:** the card shows a decision
- **When:** I tap it
- **Then:** the watch opens that decision directly, read afresh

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

### User Story 1788:

- **Summary:** The share card opens ready to type
- **Status:** native app only: implemented in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048); verified by `ShareCardUITests` (iPhone 17 and iPad Pro 11-inch simulators: a Safari link; the keyboard is up with no tap). Text, picture and file shares use the same field and were not driven; not on a device yet
- **Issues:** [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client sharing something with a thought about it
- **I want to** start typing the moment the card appears
- **so that** the thought goes down before I lose it

#### Acceptance Criteria:
- **Scenario:** The card appears
- **Given:** I share a link, some text, a picture or a file
- **When:** the card comes up, the chats still being read
- **Then:** the cursor is in *Message*, the first thing on the card, and the keyboard is up

### User Story 1789:

- **Summary:** A late list of chats leaves my typing alone
- **Status:** native app only: implemented in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048); verified by `ShareCardStateTests` (host) and `ShareCardUITests` (iPhone 17 and iPad Pro 11-inch simulators, the list held four seconds); not on a device yet
- **Issues:** [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client typing while the Cockpit is slow
- **I want to** keep typing as the chats arrive
- **so that** nothing is lost and no word goes elsewhere

#### Acceptance Criteria:
- **Scenario:** The list arrives while I type
- **Given:** the card is open, I am typing, and the Cockpit takes four seconds
- **When:** the chats appear
- **Then:** my words are all there, the next letter lands in *Message*, and *New chat* is still ticked

### User Story 1790:

- **Summary:** I can ask for the chats again
- **Status:** native app only: implemented in [68ce48048](https://github.com/idvorkin/context-grabber/commit/68ce48048); verified by `ShareCardStateTests` (host) and `ShareCardUITests` (iPhone 17 and iPad Pro 11-inch simulators, after a 502); not on a device yet
- **Issues:** [#1620](https://github.com/idvorkin/context-grabber/issues/1620)
- **Spec:** [Chat with Larry in Grabber Native — Sharing into a chat that is already going](../superpowers/specs/2026-10-25-native-chat-design.md)

#### Use Case:
- **As** Larry's client whose chats could not be listed
- **I want to** retry from the card
- **so that** I don't have to share again to pick a chat

#### Acceptance Criteria:
- **Scenario:** Retry after a failure
- **Given:** the card says the chats could not be read, and the Cockpit is back
- **When:** I tap *Retry*
- **Then:** the chats are listed and my words are still in *Message*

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
