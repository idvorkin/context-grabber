# Plan: split ChatModel.swift by feature (move only)

Bead: context-grabber-g49o, the follow-up of context-grabber-udo1 (review 2026-12-14, fix #6). No behaviour change, so
no spec or story change, as with the whiteboard's split (`2026-11-21-whiteboard-model-split-plan.md`) and the chat
views' (`2026-12-14-chat-views-split-plan.md`).

## Why

`ChatModel.swift` was about 1,300 lines, edited by most chat PRs. Two PRs that edit one file go one after the other
(AGENTS.md), so it serialised them as `ChatViews.swift` did.

## What moves where

| File | What it holds |
|---|---|
| `ChatModel.swift` | the class: its stored and observed properties, the forwarders to its ContextCore values, `init` and the change helpers; the archive's conformance |
| `ChatModel+LooksDone.swift` | turning down Larry's *Looks done* proposals |
| `ChatModel+Links.swift` | the link folds and each row's links |
| `ChatModel+PRStates.swift` | a pull request's state on its chip |
| `ChatModel+SiteNames.swift` | the Cockpit's site names, titles and the badge count |
| `ChatModel+List.swift` | the list's reads, their problems, the outage and the retry, the watch's read |
| `ChatModel+Actions.swift` | archiving and the actions the Cockpit describes, and the logs they share |
| `ChatModel+Thread.swift` | opening and closing a thread, its polls, the device's copy, its problems, marking it seen, the outbox |
| `ChatModel+Move.swift` | *Send to new chat* |
| `ChatModel+Screens.swift` | an ask, Decisions, the list, the + and sending |
| `ChatModel+Notifications.swift` | the background check and Larry's replies as notifications |
| `ChatNotificationDelegate.swift` | the notification delegate, a class of its own |

## Rules of the move

- Every line is moved, not rewritten: a check compared the old file's non-blank lines (with `private ` set aside)
  with the new files' and found only the added file comments, imports and `extension ChatModel {` braces.
- An extension can't hold a stored property, so the five that sat in a section (the PR states and their watch, the
  watch read's failing flag, the moved chats' titles and the moves under way) stay in the class with their comments.
- `private` was dropped only on a member another of the new files uses, and `private(set)` only where another file
  sets it (`openThread`, `waitingActions`, `actionNotes`, `prStates`, `newChatOnScreen`). Every member is still
  ChatModel's, so no lookup or overload can change.

## Verification

`just test`, `just native-build-mac`. The chat suite on the simulator waits, with the other chat steps', for Xcode's
first launch on the Mac.
