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
sheet himself. Other links leave those three up, as before.

The tap also lands when its destination was already open with something over it: Decisions with a chat opened from a
card, a card with its chat open, a chat with another chat over it. What covered it goes. A new chat already on screen
with nothing sent is kept, and a card open on another decision gives way to the one tapped, which opens with nothing
typed in it. Also kept is the chat list in front, its search and ticks included.

While a problem report is being written, a tap closes nothing, so typed words are never lost. With Chat not open, it
opens behind on what was tapped, and the report and the screen under it stay. The exception: with Chat open already (in
front, under another screen, or in its own window) the tap changes nothing in Chat either, since a chat there may hold
half-written words. A brief hint says "Finish the report first", over the report, without touching its words, focus or
keyboard. Bead context-grabber-lsu3 opens the tap behind there too, once context-grabber-0gon merges.

Only the widget's own chat rows open this way; a chat link from anywhere else, a notification included, opens as before.
Tapping the chat already on screen leaves it as it is, unsent words included. Opening another chat leaves this one, and
leaving a chat loses its unsent words today, with Back too; the widget doesn't change that.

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
- A tap while a report is being written leaves the report, its words and the screen under it as they are. With Chat
  open, the hint shows and Chat's own half-written words stay too.
- Before any read, and once a 0 is over an hour old, the count is a dash.
- No 0 is written by going offline or by a failed read.

## Stories

[1781–1787](../../stories/02-larry.md#user-story-1781) and [2011–2014](../../stories/02-larry.md#user-story-2011) in *Feeding Larry*.
