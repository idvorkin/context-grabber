# Larry today: the day's plan on the home screen

Igor, 2026-12-16, through Larry on the Cockpit thread igor2-88g.2257: "you need to build it into Larry". Larry had
built a "Larry today" widget in the Claude app. This puts the same widget into Grabber, natively, in every size and on
the Lock Screen. Bead context-grabber-lnky.

## Summary

*Larry today* is a second Larry widget, beside the [Larry widget](2026-12-03-larry-widget-design.md) (decisions and
chats). It shows today's top three priorities, the decisions waiting in the Inbox, Igor's weight against his goal and
the days since his last workout. The widget asks the Cockpit for them itself about every half hour, so it stays fresh
while Grabber is closed. A refresh button asks again on the spot.

## Goals

- See the day's plan and what waits on Igor at a glance, on the home screen and the Lock Screen.
- One tap from a decision to its card, and from a priority to the priorities page.
- It stays current without Grabber being opened.

## Non-goals

- Changing the Larry widget (decisions and chats). It stays as it is, in medium and large.
- Answering a decision or ticking off a priority from the widget.
- Choosing what a widget shows. Every Larry today widget shows the same thing; only its size changes.
- Showing a simulator Igor's real plan, weight or decisions when no Cockpit address was given to it.

## What Igor sees

The widget has a pink ground with plum ink and a plum accent (dark: a deep plum ground with pale pink ink), in every
size. The light palette is ground #FFBFDC, well #FFA3CF, ink #331123 and accent #800953; the dark one is ground
#3E162B, well #53223B, ink #FFECF4 and accent #FFA9D2.

**Small.** "Decisions waiting" above the count, drawn big. Under it, the #1 priority, as "1. …".

**Medium.** The heading "Today, N decisions", then the list: the top three priorities, numbered in the accent colour,
then the decisions, each with a question mark. Only what fits is shown (in medium, four rows). A refresh button sits at the top right.

**Large.** A header with two figures: the weight (*Weight, goal 180*: "185 lb") and the days since the last workout
(*Since workout*: "3 days"). Then the heading "Today and decisions" and the same list as medium, with more rows.

**Extra large (iPad).** As large, with an Inbox box beside the two figures: "N decisions waiting".

**Full screen (iPhone).** The tall, portrait extra large size iOS 27 brings to the iPhone's home screen (Igor,
2026-12-16, igor2-88g.2261: he wants the full-screen widget on iPhone). As large, with the Inbox box under the two
figures ("N decisions waiting"), then the same list with room for more rows, each on up to two lines: the top three and
the decisions under them, as many as fit the height. Its taps are large's, and the Inbox box opens Decisions. The
iPad's wide extra large is unchanged; iOS also offers the tall size in the iPad's Today View, where it looks the same.

**Lock Screen.**
- *Rectangular*: "Larry", then the #1 priority on up to two lines.
- *Circular*: a question mark over the decisions count.
- *Inline*: "N decisions waiting".

**Taps.** Each lands directly on what was tapped, with no screen in between:
- A decision opens its card in Grabber, as the Larry widget's newest decision does; its chat is a tap away there.
- A priority opens the priorities page, the Cockpit page the morning priorities build wrote, in Safari.
- The Inbox box, the count and anywhere else open Decisions in Grabber.
- The refresh button asks the Cockpit again without opening Grabber.
- On the Lock Screen, any tap opens Decisions.

A link is followed only when it points at Igor's Cockpit (or at the Cockpit a simulator was given). Any other link is
dropped, and its row shows but opens nothing of its own.

**How fresh it is.** The widget asks the Cockpit about every 30 minutes. iOS decides the exact moments, and may wait
longer when the phone is low on battery. The refresh button asks at once. Each read is kept, and a failed one (offline,
the Cockpit down, a reply in another shape) leaves the last good reading on screen. The days since the last workout
count on from the workout's date, so an old reading never shows yesterday's number. The large and extra large sizes
say how long ago the reading was taken, in orange once it is over two hours old.

**Never a made-up number.** Before the first good read, the widget says "Today's plan, one moment" and the counts
are a dash, never 0. A weight or a workout the Cockpit didn't give is a dash. A day with no priorities and no
decisions says "Nothing waiting".

**Private text.** When iOS hides a widget's private content, as on a locked phone set to hide widget details, the
priorities, the decision titles, the weight and the days since the last workout are hidden. The counts and headings
stay.

**On a simulator.** A simulator asks only a Cockpit it was pointed at, such as the test stand-in. Given none, the widget
asks nothing and shows "Today's plan, one moment".

## Acceptance criteria

- The gallery lists *Larry today* beside the Larry widget, in small, medium, large and full screen on iPhone, and extra large
  too on iPad. Its Lock Screen widgets are listed in rectangular, circular and inline. The gallery shows a made-up plan,
  never Igor's.
- With a reading of three priorities, two decisions, 185 lb against a goal of 180 and a workout three days ago, the
  large widget shows 185 lb, "Weight, goal 180", 3 days, the three priorities numbered 1 to 3 and the two decision
  titles.
- Each size shows what its section above says. Each reads well in light and dark.
- A decision's tap opens its card, and a priority's tap opens the priorities page. Neither shows Grabber's home on
  the way.
- A failed read keeps the previous reading and its age. Before any read the counts are dashes.
- A reading taken yesterday says one more day since the workout today.
- With private content hidden, no priority, decision title or body figure is readable.
- A link to a host other than the Cockpit's is never followed.

## Stories

[2061–2070](../../stories/02-larry-widget.md#user-story-2061) in *Feeding Larry*.
