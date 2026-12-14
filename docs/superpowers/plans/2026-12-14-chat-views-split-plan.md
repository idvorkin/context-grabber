# Plan: split ChatViews.swift by feature (move only)

Bead: context-grabber-kyn4 (review 2026-12-14, fix #3, approved by Igor 2026-12-14). No behaviour change, so no spec
or story change, as with the whiteboard's split (`2026-11-21-whiteboard-model-split-plan.md`).

## Why

`native/App/Chat/ChatViews.swift` was 2,569 lines and 34 types: the list, a thread, the bubbles, the bar, the mic and
the links. It took 34 commits in 14 days, and AGENTS.md has two PRs that edit one file land one after the other, so
nearly every chat PR waited on the one before it.

## What moves where

| File | What it holds |
|---|---|
| `ChatViews.swift` | the chat list screen (`ChatListView`), its row press style and the two new-chat buttons |
| `ChatThreadRow.swift` | a thread's row: its chips, the link and action hold menus, the iPhone's margins, and a row still in the outbox (with *Send again*); the thread rows' preview |
| `ChatLinks.swift` | links in a thread (#736): the chip, the chips line, the strip, *All links*, a row's newest links |
| `ChatThreadView.swift` | one thread (`ChatThreadView`) |
| `ChatMessageBubble.swift` | a message's bubble and a waiting one's; the bubbles' preview |
| `ChatDocument.swift` | a document or download in Quick Look |
| `ChatImage.swift` | a picture, and the jump to its board (`BoardJump`) |
| `ChatBubbleText.swift` | a message's words: `ChatText`, `BubbleText`, the review batch, tables, the word flow |
| `ChatComposeBar.swift` | the bar under a thread |
| `ChatMicButton.swift` | the bar's mic and its picker |
| `ChatEarlierShares.swift` | *Earlier shares*, the inbox from before chat |

A second commit adds a `Chat<Piece>+Preview.swift` beside each split view that had no preview (Debug only, on
`PreviewFixtures`' offline data); the thread rows' and bubbles' previews stay at the end of their own files.

## Rules of the move

- Every line is moved, not rewritten: a check compared the old file's non-blank lines with the new files' and found
  only the added file comments and imports, the `#if DEBUG` around each moved preview, and four `// MARK:` lines
  dropped (each now heads its own file).
- `private` and `fileprivate` were dropped only on a type or member another of the new files uses. No other access
  changed. None of the newly internal names was already declared elsewhere in the app, the shared code, the
  extensions or ContextCore, so no overload or lookup can change.
- Each file imports only what it uses.

## Verification

`just native-test`, `just native-build-mac`, the changed previews rendered (rung 1.7), and the chat suite's UI tests
on the simulator, unchanged, in a build lane.
