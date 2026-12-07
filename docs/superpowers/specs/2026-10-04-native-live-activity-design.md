# Native Live Activity: the Gym Timer and Box breathing — Design Spec

**Status:** Drafted 2026-10-04 (Igor: the Gym Timer's countdown on the lock screen; then, the same day, "the Live
Activity must be reusable — Box breathing gets one too")
**Owner:** Igor
**Tracking:** bead `context-grabber-3ss` (the native port); stories [106](../../stories/06-gym-timer.md),
[125](../../stories/07-widgets-and-links.md), [166](../../stories/09-breathing.md)
**Part of:** [Swift-native app](2026-10-04-swift-native-app-design.md) — this brings the lock-screen countdown
forward from the widgets step; the home-screen widgets (Today tiles, the memdeck card) still wait for it. Box
breathing's side changes [Box breathing](2026-10-04-box-breathing-design.md): a session now keeps running with
the phone locked.

## Summary

While a Gym Timer workout or a Box breathing session runs, Grabber Native shows it on the lock screen and in the
Dynamic Island: what step it is in, how far along, and a countdown to the end of the step that runs by itself.
A locked phone on the bench is the gym clock; a locked phone on the cushion still says *Exhale*. A tap on it
lands on the screen it came from.

The card looks the same for both — a word, a line under it, a big countdown, a bar — and only what it says
differs. There is never more than one: starting one screen's card ends the other's.

## Goals

- Read the step, where you are in the whole, and the time left without unlocking (stories 106, 166).
- The countdown reaches zero at the step's true end, the same moment the next cue sounds.
- A tap on the lock-screen card or the island opens the app on the running screen (story 125), even when Igor
  had left that screen while the workout ran on (#791).
- Never a stale card: what the lock screen shows is what is running, or nothing.

## Non-goals

- Home-screen widgets and one-tap starts from them (story 114) — the widgets step.
- Controls on the card (pause, reset, stop from the lock screen). A tap opens the screen; the controls are there.
  The one exception is a call's *Hang up* (below): ending a call should not need the phone unlocked (Larry for Igor,
  2026-12-04, bead `context-grabber-pdf5`).
- The stopwatch and the set counter. Only Rounds mode has a card.
- Push-driven updates from a server. The app on the phone keeps it current.

## What Igor sees

### The Gym Timer, while the rounds run

| Phase | Lock screen | Island, compact | Colour |
|---|---|---|---|
| Ready count | *GET READY*, *Round 1/4*, the countdown, a bar over the ready count | *READY 1/4* · countdown | amber |
| Work | *WORK*, *Round 2/4*, the countdown, a bar over the round | *WORK 2/4* · countdown | red |
| Rest | *REST*, *Round 2/4*, the countdown, a bar over the rest | *REST 2/4* · countdown | green |

The colours are the timer face's: red working, green resting, amber getting ready.

### Box breathing, while the session runs

| Step | Lock screen | Island, compact |
|---|---|---|
| Inhale | *Inhale*, *Cycle 3 of 9*, the countdown to the end of the inhale, a bar over the step | *IN 3/9* · countdown |
| First hold | *Hold*, *Cycle 3 of 9*, … | *HOLD 3/9* · countdown |
| Exhale | *Exhale*, *Cycle 3 of 9*, … | *OUT 3/9* · countdown |
| Second hold | *Hold*, *Cycle 3 of 9*, … | *HOLD 3/9* · countdown |

Breathing's card is white on black, as quiet as its screen. The card appears at Begin, while the app is still in
front: through the moment of quiet before the first inhale it reads *Ready*, *Cycle 1 of 9* and counts down the
seconds to the first inhale (*READY 1/9* on the island), so a phone locked straight after Begin still has its
card.

### Both

The countdown is large and in fixed-width digits, so it does not jitter as it counts. When another app's
activity shares the island, the minimal view is the countdown alone. A long press on the island expands it to
the lock-screen content.

The countdown runs on the phone's own clock between steps: the app does not need to be awake every second for it
to be right. At each step the card changes to the next.

### Paused

The Gym Timer's STOP, or a tap on the breathing circle, freezes the card: *PAUSED* in amber (the timer) or white
(breathing), what it was paused on underneath (*WORK · Round 2/4*, *Inhale · Cycle 3 of 9*), and the time left
in the step as a still number. Resuming starts the countdown again from exactly where it stopped.

### Finished

- The Gym Timer: *DONE!* and *4 rounds completed*.
- Box breathing: *Done* and *4 min 48 s · 9 cycles*.

No countdown. The card stays on the lock screen for a few minutes so a glance afterwards still sees it, then
goes by itself.

### A call with Larry

From the tap on Call until the call ends, the card is the call's (bead `context-grabber-pdf5`, Larry for Igor,
2026-12-04):

- **Calling:** at the tap on Call the card reads *Calling Larry…*, with no timer yet, so a phone locked straight after
  the tap still has it (iOS only lets the app put up a card while it is in front, and the bridge can take seconds to
  answer). When the bridge answers it becomes the live call's card below.
- **A call that never connects:** if the bridge never answers, refuses, or Igor cancels before it does, the card
  reads *Call failed* for a few seconds (nothing at all for a cancel), then gives the card back to whatever held it
  before, or goes. It is never left reading *Calling…*.

- **Lock screen:** *Larry* (the agent's name, as the call screen shows it), a timer counting up from when the call
  connected, *Muted* under the name while the microphone is off, and a **Hang up** button. Hang up ends the call
  exactly as the call screen's Hang up does, without unlocking.
- **Island, compact:** a phone icon and the call's timer. **Minimal:** the phone icon. A long press shows the full
  card.
- **Colour:** green, as a phone call.
- **A tap** on the card or the island opens the call screen, from wherever the app was. It never places a call (a
  card left over from an ended call opens the call screen as it is). Whatever screen was in front closes first. A
  counting Gym Timer's screen closes but the workout keeps counting: only placing a call from inside the app pauses
  a workout. A Box breathing session in front ends as Back ends it, and the minutes breathed so far go to Health
  (under a minute, nothing).
- **Hang up** acts only on the call the card was made for, and only while that call is going; on a card left over
  from an ended call it does nothing. It never touches the timer or breathing.
- **When the call ends:** *Call ended* and its length (*Call ended · 12:34*) for a few seconds, then the card goes.
- **A redial** (the network changed under the call) keeps the card and its timer: it is the same call to Igor.

**Sharing with the other cards.** One card is shown at a time, with one exception for a call:

- **A Gym Timer counting** keeps the lock-screen card while a call is live; the call shows in the island alone.
  Igor runs timers during calls, and the countdown is what he needs at a glance. When the timer stops (paused,
  reset or finished), the call takes the lock-screen card too. When the call ends first, the timer's card simply
  goes on.
- **Box breathing, a paused or finished timer, or no card at all** gives way to the call. When the call ends,
  the card of anything still running comes back as it is now.

**With *Use the iPhone's call screen* on** (the setting from bead `context-grabber-6rkw`), iOS shows its own call bar and lock-screen
controls, so the app shows no call card of its own: never two. If the iPhone can't take the call, it goes on as an
ordinary call with its card.

### When it goes away

- **RESET** (the timer) or **Back** (breathing) removes the card at once.
- **Leaving the screen** removes it at once — the close button on breathing always; *Done* on the timer only when
  no workout is running (paused, finished or idle). A running rounds workout keeps its card while Igor is
  elsewhere in the app, as it does with the phone locked (#791, story 188); the card goes when that workout is
  paused off-screen (opening breathing, a call, the Cockpit or the eulogy song's player does this), reset, or
  finished and shown its few minutes.
- **Choosing a timer preset after the finish** is a RESET and removes it.
- **Starting the other screen** removes the first one's card; only one is ever shown, except that a counting Gym
  Timer and a live call share one (*A call with Larry*, above).
- **The app killed** (swiped away, or iOS ends it) can leave a card behind that no longer counts true. The next
  launch of the app removes it.

### When Live Activities are off

With Live Activities switched off for Grabber Native in Settings, both screens run exactly as before and nothing
shows on the lock screen. The session log says so once per session.

If iOS refuses the card for any other reason, the screen runs on without one and the log has one error saying
why. The card is not asked for again until that screen's next session, so a refusal never repeats at every step
or from a locked phone.

### The tap

A tap on the lock-screen card or the island opens the app on the screen it came from, still running (or paused,
or finished) as it was. Breathing's card only exists while its screen is open, so opening the app is opening
that screen. The timer's card can outlive its screen (a workout running while Igor looks at something else), so
its tap carries the timer's link: whatever is in front gives way and the timer comes up as it is now — never a
restart, never another preset.

## Acceptance criteria

- A 2 MIN workout running with the phone locked shows *WORK*, *Round 2/4* and a countdown during the second
  round; the countdown reaches zero within a second of the *go* or *rest* cue.
- A 5-minute session at 8 s, locked during the third cycle, shows *Exhale*, *Cycle 3 of 9* and a countdown that
  reaches zero as *Hold* is said; the voice keeps going with the phone locked.
- The island shows *WORK 2/4* (or *OUT 3/9*) and the countdown while another app is in front.
- Pausing shows *PAUSED* and a still time; resuming counts down again from it.
- The finish shows *DONE!* / *4 rounds completed* or *Done* / *4 min 48 s · 9 cycles*; the card is gone a few
  minutes later by itself.
- RESET, Back, leaving breathing, leaving the timer with no workout running, or a preset chosen after the
  finish remove the card at once.
- Leaving the timer with a rounds workout running keeps the card counting; the cues keep sounding.
- A tap on the card while it runs opens the app on its screen, from home or any other screen.
- After the app is swiped away mid-session and opened again, no card from that session remains.
- A breathing session locked straight after Begin shows *Ready* and the seconds to the first inhale, then the
  steps.
- With Live Activities off in Settings both screens run and nothing fails.
- A refused card is one error line in the log, not one per step.
- The session log has one line when the card appears, one at each step, pause and resume, and one when it goes,
  each saying whether iOS accepted it.
- A live call shows *Larry*, a timer counting up from the connection and *Hang up* on the lock screen, and a phone
  icon with the timer in the island; Hang up ends the call without unlocking; a tap opens the call screen.
- Muting shows *Muted*; unmuting takes it away.
- The call's end shows *Call ended · 12:34* for a few seconds, then nothing.
- A Gym Timer counting during a call keeps the lock-screen countdown, with the call in the island; pausing the timer
  puts the call on the lock screen.
- A breathing session during a call shows the call; ending the call brings breathing's card back.
- With CallKit on, no call card appears.
- At the tap on Call the card reads *Calling Larry…*; a call that fails, is cancelled or is never answered leaves no
  *Calling…* card behind, and whatever card was there comes back.
- A tap on the call's card opens the call screen, never dials, and leaves a counting timer counting; breathing in
  front ends as Back ends it and saves its minutes to Health.

## Known limits

- **Only the app moves the card from one step to the next.** Both screens keep the app running in the
  background for their cues, so it is awake at each step; if iOS stopped it anyway, the card would count to zero
  and stay on that step until the app ran again.
- **A paused card left behind by a killed app** stays until the next launch or until iOS removes it (hours).

## Rationale

- One card per session, changed at steps and pauses rather than every second: iOS rations Live Activity
  updates, and a countdown that runs on the phone's clock is both cheaper and exactly on time.
- One look for both screens: a third screen later (a call, a meditation) says what to show and gets the card.
- Breathing's tap needs no deep link because its card's life is its screen's life. The timer's tap carries one
  because, since #791, a workout outlives its screen — as the React Native app's did, its timer being one tab
  among several.
