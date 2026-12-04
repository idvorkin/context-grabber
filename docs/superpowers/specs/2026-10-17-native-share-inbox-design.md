# Share into Grabber Native, and Larry's inbox — Design Spec

Issue [#305](https://github.com/idvorkin/context-grabber/issues/305). Igor, 2026-10-13: *"enable us to be able to
share arbitrary content in … and we should be able to send it to Larry. We need to figure out how to give Larry an
inbox, because eventually we'll add chatting capability to this app."* He chose the phased plan, 2026-10-17. Part of
the [Swift-native app](2026-10-04-swift-native-app-design.md).

> **Since 2026-10-25 the Inbox is Chat** ([Chat with Larry in Grabber Native](2026-10-25-native-chat-design.md), #438): each share starts a thread or joins a recent one picked on its card (#587), sends go to the Cockpit's chat instead of Larry's inbox, and items sent before then sit under *Earlier shares*. Sharing, offline waiting and once-each sending below still hold. The card's *note* below is headed *Message* since #673, and the chat spec says what becomes of a shared link.

## Summary

Anything Igor can share on the phone — a link, some text, a photo, a screenshot — can be shared to Grabber Native.
It lands in an **Inbox** in the app at once, works with no network, and later goes on to Larry. The Inbox is the
first piece of a conversation with Larry inside the app.

## Goals

- One tap from any app's share sheet puts the thing in the Inbox, with an optional note.
- Nothing shared is lost: the Inbox keeps it on the phone until it has reached Larry.
- Phase 2: what is in the Inbox reaches Larry through the Cockpit, and the Inbox says which items have.

## Non-goals

- Chat with Larry (a later spec; the Inbox is shaped so a reply can sit beside what Igor sent).
- Sharing out of the app, or editing what was shared.
- Files other than text, links and images (PDFs, audio) in phase 1. Since #1605 the card takes one file of any type
  (below, *Sharing a file*).

## What Igor sees

**Sharing.** In any app's share sheet, *Grabber Native* is a target. Tapping it shows a small card: a preview of
what is being shared (the link's title and address, the first lines of the text, or the image), an optional note,
and *Add to Inbox*. *Add to Inbox* closes the card at once; *Cancel* closes it with nothing kept. Sharing works in
aeroplane mode and while Grabber Native is not running. Any text the sheet offers is taken, marked-up text (RTF,
HTML) kept as plain text, unless it is a file (below); a share the card cannot read says why, selectable and with *Copy*.

**Sharing a file** (#1605, stories 1745–1748). The card also takes one file of any type: a PDF, an audio note, a
zip, a spreadsheet, a video from Files or any app that shares a file. A link, an image or text the sheet offers still
wins, in that order; the file is taken only when none of them is there. A text file shared as a file (a CSV, a log,
JSON, RTF, HTML) is a file, not text: it keeps its name and is never read for a link. A picture file stays a picture,
shown on the card and made smaller if needed like any other. Closing the card, by *Start a chat* or *Cancel*, leaves
no copy behind but the Inbox's. The card shows the file's name and size with a
document icon, and *Start a chat* keeps it in the Inbox as it was, under its own name, without the card holding the
whole file in memory. A file over 100 MB (the Cockpit's cap) is refused on the card before it is kept, saying its size
and the cap; a file that cannot be read says why; both are selectable with *Copy*. The file goes to Larry under its
own name through the [chat attachment flow](2026-10-25-native-chat-design.md#what-igor-sees), which also describes
how the delivered file appears in the thread. A Cockpit that refuses the type answers *The Cockpit can't take …*,
and the file stays on the phone with *Send again*.

**The Inbox.** A launcher on the home screen, *Inbox*, with the number of items not yet sent to Larry on its tile. Its
picture is the felt raccoon of the other tiles sliding an envelope and a photo into a blue mailbox with its flag
up (Igor, 2026-10-18, #395: *"Inbox icon looks terrible. Should be racoon putting something into a mailbox"*).
It lists what was shared, newest first: what it is, the note, where it came from (a link's site; iOS does not tell
the app which app shared it), and when. A swipe deletes one. In
phase 1 every item reads *on the phone*; in phase 2, *sent to Larry* with the time, or **Not sent yet**.
While the phone has no network, one quiet line says “No network — these go to Larry when you're back online”.

**Phase 2: to Larry.** When the phone can reach the Cockpit, each item waiting goes to Larry's inbox there, oldest
first, once each. A failure leaves it waiting, never marked sent or removed, and is retried the next time the app
is opened, the network returns while the app is running, or, while the app stays open, on its own after a wait
(#565, see *When the Cockpit isn't answering* in the [chat spec](2026-10-25-native-chat-design.md)). Larry sees the item, the note and when it was shared.

How it goes (the Cockpit's side shipped 2026-10-18, cockpit#63):

- **Only over the tailnet**, to the same Cockpit the app's Cockpit screen opens; reaching it is the permission, so
  nothing secret is set up on the phone.
- **When**: each time the app opens or comes to the front, and once more when a send ends if something was shared
  while it was out. No send starts until network availability is known, and none starts while offline. When the
  network returns while the app is running, the offline line disappears and waiting items send automatically.
  After a failed send, a meaningful network change (including the VPN tunnel returning while Wi-Fi stays up,
  or a change in metered or constrained access) retries waiting items too, also when the change came while that
  send was still out. A burst of such changes settles for
  half a second before one retry. Identical network updates do not start extra sends; a return or retry during
  a send requests at most one more pass after that send ends. Sharing from another app never waits on the network.
- **Once each**: an item resent after a lost answer is recognised by the Cockpit as one it already has, and reads
  *sent to Larry* like any other.
- **A big file costs the phone almost no memory to send** (context-grabber-vdhu, story 1772). A shared or picked file
  goes from where the phone keeps it, a piece at a time, so sending a 100 MB video takes about the memory of a small
  one.
- **A waiting file whose contents are gone is refused** (*could not be read from this phone*): before its upload
  starts (story 492), or when they disappear during the upload, whatever the Cockpit then answers (story 1774). Its
  message never posts, and the items behind it still go. If I delete the Inbox item itself during an upload, its
  message never posts and the app records no send result for it.
- **An empty file says so** (story 2037). A waiting file that is still on the phone but has nothing in it is not
  sent: it reads *the file is empty, so there is nothing to send*, copyably, with no *Send again* (sending it again
  would find it empty again). The share card and the picker already refuse an empty file before it is kept, so this
  is only a file that became empty afterwards.
- **An upload is never sent on elsewhere** (story 1773). If the Cockpit's address answers an upload by pointing
  somewhere else, the app stops there. This covers Inbox files and pictures and a whiteboard picture handed to Larry.
  An Inbox item stays **Not sent yet**, and the log says the upload was pointed elsewhere.
- **A file or picture goes up once** (story 2034). If the answer to an upload is lost on the way back, the next try
  is recognised by the Cockpit as the same upload for a day: it keeps one copy, and the message carries that one.
  *Send again* after a refusal is a fresh upload, so the Cockpit looks at the file anew.
- **Still going up** (story 2035). If the Cockpit says an upload from an earlier try is still going in, the item
  stays **Not sent yet** and goes again after the usual wait; it never reads as refused, and the items behind it wait,
  as after *too many at once*. Any other conflict the Cockpit answers is a refusal with its reason.
- **HEIC photos go as JPEG**; PNG, JPEG, GIF and WebP go as they are. Any photo is made smaller (as a JPEG) if
  needed so each fits the Cockpit's 100 MB (10 MB until 2026-11-24, #1426).
- **Refused**: when the Cockpit says an item itself is wrong (too big, an unreadable image), it is not retried. It
  reads *Larry's inbox refused it* with the Cockpit's reason, which can be copied. A swipe deletes it as usual. A
  refused file or picture is never lost: it stays on the phone with *Send again* (story 2036), unless the phone itself
  can't read it.
- **Unreachable or failing** (no tailnet, the Cockpit down): it stays **Not sent yet**, and the log says why. So
  does an item the Cockpit gave up reading partway (it timed out waiting for the upload, as a 2.2 MB photo on a slow
  link did on 2026-11-25, #1452) or asked to wait (too many at once): those say nothing is wrong with the item, so it
  goes again on the next send, never reads as refused (#1452). After a timeout the items behind it still go, so a
  photo that keeps timing out never holds up the rest; after *too many at once* the rest waits, as when unreachable.
- **One state each** (#809): an item is waiting, sent or refused, never two at once; a file stored as both sent and
  refused by an older build reads as sent. How long a sent item stays on the phone, and what wins when its thread and
  its age disagree, is *What the phone keeps* in the [chat spec](2026-10-25-native-chat-design.md).

## Adding from inside the app

Issues [#405](https://github.com/idvorkin/context-grabber/issues/405), [#424](https://github.com/idvorkin/context-grabber/issues/424),
[#422](https://github.com/idvorkin/context-grabber/issues/422); replaced by Chat's **+** in
[#536](https://github.com/idvorkin/context-grabber/issues/536).

The Inbox became Chat (spec 2026-10-25-native-chat-design.md). Its one large, round **+**, fixed at the lower right
in a bar below the list (#424, #637), now opens a new chat thread with the ordinary thread bar — see *A new chat* in the
chat spec — not a sheet of its own. What the sheet promised still holds there: typing, pasting text and the
keyboard's dictation mic (and the chat mic, #448); **Paste image** when the clipboard holds one, with a preview that
can be removed before sending, the picture kept as copied, in its own format and the right way up; an image needs no
text, and text alongside it is its note; whitespace alone cannot be sent; one Send makes one message. Sending never
waits for the network: a failed save keeps the draft with a copyable error, and a message without a connection stays
*Not sent yet* until the next chance. *Add another* is gone: the thread stays open after its first Send, and its bar
takes the next message once the first has reached Larry.

Every Send produces a `ui` event with the kind and byte size, never the content.

Acceptance criteria:

- One round + stays fixed at the lower right in a bar below the list, with a generous tap target, in an empty and a
  populated list; there is no top-right +, and the last row can scroll fully clear of the bar.
- The + opens an empty new thread with the ordinary bar; typed or dictated text can be sent from it.
- Paste image previews the clipboard image and sends it with any accompanying text as its note; a portrait photo
  stays upright.
- Empty drafts cannot be sent; failed saves preserve the draft with a copyable explanation.
- Each Send is one waiting message kept on the phone, sent through the existing path.

## Explaining itself

- Each share is logged (`inbox`, action added, with the kind and size, never the content) when the app next opens
  and finds it, with the types the other app offered (#673).
- Each send in phase 2 is logged (`inbox`, action sent / refused / failed, with the item and the Cockpit's answer);
  a link's line says whether the link was in the message (#673).
- Skipping a send while offline and sending when the network returns are logged (`inbox`, action offline_skipped /
  network_back, with the waiting count, never the content).

## Acceptance criteria

- Sharing a Safari link, a Notes text and a Photos image each puts one item in the Inbox, with the note, within a
  second, in aeroplane mode too.
- The Inbox tile shows the raccoon posting a letter and counts the items not yet sent; deleting one updates it.
- Phase 2: with the Cockpit reachable, every waiting item reaches Larry once and then reads *sent to Larry*;
  with it unreachable or failing, items remain **Not sent yet** and stay counted on the tile.
- With no network, the Inbox shows the quiet offline line and attempts no send; a network that comes up on demand
  (an on-demand VPN) counts as available, so the send is tried and no offline line shows. On network return while the app
  is running, the line disappears and waiting items send without reopening the app; repeated available-network
  updates with identical network details do not cause extra sends, and a send already in progress is never overlapped.
- After a failed send, reconnecting the tailnet while Wi-Fi or cellular stays available retries waiting items,
  even when the tailnet returned before that send failed; meaningful network changes in a burst cause one retry after settling, and an empty Inbox never retries.
- Sharing a PDF, an audio file and a zip from Files each shows its name and size on the card and puts one file item
  in the Inbox under its own name; a link, image or text in the same share still wins. A file over 100 MB is refused
  on the card with its size and the cap, copyable, and nothing is kept.
- Sharing a CSV or another text file from Files puts a file item under its own name in the Inbox, whatever its
  encoding; text shared as text (Notes, a selection) still goes as text.
- A shared file reaches Larry under its original name, whatever its type; a type the Cockpit refuses stays on the
  phone with *Send again*.
- A vanished file is refused as unreadable even if the Cockpit answers its upload. A deleted Inbox item produces no
  message or send record when its upload finishes.
- A redirect for an Inbox file, Inbox picture or whiteboard handoff picture sends nothing to the destination and
  posts no message. The Inbox keeps its item **Not sent yet** and logs the redirect.
- Phase 2: an item the Cockpit refuses reads *Larry's inbox refused it* with the reason, copyable, and is not sent
  again; a HEIC photo arrives at Larry as a JPEG.
