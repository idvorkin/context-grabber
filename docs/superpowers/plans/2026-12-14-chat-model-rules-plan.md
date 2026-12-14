# Plan: ChatModel's rules into ContextCore (move only)

Bead: context-grabber-6fye (review 2026-12-14, fix #1, approved by Igor 2026-12-14). No behaviour change, so no spec or story change.
Follows `PlacesScreen` and `HomeStack`: ContextCore decides, the app's model reads, writes, logs and publishes.

## Why

`ChatModel` (1,307 lines) held the chat's own rules as private state and branches: which screen Chat pushes and how
a + opens a new chat, when the *Cockpit not answering* banner shows, when the list retries, when an outage files its
report, what a landed thread read marks seen and takes out of the outbox. None of it ran on the host: only the chat UI
tests reached it (a median 897 s a class on the simulator, review 2026-12-14, A1).

## What moves where

| ContextCore type | What it decides | Was in `ChatModel` |
|---|---|---|
| `ChatScreens` | the screens Chat pushes (`linkThread`, `linkAsk`, Decisions, Earlier shares, a decision's chat), the + (pushed, direct, Chat's first screen; kept, replaced in place, or taken down and put back), which thread is open on which screen, the + that never showed | the published navigation flags, three `ScreenOwner`s, the new chat's counters, `openNewChat`'s branches, `showList`, `openAsk`, `openDecisions`, `open`/`close`'s screen bookkeeping |
| `ChatOpened` | a chat a screen opened, with its title | moved as is |
| `ChatReadProblems` | the list's and each thread's problem, quiet or not, the down banner's first and second failure, the list's retry, the outage's one report and its words | `listFailed`, `listDownFailed`, `threadFailed`, `threadDownFailed`, `readFailed`, `readGotThrough` |
| `ChatThreadLanding` | a landed read's delivered outbox items, a new failed reply, whether it marks the thread seen | the middle of `load` |
| `ChatPollTally` | unchanged polls and bytes per open thread, logged at close | `quietPolls` |
| `ChatPRWatch` | a PR chip's states and the once-per-spell failure log | `readPRStates`' merge and `prStatesFailing` |
| `ChatThreadLinks` | the folded strips (and their saved setting), each thread's links, a row's read once per activity, relabelling | `foldedLinks`, `rowLinks`, `rowLinksAt` |

The model keeps the I/O (the reads, the database, the files, notifications, the background task), the log lines and
`BugProblem` filing, the no-animation transactions and the timers. Its accessors keep their names, so no view changes.

## Rules of the move

- Each branch is moved, not rewritten; the log events, their fields and their order are unchanged.
- `openThread` stays a published property of its own, mirrored from `ChatScreens` on open and close, because the
  app's window names subscribe to it.
- The model tells its views of a change only when what they read changed (each type's `shown`), where it used to
  publish each flag separately on every set; bookkeeping (tap counters, a row's read time, the outage clock) never
  redraws, as before, when it lived in plain private vars.

## Verification

Host: `ChatScreensTests`, `ChatReadProblemsTests`, `ChatThreadReadsTests`. `just native-test`, the Mac build and the
chat suite on the simulator, unchanged.
