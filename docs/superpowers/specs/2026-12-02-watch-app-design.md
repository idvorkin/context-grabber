# Grabber on the Apple Watch: chat with Larry and answer the Inbox from the wrist

Issue: [#1599](https://github.com/idvorkin/context-grabber/issues/1599). Igor, 2026-12-02: "Does Context Grabber have a
watch app? If not it should. I'm guessing it's mostly the chat interface." Then: "Yeah build it."

## Summary

A Grabber app on Igor's Apple Watch that opens on the Chats list and lets him carry on a chat with Larry and
answer the decisions Larry puts in the Inbox. It comes with the iPhone app, so installing Grabber on the phone puts it on the
watch too. It reaches the Cockpit one of two ways: through the nearby iPhone in the first release, or straight to the Cockpit
once Igor has an endpoint the watch can reach without the phone (Igor, 2026-12-02: "Can we design it so it either relays
or goes direct? I think I'll end up with an endpoint going direct soon."). Igor sets up nothing on the watch: the iPhone
hands it whatever it needs.

## Goals

- See the chat threads, pinned first and then newest, and open one to read its last few messages.
- Reply to a thread by speaking (the watch's own dictation) or with a quick reply.
- Start a new chat with Larry by speaking its first message (Igor, 2026-12-02, through Larry: "a New chat button").
- See the open Inbox asks and answer one with one tap on an option, the recommended one first, or snooze it.
- Watch-face complications (Igor, 2026-12-02: "All but (d)"): the decisions waiting, the unread chats, and *New chat*
  one tap away.
- Arrive with every Grabber install, with the same build number as the phone app.

## Non-goals

- The whiteboard, ink, boards and the Pencil.
- Calls, the gym timer, breathing, health, places, roles and the journal on the watch.
- A next-nudge or next-calendar complication (Igor, 2026-12-02: "All but (d)").
- Archiving, moving or searching threads.
- Working without the iPhone before a direct endpoint exists (see *How the watch reaches the Cockpit*).

## What Igor sees

**On the watch's home screen.** Grabber has the same icon as on the iPhone, on the app grid and in the app list.

**Chats (the first screen).** The watch shows all threads the Cockpit lists in the iPhone's *All* view. Live threads
are pinned first (Larry's above a skill's), then newest first. Finished and archived threads are in the iPhone's order
under *Done*, which starts collapsed and shows the number of rows. Each row shows its title and who spoke last, with
no time since (Igor, 2026-12-06, bead context-grabber-1c0o: *"drop time since updates"*). A thread with no messages
shows its title, and unread threads are marked. Pull down from the top of Chats
and release to refresh, even when the list is empty.

**Today's habits (the bottom of Chats)** (Igor via Larry, 2026-12-06, bead context-grabber-m6fn: *"record and
review daily habits fast, the same habits as the phone app, as a short line or a complication at the bottom of the
scroll"*). The last thing on Chats, under *Done*, is one short line: the phone's daily strip, the same five habits in
the same order and with the same drawings, Gym, Meditation, Journal, Balloons and Magic. Each reads as it does on
the phone: a check is green with ✓ once today counts, and grey with the days since its last day (*3d*, or *–* before
the first) until then; a counter shows today's number once it is above 0, and the days since its last day at 0.

- A tap on a check marks today done, and another tap takes it back, as on the phone. A check that the Gym Timer,
  breathing or Health supplied stays: a tap on it changes nothing and the wrist gets a light tap.
- A tap on a counter adds one. Taking one off stays on the phone (its week), as do earlier days.
- What a tap changes is the phone's strip: it shows on the phone at once, and on the iPad as the phone's strip
  already syncs. The line shows the phone's answer, so it never says done when the phone didn't record it.
- The line reads the phone's strip when Chats opens or refreshes, and after every tap. With the phone out of reach,
  it shows what it last read, greyed, with the line naming what it can't reach (as in *Neither way*), as soon as the
  phone goes out of reach, and a tap says it wasn't sent instead of changing anything. A tap that left but had no
  answer says *Not confirmed — check the phone*: it may have landed, so the line stays greyed and reads the phone
  again a moment later, or once it is back in reach. Nothing is sent later by itself.
- Before the phone's first answer, and with a kept read from an earlier day, each habit shows its drawing with *?*
  (VoiceOver: unknown), never a value the phone didn't give for today.
- A tap the phone couldn't save (or a strip it couldn't read) says why under the line, with no click.
- Every tap from the watch is in the phone's session log as the phone's own taps are, marked as coming from the
  watch.

**A thread.** Its last messages (about ten), oldest at the top and newest at the bottom, scrolled to the newest. Each
says who wrote it, with no time since (bead context-grabber-1c0o). Long messages wrap, and very long ones are cut short with "…" and end with "… more on phone". Links
show as text. The Cockpit's own lines, such as "moved" or a thread's opening line, are left out. Below them:
*Reply*, and *Refresh*, which reads the thread again. When a read fails, the line saying why (*Neither way* below) stays
in sight above them.

A reply counts as read once its end has been visible for 0.6 seconds while the thread is in front (Larry, 2026-12-03).
For a cut reply, its end is the "… more on phone" line. A reply with only an attachment stays unread on the watch.
Replies are marked read in order. An unread reply Igor skipped or that is too old for the list keeps itself and every
later reply unread. The watch can show the last copy at once, and can start marking after a fresh read tells it which
replies are unread. If a mark fails or the Cockpit finds another reply in the same second, the watch waits 5, 15, then
45 seconds while the thread is open, reading it again before each attempt and marking only through replies whose ends
Igor has seen. A reply that lands with exactly the time stamp of the last reply marked read counts as read, on the
watch as on the Cockpit, so watch and phone always agree (a race of under a second, Larry, 2026-12-03). A restart forgets marks that haven't reached the Cockpit. A mark that reaches it updates Chats and the
unread count on the watch face.

**Replying.** *Reply* opens the watch's own input: dictation first, then scribble and a few quick replies ("Yes",
"No", "Later", "Thanks"). When he's done, the reply appears in the thread at once, marked as sending, then as sent once
the Cockpit has it. When the reply went through the iPhone and it can't reach the Cockpit, the reply waits on the iPhone and goes
by itself when it can, as the iPhone's own messages do. If Igor deletes it on the iPhone first, it is never sent, and
the watch says "Not sent: Deleted on the iPhone" the next time the thread opens with the Cockpit in reach.

**A new chat.** At the top of Chats, beside *Decisions*, is *New chat*. It opens the same input as *Reply*:
dictation first, then scribble and the quick replies. When Igor is done, the message starts a new chat the way the
iPhone's *Start a chat* does: Larry gets it as the first message of a new thread, from Igor. The watch shows "Starting
a chat…" while it goes, and once the Cockpit has made the thread, that thread opens on the wrist with the message in
it; going back leads to Chats, which now lists it. A blank message starts nothing.

The thread opens by itself only while Igor is still on Chats. If he has opened another screen or is making another new
chat, nothing moves and the new thread is in Chats (Igor confirmed this, 2026-12-02). While a chat is starting, or couldn't send and has *Retry*, *New
chat* is off, so its message is never lost. Once the iPhone has the message, *New chat* is on again.

- *The iPhone has it but can't reach the Cockpit:* the watch says "Waiting on your iPhone"; the message goes by itself
  when the iPhone can, as its own messages do, and the new chat shows in Chats once it has. Every time Chats loads,
  whatever loaded it (a refresh, or reading a thread to its end), the watch asks the iPhone where that chat is.
- *It couldn't go:* the watch says why ("Can't reach your iPhone", or the Cockpit's reason) and offers *Retry*, which
  sends the same message again. However many times Igor retries, and whichever way it goes, at most one new chat is
  made.
- *Larry refused it:* the watch says "Not sent:" and the reason; a fresh *New chat* is a new message.
- *The iPhone no longer has it and can't say which thread it made* (sent while the watch wasn't asking, or deleted on
  the iPhone): the watch says "Look for it in Chats" and refreshes the list.

**Decisions.** A second screen lists the open asks by title, in the Cockpit's order, as on the iPhone. Opening one shows
its question and its context, shortened, and one button per option. The recommended option comes first, marked
"Recommended"; the others keep their order. If the ask's default is a different option, that one is marked "Default"
and stays in its place. One tap answers the ask with that option, and the ask then leaves the list.

An answer never waits to be sent later, as on the iPhone:

- *It couldn't go, or was refused:* the watch says why, the ask stays, and Igor taps again.
- *It may have got through:* when the watch sent the answer but heard nothing certain back, it says "Couldn't confirm
  your answer" and reads the ask again without resubmitting it: still open, it shows its options for a fresh tap; no longer
  open, it says so and shows its recorded answer when the Cockpit has one. If that read fails too, the ask stays, and Igor can tap again.
- *Already answered or closed:* the watch says "Already answered elsewhere", and the ask leaves the list. This also
  shows when Igor taps again and the unconfirmed tap had got through.
- *Changed since it loaded:* the watch says "This decision changed since it loaded — look again" and shows the ask as
  it now is, for a fresh tap.

Opening an ask reads it again and clears an earlier visit's lines. While it stays open, a tap's result stays until the
next tap. Any failed read offers *Retry*. An answer the iPhone can't send in the time the watch waits isn't sent.

**Snoozing a decision** (Igor, 2026-12-06: "yes on snooze"; bead context-grabber-utv3). Under an open ask's options is
*Snooze*. It opens the iPhone's own three snoozes, in its order and its words: *Later today*, *Tomorrow morning*,
*Next week*. One tap on one snoozes the ask, so it takes two taps in all. It is the same snooze the iPhone's Inbox
menu sends, through the iPhone, and nothing else is offered. While a snooze or an answer is on its way, neither can
be tapped again.

- *Taken:* the screen says when the ask wakes, as the iPhone does ("Snoozed until Mon 9:00 AM", or "Snoozed" when
  the Cockpit doesn't say), offers *Decisions*, and the ask leaves the list and the counts until it wakes.
- *It couldn't go:* with the iPhone out of reach, or the iPhone unable to reach the Cockpit, the watch says so with
  "— not sent" ("Can't reach your iPhone — not sent"). The ask stays with its options and *Snooze*, and nothing is
  sent later by itself: Igor snoozes again.
- *Refused, or already answered elsewhere:* said as for an answer; a refused ask stays, an answered one leaves.
- *It may have got through:* the watch says "Couldn't confirm your snooze" and reads the ask again without sending
  the snooze again. Still open, it shows its options; snoozed, it is no longer open.

The watch can't copy text, so an error it shows can be copied from Grabber on the iPhone when the iPhone was reached.

**Complications.** Igor can put four Grabber complications on a watch face, or find them in the Smart Stack:

- *Decisions* shows how many decisions are waiting: a number in the round and corner spots, "3 decisions" in a line
  of text, and in the wide spot the number with "decisions waiting" and how long ago it was counted. With none
  waiting it shows 0 (a check mark in the round spot). Before Grabber has ever counted, it shows a dash, never a
  made-up 0; while the iPhone is offline or has no Cockpit address, the last count stays. Tapping it opens
  *Decisions* on the watch, directly, closing any open input.
- *Unread* shows how many chats have a reply from Larry (or a skill) that Igor hasn't read: a number in the round
  and corner spots, "2 unread chats" in a line of text, and in the wide spot the number with "unread chats" and how
  long ago it was counted. With none it shows 0 (a check mark in the round spot), and a dash before Grabber has ever
  counted. A chat counts once however many replies wait in it, as the iPhone's badge counts it. Tapping it opens
  Chats on the watch, directly.
- *New chat* shows a compose mark (and "New chat" in a line of text). Tapping it opens the new-chat input directly,
  dictation first, with no screen between; what Igor says then starts a chat as *A new chat* above. While an earlier
  chat is starting or couldn't send, the tap opens Chats, which shows that chat and its *Retry*.
- *Top decision* is a wide card for the Smart Stack (or a face's wide spot). It shows the first decision in the
  *Decisions* list, shortened to fit, and Larry's recommended option when there is one. Above them, it says how many
  decisions wait and how long ago they were read. Tapping it opens that decision on the watch, directly. Answering from
  the card is not offered: the decision's own screen reads it again first.
  - A reading over an hour old says "As of" and its age, and leaves the recommended option out. The title stays, because
    a tap reads the decision again. An old empty reading says none were waiting as of then.
  - With none waiting it says "No decisions waiting". Before Grabber has ever counted it says to open Grabber, and opens *Decisions*.
    When only the number is known (an older iPhone Grabber), it shows the number and opens *Decisions*.
  - The title and option show on a lowered or locked watch too, as on the iPhone's locked widget, unless Igor turns on
    the watch's *Hide Sensitive Complications*: then they are hidden there and the rest of the card stays.
  - The card in the Smart Stack alone doesn't count as "on the face" to Apple, so a change may reach it only when the
    watch app next runs. With any Grabber complication on the face it arrives like the counts.
  - Where it sits in the Smart Stack is watchOS's choice, or Igor pins it; Grabber gives no hint, as Apple's hints are
    times, places and activities, and none of them says a decision is waiting.

The counts stay current without Igor opening anything: whenever the iPhone's Grabber learns the decisions or the unread
chats changed (an ask arrives or is answered, a reply arrives, a chat is read on the phone, the laptop or the watch),
it tells the watch, and the face updates within about a minute. The watch's own reads update them too: its
*Decisions* the decisions count, its Chats the unread count. Each count keeps its own time: a fresh unread count never
makes an old decisions count look new. Apple limits how often a face may change, so a count can
lag on a busy day; it never claims to be newer than it is, as the wide spot says when it was counted.

A slow read that began before a newer count never leaves the face wrong, and never stops the next current count from
reaching it. The iPhone tells the watch when the count changes, and when the watch app, a complication or the
connection to the watch becomes available. While it keeps reading the same decisions, it tells the watch again once
what it last sent is 45 minutes old, so an unchanged decision stays current on the *Top decision* card rather than
turning "As of" after an hour; that is at most one more message about every 45 minutes. With a Grabber complication on
the face, a resend wakes the face about every 45 minutes until 20 of the day's 50 complication updates remain (at most
30 a day, fewer when real changes use some), with about 32 resends in all; otherwise it goes as an ordinary message and refreshes the card when the watch app next runs. So
20 of the day's complication updates always stay for real changes. An older read never gives the watch its own count
([Chat](2026-10-25-native-chat-design.md), *How old a list is*). The unread chats follow the same rule, the
watch's own Chats read included. The time on the face is when that count was last read whole: answering a decision or
reading a chat changes the number, not that time.

**Notifications.** When the iPhone gets a "New decision" alert and Igor isn't using it, the watch shows the alert, as
iOS mirrors it. Tapping it opens that ask on the watch, directly, with no other screen first.
An ask that is no longer open says so, shows its recorded answer when the Cockpit has one, and offers *Decisions*. When
the ask can't be read either way, the watch shows the same "Can't reach…" line as *Neither way* below and offers *Retry*
for the same ask.

A tap can't answer a decision that has only just appeared under the finger. When a tapped alert puts a different
decision on the ask screen, its options ignore taps for the first 0.6 seconds, as on the iPhone
([Decision cards](2026-11-14-chat-decision-cards-design.md)): a tap aimed at the decision that was there answers
nothing. A tap ignored that way is never silent: the options dim briefly and the watch gives a light tap on the wrist,
so Igor knows to tap again, and the next tap after the moment answers. The same decision coming back to the screen
(opened again from *Decisions*, or the same alert tapped again) shows its options ready at once.

## How the watch reaches the Cockpit

**First release: through the iPhone.** The watch uses Grabber on the nearby iPhone (Bluetooth or the same Wi-Fi)
to reach the Cockpit.

**Once a direct endpoint exists: on its own too.** When Igor sets up a Cockpit endpoint the watch can reach over the
internet, the iPhone passes its address and key to the watch, and from then on the watch also works without the iPhone:
on its own Wi-Fi or cellular, with the iPhone at home. Nothing changes on screen: the same chats, messages, replies and
answers, whichever way they went.

**Falling back.** Igor never picks a way. A valid result from the Cockpit, including a refusal, ends the attempt.

- *Reading, replying and starting a chat* try the direct endpoint first when configured. If it can't connect, hears nothing back, gets
  a gateway error or a sign-in page, or has its key rejected, the watch tries the iPhone. A reply is posted once, even
  when the first way had already delivered it.
- *An answer or a snooze* starts on the way that last loaded anything. The watch tries the other way only if it clearly
  wasn't delivered. If it may have gone through, the watch checks the ask as described under *Decisions*.

**Neither way.** With no way to the Cockpit, the screens keep the last list and messages they showed, with one of these
lines, and no time since they last updated (bead context-grabber-1c0o). The watch keeps the last Chats list and each
opened thread's last messages on that watch alone, outside backups.

- "Can't reach your iPhone": there is no direct endpoint, and the iPhone is out of reach.
- "Can't reach the Cockpit or your iPhone": the endpoint failed, and the iPhone is out of reach.
- "Can't reach the Cockpit": the iPhone was reached, but it can't reach the Cockpit (and the endpoint, if any, failed).

When the iPhone comes back in reach, the lists and the thread on screen refresh by themselves. The endpoint is tried again when Igor opens the
app, opens a screen, pulls to refresh or taps *Refresh*; the watch doesn't keep checking in the background.

If neither way gives the watch a delivery result, the reply is marked "Couldn't send" in its thread, with *Retry*.
Only the iPhone holds a waiting reply. A "Couldn't send" reply goes again only when Igor taps *Retry*, and it stays
there as long as Grabber stays running on the watch. If either way had delivered the reply but the watch never heard
back, *Retry* doesn't post it twice. An answer that couldn't be delivered isn't kept: the watch says it couldn't send,
and Igor taps the option again.

## Rationale: the iPhone first, direct when it exists

The Cockpit is on Igor's tailnet today, which the watch can't join on its own, and the iPhone already holds the address,
the outbox that retries, and the decision rules. So the first version goes through the iPhone, which needs it nearby;
that suits chat from the wrist with the iPhone in a pocket. Only replies and new chats use the outbox; answers don't wait. Igor
expects a direct endpoint soon, so the watch is built to use it when it's there, which removes the need for the iPhone,
and to fall back to the iPhone when it isn't.

## Acceptance criteria

- Installing Grabber on the iPhone from /builds puts Grabber on the paired watch, with the same build number.
- Grabber on the watch shows the iPhone's Grabber icon, never a blank one.
- The watch's Chats list matches the iPhone's threads and order within a few seconds of opening.
- A thread shows its last messages with the newest at the bottom.
- A dictated reply appears in the thread on the iPhone and the Cockpit, from Igor, as if typed on the iPhone.
- *New chat* with a dictated message starts one new thread on the iPhone and in the Cockpit with that message from
  Igor, and opens it on the watch if he is still on Chats; *Retry* after a lost answer never makes a second thread.
- The *Decisions* complication shows the number of waiting decisions the iPhone last knew, within about a minute of
  it changing, and a dash before any count; tapping it opens *Decisions* with no screen between.
- The *Unread* complication shows how many chats have a reply Igor hasn't read, as the iPhone last knew, and opens
  Chats with no screen between.
- The *New chat* complication opens the new-chat input with no screen between.
- The *Top decision* card shows the first waiting decision and its recommended option, never shows an old reading as
  current, says calmly when none wait, and opens that decision with no screen between.
- The bottom of Chats shows the phone's five daily habits as the phone shows them; a tap there checks, unchecks or
  counts on the phone, and the phone and the iPad show it; a check from the timer, breathing or Health can't be
  unchecked from the wrist; with the phone out of reach a tap changes nothing and says so.
- An ask answered on the watch is answered on the iPhone and in the Cockpit, and leaves both lists.
- With neither way to the Cockpit, the watch shows its last list and the line naming what it can't reach. A reply made then shows "Couldn't send" with *Retry*, and an answer made then says it couldn't send.
- With a direct endpoint set up, the watch works with the iPhone out of reach, and looks the same as through the iPhone.
- When the direct endpoint can't load Chats, the watch loads the list through the iPhone if it can reach the Cockpit.
- A reply is posted once, even when it falls back or is retried after one way had already delivered it.
- An answer that may have got through never goes the other way by itself; the watch reads the ask again.
- An answer that is refused, already given elsewhere, or for a changed ask says so; none is sent later by itself.
- *Snooze* on an open ask offers the iPhone's three snoozes in its words; one tap snoozes it as the iPhone's Inbox does,
  the watch says until when, and the ask leaves the lists until it wakes.
- A snooze with no way to the Cockpit says "— not sent", keeps the ask, and is never sent later by itself; one that may
  have got through says "Couldn't confirm your snooze" and reads the ask again without resending.
- Tapping a mirrored "New decision" notification opens that ask on the watch, with no other screen first.
- A tap in the first 0.6 seconds after a different decision appears on the ask screen answers nothing; the options dim and the wrist gets a light tap; a tap after that answers. The same decision coming back is ready at once.
- Tapping one for an ask no longer open shows its recorded answer when the Cockpit has one, and *Decisions*; one that can't be read offers *Retry*.

## Stories

[1717–1744](../../stories/02-larry-watch.md#user-story-1717), [1749–1754](../../stories/02-larry-watch.md#user-story-1749), [1755–1761](../../stories/02-larry-watch.md#user-story-1755), [1775–1780](../../stories/02-larry-watch.md#user-story-1775), [1791–1793](../../stories/02-larry-watch.md#user-story-1791) and [2000–2002](../../stories/02-larry-watch.md#user-story-2000), [2027–2030](../../stories/02-larry-watch.md#user-story-2027), [2041–2043](../../stories/02-larry-watch.md#user-story-2041), [1799](../../stories/02-larry-watch.md#user-story-1799), [2039–2040](../../stories/02-larry-watch.md#user-story-2039) and [2044–2048](../../stories/02-larry-watch.md#user-story-2044) in *Feeding Larry*.
