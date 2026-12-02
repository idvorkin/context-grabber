# Grabber on the Apple Watch: chat with Larry and answer the Inbox from the wrist

Issue: [#1599](https://github.com/idvorkin/context-grabber/issues/1599). Igor, 2026-12-02: "Does Context Grabber have a
watch app? If not it should. I'm guessing it's mostly the chat interface." Then: "Yeah build it."

## Summary

A Grabber app on Igor's Apple Watch that does two things: carry on a chat with Larry, and answer the decisions Larry
puts in the Inbox. It comes with the iPhone app, so installing Grabber on the phone puts it on the watch too. It talks
to the Cockpit through the iPhone, so it needs no address, key or network setup of its own.

## Goals

- See the chat threads, pinned first and then newest, and open one to read its last few messages.
- Reply to a thread by speaking (the watch's own dictation) or with a quick reply.
- See the open Inbox asks and answer one with one tap on an option, the recommended one first.
- Arrive with every Grabber install, with the same build number as the phone app.

## Non-goals

- The whiteboard, ink, boards and the Pencil.
- Calls, the gym timer, breathing, health, places, roles, the journal and the widgets on the watch face.
- Starting a new thread from the watch (first version); archiving, moving or searching threads.
- Working with the iPhone out of reach (see *When the iPhone isn't reachable*).

## What Igor sees

**Chats (the first screen).** The threads, each with its title, who spoke last and how long ago. They're the same
threads, in the same order, as the iPhone's chat list: pinned first (Larry's above a skill's), then newest first. An unread
thread is marked. Pull down to refresh.

**A thread.** Its last messages (about ten), oldest at the top and newest at the bottom, scrolled to the newest. Each
says who wrote it. Long messages wrap; links show as text. Below them: *Reply*.

**Replying.** *Reply* opens the watch's own input: dictation first, then scribble and a few quick replies ("Yes",
"No", "Later", "Thanks"). When he's done, the reply appears in the thread at once, marked as sending, then as sent once
the Cockpit has it. When the iPhone has the reply but can't reach the Cockpit, the reply waits on the iPhone and goes
by itself when it can, as the iPhone's own messages do.

**Decisions.** A second screen lists the open asks by title, in the Cockpit's order, as on the iPhone. Opening one shows
its question and its context, shortened, and one button per option. The recommended option comes first, marked
"Recommended"; the others keep their order. If the ask's default is a different option, that one is marked "Default"
and stays in its place. One tap answers the ask with that option, and the ask then leaves the list.

An answer never waits and is never retried by itself, as on the iPhone:

- *It couldn't go, or was refused:* the watch says why, the ask stays, and Igor taps again.
- *Already answered or closed:* the watch says "Already answered elsewhere", and the ask leaves the list. This also
  shows when his own earlier tap got through but the watch never heard back.
- *Changed since it loaded:* the watch says "This decision changed since it loaded — look again" and shows the ask as
  it now is, for a fresh tap.

The watch can't copy text, so an error it shows can be copied from Grabber on the iPhone when the iPhone was reached.

**Notifications.** When the iPhone gets a "New decision" alert and Igor isn't using it, the watch shows the alert, as
iOS mirrors it. Tapping it opens that ask on the watch, directly, with no other screen first.
An ask that is no longer open says so, shows its recorded answer when the Cockpit has one, and offers *Decisions*. When
the ask can't be read (the iPhone or the Cockpit can't be reached), the watch says which and offers *Retry* for the same
ask.

## When the iPhone isn't reachable

The watch reaches the Cockpit through the iPhone, so it needs the iPhone nearby (Bluetooth, or the same Wi-Fi) with
Grabber installed. When it can't reach it, the screens keep the last list and messages they showed, with a line saying
"Can't reach your iPhone" and when they last updated. When the iPhone is back, the lists refresh.

A reply made then is marked "Couldn't send" in its thread, with *Retry*. It goes only when Igor taps *Retry*, and it
stays there as long as Grabber stays running on the watch. If the iPhone did get the reply but the watch never heard
back, *Retry* doesn't post it twice. An answer made then isn't kept: the watch says it couldn't send, and Igor taps the
option again.

## Rationale: through the iPhone, not straight to the Cockpit

The Cockpit is on Igor's tailnet, which the watch can't join on its own, and the iPhone already holds the address, the
outbox that retries, and the decision rules. Going through the iPhone keeps one copy of all of that and needs no
setup on the wrist. Only replies use the outbox; answers don't wait. The cost is the iPhone has to be near.
That's acceptable for chat from the wrist, which is used when the iPhone is in a pocket, not across the house.

## Acceptance criteria

- Installing Grabber on the iPhone from /builds puts Grabber on the paired watch, with the same build number.
- The watch's Chats list matches the iPhone's threads and order within a few seconds of opening.
- A thread shows its last messages with the newest at the bottom.
- A dictated reply appears in the thread on the iPhone and the Cockpit, from Igor, as if typed on the iPhone.
- An ask answered on the watch is answered on the iPhone and in the Cockpit, and leaves both lists.
- With the iPhone out of reach, the watch shows its last list and says it can't reach the iPhone. A
  reply made then shows "Couldn't send" with *Retry*, and an answer made then says it couldn't send.
- Retrying a reply that had already reached the iPhone posts it once.
- An answer that is refused, already given elsewhere, or for a changed ask says so; none is sent later by itself.
- Tapping a mirrored "New decision" notification opens that ask on the watch, with no other screen first.
- Tapping one for an ask no longer open shows its recorded answer and *Decisions*; one that can't be read offers *Retry*.

## Stories

[1717–1736](../../stories/02-larry.md#user-story-1717) in *Feeding Larry*.
