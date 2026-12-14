# Gym Timer: controls for sweaty hands — design spec

**Date:** 2026-12-14
**Owner:** Igor
**Story:** [194](../../stories/06-gym-timer.md#user-story-194)
**Amends:** [LED display](2026-09-07-gym-timer-led-display-design.md) ("Everything else on the timer screen … is
unchanged"), [Custom preset](2026-09-07-gym-timer-custom-preset-design.md) (the chip row)
**From:** the UI review of 2026-12-13 (finding 4 of its top ten), chosen by Igor for a fix on 2026-12-14

## Summary

Igor uses the Gym Timer every day at the gym, with sweaty or chalky fingers and the phone at arm's length. The
review measured the controls: the preset chips about 31 pt tall, the gear a 19 pt glyph, *Log* a dim grey word that
looks disabled, and RESET 16 pt from START/STOP, so a slightly wide tap on STOP can reset the workout. This change
makes every control on the timer screen at least 44 pt in each direction, puts RESET clearly away from START/STOP,
and makes *Log* read as a live control. Nothing the timer does changes: the same controls, the same words, the same
cues and sounds, the same behaviour on every tap.

## Goals

- Every control on the timer screen answers a tap anywhere in an area at least 44 pt tall and 44 pt wide.
- RESET (and the stopwatch's LAP and RESET, the set counter's UNDO and RESET) can't be hit by a tap meant for the
  big round button beside it.
- *Log* reads as a button you can press, as bright as the gear.

## Non-goals

- The timer's audio, cues, voices, timing, Live Activity and session log events: unchanged.
- What any control does. RESET stays a plain tap, enabled when it is today; no long press, no confirmation.
- Folding *Log*, *Log Accessory Work* and the Sets tab together (the review's "three ways to log" finding), the
  two-week Gym sheet, and the iPad's empty space above the drums: separate findings, not this change.
- The turned face's layout, other than its RESET's size.

## User-visible behavior

**The top bar.** *Done* on the left, the gear and *Log* on the right, the title in the middle as today. Each of the
three answers a tap in at least a 44 pt square. The gear is drawn larger than today and in the same light grey as
*Log*; *Log* is no longer the dim, disabled-looking grey. Tapping *Log* still copies the timer log and shows *Copied*
for a moment in the same 44 pt square, with the gear in the same position.

**The preset chips.** The five chips (30 SEC, 1 MIN, 2 MIN, 5-1, CUSTOM) share the row's width equally and are each
at least 44 pt tall, with the words a little larger than today. The chosen chip is still the filled blue one; while a
workout runs the row is still dim and does nothing.

**START and RESET.** START/STOP/RESUME is the same 84 pt round button, centred under the face. RESET sits at the left
edge of the row, at least 44 pt tall, with a wide empty gap (at least 48 pt) between it and the round button. The
Stopwatch's row is LAP at the left edge, START/STOP in the middle and RESET at the right edge; the set counter's is UNDO,
+1, RESET, the same way. The side buttons' words are readable, not dim.

**The bottom.** *Log Accessory Work* and the three mode tabs (ROUNDS, STOPWATCH, SETS) are each at least 44 pt tall;
the unselected tabs' words are brighter than today, still quieter than the selected one.

**On its side.** The turned face's RESET (shown only while paused or finished) is at least 44 pt tall.

**The Custom sliders** (the sliders style of the Custom controls, chosen by a launch hook): their − and + buttons
are 44 pt circles.

## Acceptance criteria

1. **Chips.** Open the Gym Timer upright on an iPhone in Rounds mode: the five chips fill the row's width, each at least
   44 pt tall, the chosen one filled blue. Tap 1 MIN: the face reads 1:00, as before.
2. **Top bar.** The gear and *Log* each answer a tap in a 44 pt square; *Log* is as bright as the gear. Tap the gear:
   Timer settings opens. Tap *Log*: it reads *Copied*, and the pasteboard holds the timer log.
3. **RESET apart.** In Rounds mode, RESET's nearest edge is at least 48 pt from START's; RESET is at least 44 pt
   tall. START a workout, tap STOP: the workout pauses and the round is kept. Tap RESET: the face is ready again
   from round one, as before.
4. **Stopwatch and Sets.** In Stopwatch mode LAP and RESET sit at the row's two ends, each at least 48 pt from START;
   in Sets mode UNDO and RESET do the same around +1.
5. **The bottom.** *Log Accessory Work* and each mode tab are at least 44 pt tall; the unselected tabs read clearly
   on black.
6. **Turned.** On its side, paused, RESET is at least 44 pt tall and still resets.
7. **Nothing else changed.** A 30 SEC workout counts, cues and finishes exactly as before; the session log has the
   same events for the same taps.

## Rationale

- **Position, not a long press.** The review offered "make RESET a long press while running". That changes what a
  tap does, which this change rules out. Distance alone stops the near-miss: a thumb aimed at an 84 pt circle that
  lands 48 pt off-centre has left the circle, but not reached RESET.
- **Equal-width chips.** Five chips at 44 pt tall fit a phone's width only when they share it; equal widths also
  keep a short chip (5-1) as easy to hit as a long one (CUSTOM).
