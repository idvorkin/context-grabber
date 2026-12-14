# The Larry widget: decisions and chats on the home screen

Igor, 2026-12-03 (igor2-88g.2027): "I thought we were going to make a new large widget. I'm assuming we can have
multiple for the iPhone/iPad that show when I have open decisions and a list of chats to click. It should look kind of
like the Watch app actually because it's about the same size." Bead context-grabber-askv.

## Summary

A home-screen widget for the iPhone and iPad, *Larry*, in medium and large. It shows how many decisions are waiting
and the recent chats, laid out like the watch app, and every tap opens exactly what was tapped.

## Goals

- See at a glance whether Larry is waiting on a decision, and which chats have something new.
- One tap from the home screen to a decision, a chat, or a new chat.
- Several can sit on the home screen, beside the other Grabber widgets.

## Non-goals

- Lock-screen widgets, and answering a decision from the widget.
- Choosing what a widget shows. Every Larry widget shows the same thing; medium and large is the choice.
- Replacing *Today's hand* (cards and roles) or the usage tile.
- The widget asking the Cockpit itself. It shows what Grabber last read.

## What Igor sees

**Large.** Across the top, two buttons as on the watch: *New chat*, and *Decisions* with how many are waiting in
orange. Under them, the newest decision's title when one waits (the one changed most recently). Then the chats, up to
four: Larry's pinned chat first, then the newest, as in Chats, without finished ones. Each row has the title, who spoke
last, and how long ago (counting on by itself), with a blue dot when it has a reply Igor hasn't read. Along the bottom, how long ago it was read.

**Medium.** The same two buttons, the first two chats, and how long ago it was read.

**Taps.** Each opens its destination directly, with no screen between, from the home screen, with Chat already open, or
with Grabber closed:

- *New chat*: a new, empty chat with the keyboard up, as Chat's + does.
- *Decisions*: the Decisions screen.
- The decision's title: that decision's card.
- A chat: that chat.
- Anywhere else: the chat list, whatever chat was open.

This holds whatever Grabber screen was in front, a running Gym Timer included: Grabber's home never shows between. The
eulogy song's sheet, What's new and Settings close too; the song plays on in the mini player, as when Igor closes its
sheet himself. Other links leave those three up, as before. The one exception is Settings with its PaperKit trial board
open: the board saves nothing, so the tap never throws its ink away. Settings and the board stay up, with the tapped
destination behind them, in front once Igor puts them away (story 2060; the same rule as a chat link's, story 739).

The tap also lands when its destination was already open with something over it: Decisions with a chat opened from a
card, a card with its chat open, a chat with another chat over it. What covered it goes. A new chat already on screen
with nothing sent is kept, and a card open on another decision gives way to the one tapped, which opens with nothing
typed in it. Also kept is the chat list in front, its search and ticks included.

While a problem report is being written, a tap closes nothing over Chat, and opens what was tapped behind the report:
the report, its words, its focus and its keyboard stay as they were. With Chat open already (in front, under another
screen, or in its own window), what was tapped opens in Chat behind the report too; a chat it leaves keeps its unsent
words, as every chat does now, so they are there when Igor opens it again. On iPad, Chat's separate window comes
forward with the tapped destination once the report closes (bead context-grabber-lsu3, 2026-12-03, after
context-grabber-0gon).

**On iPad, a report in Chat's own window keeps the tap** (bead context-grabber-hr13, 2026-12-04). With Chat in its
own window and a report being written in that window, a widget tap is taken by that window: the report stays in
front, the tapped chat opens behind it in that window, and the home window does not come forward. Once the report
closes, the tapped chat is in that window. With no report up, links go to the home window as before. Open case (bead
context-grabber-vmyc): with the report in another screen's own window, such as Places, and Chat not in a window of
its own, the home window still comes forward over the report.

Tapping the chat already on screen leaves it as it is, unsent words included. Opening another chat leaves this one,
and its unsent words wait in it for its next visit. For links to a named chat, see the [native links spec](2026-10-06-native-links-design.md#the-links).

**How fresh it is.** Grabber writes what it reads, and the widget redraws when that changed: when Chat or Decisions is
read or changes, when Grabber comes to the front, and when a "New decision" alert arrives while Grabber is open. **While
Grabber isn't running the widget does not update by itself.** iOS may give Grabber a background read now and then, at
times iOS chooses, and that read updates the decisions and the chats (one extra small request each time); an alert that arrives while Grabber is closed does
not. So the widget always says how long ago it was read.

**While the phone is locked.** Where iOS shows the widget on a locked phone (Today View, if Igor allows it there), it shows
its decision and chat titles as it does unlocked (Igor, 2026-12-03, igor2-88g.2029).

**Never a made-up 0.** Before Grabber has read the decisions the count is a dash, and before it has read the chats the
list says "Open Grabber to load your chats". A read more than an hour old is marked in orange, and a count of 0 that old
becomes a dash, since a decision may have come since. In large, a count above 0 stays, with its age; in medium any
count that old becomes a dash, so an old medium widget is plain at a glance. Going offline or a failed
read keeps the last real reading and its age.

## Acceptance criteria

- The widget is listed as *Larry* in the gallery, which shows made-up chats and never Igor's, on iPhone and iPad, medium and large, and more than one can be added.
- With decisions open and chats in the Cockpit, a large widget shows the count, the newest decision's title and up to
  four chats; a medium one the count and two chats. Both read well in light and dark.
- Each tap lands as listed, and neither the chat list nor the home screen shows on the way.
- The same with Settings, What's new or the eulogy song's sheet up (the song plays on), and with the destination open
  under another Chat screen.
- With Settings' PaperKit trial board open, the board, its ink and Settings stay up after a tap, and the destination
  is in front once the board and Settings are closed.
- A tap while a report is being written opens the destination behind the report, which stays in front with its text,
  focus and keyboard. This also works with Chat already in front, covered by another screen or in its own window.
  Any screens covering Chat stay in place. Chat's separate iPad window comes forward only after the report closes.
  On iPad, with the report in Chat's own window, that window takes the tap and the home window does not come
  forward (hr13); with the report in another screen's own window, the home window still does (open, vmyc).
  Returning to the previous chat restores its unsent words.
- Before any read, and once a 0 is over an hour old, the count is a dash.
- No 0 is written by going offline or by a failed read.

## Stories

[1781–1787](../../stories/02-larry-widget.md#user-story-1781) and [2011–2014](../../stories/02-larry-widget.md#user-story-2011) in *Feeding Larry*.
