# Everything off the phone: the stats archive — Design Spec

Bead context-grabber-3il. Igor, Cockpit chat 2026-10-19: *"let's archive all the stats we can do it every four hours.
Be sure to Delta stamp them somehow so we don't get duplicates. Should work for history as a one off, and then as
habits happen. Then maybe final daily batch. Since all guid marked no duplicates."* Part of the
[Swift-native app](2026-10-04-swift-native-app-design.md).

## Summary

The phone keeps its location trail thirty days and reads Health only when Today looks. Everything Grabber Native
collects now goes, on its own, to a permanent archive on the Cockpit (its story 124): the trail's points, every
Health sample type the mirror reads and the daily strip's days, a few hours' worth at a time, the whole history the first time. Nothing is
ever there twice.

## Goals

- Every record the app collects is in the archive within a few hours of being collected, without Igor doing
  anything, and losing or replacing the phone loses none of it.
- The first run sends the whole history Health and the trail hold, in pages, over as many runs as it takes.
- A record is archived once: a lost answer, an overlapping page, a re-imported trail or a reinstall never doubles
  it.
- Deletions reach the archive too (a sample Health removed is marked, not silently absent).
- The daily strip's days are archived too (story 271; Igor, 2026-10-19: *"Did it include when I did balloons and
  magic, not just health?"*): gym, meditation, journal, balloons and magic, each day's value as the strip shows it,
  every device's taps included.

## Non-goals

- A screen of its own: the archive runs silently. What it did is in the session log, and one section in Settings
  says whether it is caught up (below).
- The activity log and the accessory log (a follow-up stream each). So the gym and meditation days the strip turns
  green from a finished Gym Timer workout or a Box breathing session are not in the strip's streams; a day Health
  counts is already in Health's own streams.
- Health's free-form metadata, workout routes, or samples of types the mirror does not read.
- Reading the archive back on the phone.

## What Igor sees

Nothing, by design. With the Cockpit reachable, the app sends what is new every four hours or so, once more when
it comes to the front after that long, and once at the end of the day (heart rate, resting heart rate and HRV sooner, as Health delivers them: [Heart
rate as it comes](#heart-rate-as-it-comes)); a first run after install sends history in
pages, carrying on across runs until it is caught up. Off the tailnet, nothing is sent and nothing is lost: the
next run picks up exactly where the last successful page ended. Health is never asked for access by the archive;
Today asks, and until it has, only the trail and the strip are archived. While the phone is locked Health cannot be
read, so a run then sends only the trail and the strip, says so once, and the next time the app comes to the front Health's share goes. On the simulator nothing is sent unless a launch hook
names where.

**The trail is never pruned ahead of the archive.** The phone's retention (thirty days unless Igor lowers it) deletes
an old point only once the archive has taken it. If the Cockpit is out of reach for longer than the retention, or it
refuses a page, the points it has not taken stay on the phone, however old, until it has; the prune's log line says
how many it kept, and the footer under Places' tracking settings says that such points stay. On a simulator with no
archive to send to, retention prunes by age alone.

## Every heart-rate reading, the newest year first

Igor, 2026-11-25, asking Larry for the heart-rate shape of his HIIT workouts: the archive's heart rate stopped at
2025-11-13, and a 41-minute HIIT held 4 readings where the Watch took one every few seconds.

- **Every reading in a workout.** During a workout the Watch keeps its heart rate as a few samples that each hold
  a run of readings, one every few seconds. The archive keeps each reading as a record of its own (when, the value,
  and the sample it came from), beside the sample itself, so a workout's heart-rate curve is whole in the archive.
  A reading archived twice is still one record. A running total kept the same way (steps, active energy, distance
  during a workout) stays one record, so a day's sum counts it once.
- **The newest year first.** Health hands its history over in the order it was stored, so a phone restored from a
  backup sends years of old history before the readings since the restore. For the busy types (heart rate, steps,
  active energy, walking distance) the archive also walks the last 400 days newest-first, alongside the oldest-first
  history, then keeps up with what's new, each time going back over the last day it sent, because the Watch syncs
  some readings hours after the phone wrote later ones. Both walks feed the same stream, so a record either walk
  sends is still there once. Settings names the newest-first walk apart from its stream ("Heart Rate, last 400
  days").
- **Big pages still go.** A page that grows past what the Cockpit takes in one batch, once a workout's readings are
  in it, goes as several batches; the stream's place moves on only once every batch of the page is taken.

## When a run is due

The app comes to the front, or launches, and asks whether to run. The answer comes from how the last counted run
ended, the same state the Settings section reads, never from the clock alone:

- **Never run:** due now.
- **Caught up**, or **still sending its history** (some stream reached its page limit, or iOS cut the run short):
  due four hours after that run started.
- **Cockpit out of reach** (a page got no answer): due at the next time the app comes to the front, however soon. A
  run that never reached the Cockpit holds nothing off, so coming back onto the tailnet and opening the app sends
  what waited, instead of four hours later.
- **Refused** (the Cockpit answered with a 4xx for some stream) or **could not be read on the phone**: due four hours
  after that run started. The Cockpit was reached, or the phone could not read its own data; running again at once
  would only fail the same way.

When more than one stream stopped, the Cockpit being out of reach wins, then a refusal, then an unreadable stream.

**A locked run is not counted.** A run that found the phone locked (Health cannot be read) changes neither the state
nor Settings, so the next time the app comes to the front is due by the run before it. Background tasks (the refresh
and the end-of-day batch) run whenever iOS starts them, whatever the state.

### Heart rate as it comes

Igor, on a call on 2026-11-25 (bead context-grabber-jimz): *"Can Context Grabber be grabbing and uploading my heart
rate whenever it gets a new reading?"*

Heart rate, resting heart rate and HRV don't wait for the four-hourly run. When Health saves a new sample of any of
them on the phone, Health wakes Grabber, even in the background, and a run goes then: the same run as any other,
every stream's delta, so nothing is sent twice.

- **The phone is locked:** Health can't be read while it is, and most heart rate lands then, because the Watch syncs
  to a phone in a pocket. iOS wakes no app at an unlock, so the run goes the next time Grabber runs with the phone
  unlocked: a later Health wake, the unlock itself if Grabber is still awake, opening Grabber, or a background refresh
  (an ordinary run). That a locked wake is waiting survives a suspension or a relaunch.
- **Health is answered quickly:** a wake's run is short and holds the background time it asks iOS for; if that runs
  out, the run stops where its last page left it and Health is told the wake was handled, so Health keeps waking
  the app. A wake while a run is already going rides along on it.
- **A burst of wakes** (the Watch syncs all three types at once): wakes within a minute of a run share it.
- **How often it really comes is iOS's call:** Health wakes an app at most once per its frequency, and a heart rate
  sample reaches the phone only when the Watch syncs it, so expect batches minutes to tens of minutes apart rather
  than every reading. Each wake says in the session log how many new heart-rate samples there were and how old the
  newest was, so the real cadence can be read off the phone.
- **Live heart rate during a call**, every few seconds, needs a Watch workout session. It is a separate feature
  (bead context-grabber-w6po).
- A simulator or a Mac build sends nothing, as for every other stream.

### Places as they come

Larry, 2026-12-06, with Igor in New York on trip mode: background location points sat on the phone for up to 7.5 hours
before they reached the archive (median 23 min). Only a Health wake started a run in the background, a Watch off for
the night started none, and iOS never ran the four-hourly background refresh.

- **While the app isn't on screen, new location points start a run** when the last run began 15 minutes or more ago:
  the same run as any other, every stream's delta, so nothing is sent twice. Points stored while a run is going wait
  for the next run if it has already sent the location stream. Locked or not makes no difference: location and the strip are readable while locked; Health waits as above.
- **It is short:** a few pages, under the background time it asks iOS for; if that runs out the run stops where its last
  page left it.
- **On screen it does nothing new:** the foreground and four-hourly runs stand as they are.
- **Each decision is in the session log** (ran, too soon, or during a run), with the battery's level and whether it is
  charging, so a day's drain can be read next to how often points went up.
- **Nothing that arrives during a run is left behind** (bead context-grabber-0439): when anything that would start a
  run is turned away because a run is going (new location points, a Health wake riding along or coming too soon) after
  that run had already started the trigger's streams (the trail's points; heart rate, resting heart rate and HRV),
  that run makes one more pass before it ends, under the same background time, so what it had already passed goes up
  then rather than at the next trigger. The extra pass covers only those streams, so a burst of Health wakes doesn't
  read every stream twice; one turned away before the run reached its streams is sent by that same run and starts no
  extra pass. One rule for location and heart rate alike. The extra pass is never followed by another, so runs never
  chain, and it doesn't change what Settings says of the archive; the session log says it followed up, for which
  triggers and which streams.
- Expect points to reach the archive within about 15 minutes of arriving while points keep arriving, overnight
  included. The last points before the phone stops moving, when no run was going, go up with the next delivery,
  Health wake or opening of Grabber.

## In Settings

From the 2026-10-26 review (proposal P-3, picked by Igor). Settings has an **Archive** section, so a Cockpit out of
reach or a refused page is seen before it becomes a gap in Larry's week. Its first line is how the last run ended:

- *Caught up · 2 h ago* when every stream caught up; in red once that is more than a day old.
- *Cockpit out of reach · tried 10 min ago · last caught up 2 days ago* when the Cockpit did not answer.
- *Behind · last run 1 h ago · last caught up …* when some stream did not catch up for another reason.

The headline is red only for real trouble: when more than a day has passed since the last run that caught up or
made progress, that is, a run in which every stream caught up, was still sending its history or was cut short by
iOS (a stream read again from its start is still sending its history). So a fresh install, and a first backfill
that takes days of runs, are never red; a Cockpit out of reach turns red a day after the last run that got
anywhere, or a day after the first run when none ever has. The section follows a run that ends while it is open.
Under it, one line per stream that did not
catch up, by name (*Trail*, *Heart Rate*, *Strip: balloons*) and why: waiting for
the Cockpit, refused (with the Cockpit's status, in red), still sending its history, could not be read on the phone,
or cut short by iOS. A run that found the phone locked (Health cannot be read then) changes nothing here. Before the first run it says *Not run yet*; on a simulator with no archive address, *Not sent*.

## The daily strip

Each strip item is its own stream. A day's value can change long after the day itself: a tap just before midnight,
an earlier day marked by press and hold, a counter's week edited, or another device's taps arriving over iCloud
days later. The archive keeps the first copy of anything it is sent, so a strip record is never "the day" but one
observation of it: the day, the item, its value as the strip showed it then (counts added up across devices, a
check's latest change), and when the phone saw it. **The newest observation of a day is that day's value.**

- The first run sends every day the strip has ever counted; later runs send only the days whose value changed
  since the archive last heard about them, whenever that day was.
- A day taken back to nothing (a check un-ticked, a count stepped down to 0) is sent as 0, so the archive does not
  keep the old value as the newest.
- A value that goes 3 → 2 → 3 is three observations, and the last one wins.
- A lost answer can leave two observations with the same value; that changes nothing about which value wins.
- Each device sends its own view of the strip. Until a device has heard the others over iCloud, its view can be
  short of their taps, and its newer observation wins until the synced one follows.

## Explaining itself

- Each page sent is logged (`archive`, action page, with the stream, how many records, how many the Cockpit
  inserted and how many it already had — never a record).
- A page the Cockpit refuses (4xx) stops that stream with the reason in the log (`archive` refused); an unreachable
  Cockpit stops the run (`archive` failed) and the same page goes next time.
- Each run ends with one line (`archive_run`: the streams, pages, records, counts and why any stream stopped).

## Acceptance criteria

- With the Cockpit reachable and Today having asked for Health, a fresh install's first runs send every point in
  the trail and every Health sample of the mirror's types, in pages, and the Cockpit's counts show each record
  inserted exactly once; a second pass over the same history inserts nothing.
- Four hours after a run, with the app in the background, a refresh run sends what came since; the log shows it.
- A run while the phone is locked sends the trail and the strip, logs one line saying Health was skipped, and does not count as
  a run: the app's next time in front runs again and sends Health's share.
- A run that could not reach the Cockpit is due again the next time the app comes to the front; a run that caught
  up, or one the Cockpit refused, holds the next foreground run off for four hours.
- A run iOS cuts short keeps every cursor a taken page moved, and starts no stream after the one in flight.
- A daily batch delayed past midnight keeps its pending slot across refreshes and launches until it runs.
- An import that rolls back cannot contribute archived points or advance the archive past those points.
- Launching the app remains safe before the first archive run, including when an existing database is upgraded.
- A simulator sends archive data only to an explicitly supplied test destination; without one it sends nothing.
- With the Cockpit unreachable, a run stops at its first page with the reason, and the next reachable run sends
  that page again, which the Cockpit counts as new (not duplicate) the first time and duplicate thereafter.
- A trail imported from a Context Grabber export sends its points, and the Cockpit counts the ones it already had
  as duplicates.
- After the first run, the archive holds every day of balloons and magic (and every gym, meditation and journal
  check) with the value the strip shows; a run with no strip change sends nothing for the strip.
- Two balloons added to yesterday from the counter's week, or a day's taps arriving from the iPad, reach the
  archive on the next run as a newer observation of that day, and the newest observation per day matches the
  strip.
- A check un-ticked after it was archived reaches the archive as 0.
- A workout's heart rate reaches the archive as every reading the Watch took (about one every 5 s), not one value
  per stored sample; sending it twice inserts nothing.
- On a phone whose heart-rate history is still going over oldest-first, the last 400 days' heart rate, steps,
  active energy and walking distance reach the archive within the next few runs, newest first, and new readings keep
  arriving after that.
- A page bigger than one batch goes as several, and a run that stops between them (iOS taking the run back
  included) sends the whole page again next time, which the Cockpit counts as duplicates.
- A workout's steps, active energy and distance reach the archive as one record each, not once more per reading.
- Heart rate the Watch syncs after the phone sent newer readings still reaches the archive on the next run.
