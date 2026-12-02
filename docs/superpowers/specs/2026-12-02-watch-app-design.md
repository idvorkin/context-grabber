# Grabber on the Apple Watch: chat with Larry and answer the Inbox from the wrist

Issue: [#1599](https://github.com/idvorkin/context-grabber/issues/1599). Igor, 2026-12-02: "Does Context Grabber have a
watch app? If not it should. I'm guessing it's mostly the chat interface." Then: "Yeah build it."

## Summary

A Grabber app on Igor's Apple Watch that does two things: carry on a chat with Larry, and answer the decisions Larry
puts in the Inbox. It comes with the iPhone app, so installing Grabber on the phone puts it on the watch too. It talks
to the Cockpit through the iPhone, so it needs no address, key or network setup of its own.

## Goals

- See the chat threads, newest first, and open one to read its last few messages.
- Reply to a thread by speaking (the watch's own dictation) or with a quick reply.
- See the open Inbox asks and answer one with one tap on an option, the recommended one first.
- Arrive with every Grabber install, with the same build number as the phone app.

## Non-goals

- The whiteboard, ink, boards and the Pencil.
- Calls, the gym timer, breathing, health, places, roles, the journal and the widgets on the watch face.
- Starting a new thread from the watch (first version); archiving, moving or searching threads.
- Working with the iPhone out of reach (see *When the iPhone isn't reachable*).

## What Igor sees

**Chats (the first screen).** The threads, newest first, each with its title, who spoke last and how long ago. The
same threads, in the same order, as the iPhone's chat list. An unread thread is marked. Pull down to refresh.

**A thread.** Its last messages (about ten), oldest at the top and newest at the bottom, scrolled to the newest. Each
says who wrote it. Long messages wrap; links show as text. Below them: *Reply*.

**Replying.** *Reply* opens the watch's own input: dictation first, then scribble and a few quick replies ("Yes",
"No", "Later", "Thanks"). When he's done, the reply appears in the thread at once, marked as sending, then as sent once
the Cockpit has it. A reply that can't go yet keeps waiting on the iPhone and goes when it can, as the iPhone's own
messages do.

**Decisions.** A second screen lists the open asks, newest first, by title. Opening one shows its question and its
context, shortened, and one button per option, the recommended option first and marked. One tap answers it, as tapping
that option on the iPhone would. The ask then leaves the list. An answer that can't go yet waits on the iPhone like a
reply.

**Notifications.** When the iPhone gets a "New decision" alert and Igor isn't using it, the watch shows the alert, as
iOS mirrors it. Tapping it opens that ask on the watch, directly, with no other screen first.

## When the iPhone isn't reachable

The watch reaches the Cockpit through the iPhone, so it needs the iPhone nearby (Bluetooth, or the same Wi-Fi) with
Grabber installed. When it can't reach it, the screens keep the last list and messages they showed, with a line saying
"Can't reach your iPhone" and when they last updated. A reply or an answer made then isn't lost: the watch says it
couldn't send and keeps it to retry.

## Rationale: through the iPhone, not straight to the Cockpit

The Cockpit is on Igor's tailnet, which the watch can't join on its own, and the iPhone already holds the address, the
outbox that retries, and the decision rules. Going through the iPhone keeps one copy of all of that and needs no
setup on the wrist. The cost is the iPhone has to be near. That's acceptable for chat from the wrist, which is used
when the iPhone is in a pocket, not across the house.

## Acceptance criteria

- Installing Grabber on the iPhone from /builds puts Grabber on the paired watch, with the same build number.
- The watch's Chats list matches the iPhone's threads and order within a few seconds of opening.
- A thread shows its last messages with the newest at the bottom.
- A dictated reply appears in the thread on the iPhone and the Cockpit, from Igor, as if typed on the iPhone.
- An ask answered on the watch is answered on the iPhone and in the Cockpit, and leaves both lists.
- With the iPhone out of reach, the watch shows its last list and says it can't reach the iPhone; nothing is lost.
- Tapping a mirrored "New decision" notification opens that ask on the watch, with no other screen first.

## Stories

[1717–1722](../../stories/02-larry.md#user-story-1717) in *Feeding Larry*.
