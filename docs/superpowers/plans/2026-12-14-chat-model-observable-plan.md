# Plan: ChatModel on `@Observable`

Bead: context-grabber-udo1 (review 2026-12-14, fix #6, approved by Igor 2026-12-14). No behaviour change, so no spec or
story change. It follows `2026-12-14-chat-model-rules-plan.md`, which took ChatModel's rules into ContextCore.

## Why

`ChatModel` was one `ObservableObject` with about 25 `@Published` properties. Any change, such as a thread's poll
landing new messages every four seconds, invalidated every view that observed it, the chat list included. With
`@Observable` a view redraws only for the properties its body read: a thread's poll redraws that thread's views, not
the list.

## What changes

- `ChatModel` is `@Observable`. Views hold it as a plain property (`@Bindable` where they bind one of its flags), not
  `@ObservedObject`.
- The screens, the read problems and the threads' links stay in their ContextCore value types (`ChatScreens`,
  `ChatReadProblems`, `ChatThreadLinks`) outside observation. Beside each the model keeps its `shown` projection,
  which is observed and is set only when it changes, so their bookkeeping (tap counters, the outage clock, a row's read
  time) never redraws a view, as before.
- Bookkeeping the views never read (screen owners, polls, caches, the app's closures) is `@ObservationIgnored`.
- The three Combine subscribers that read `chat.$threads` and `chat.$openThread` (the windows' names, the Larry
  widget's feed and the watch's unread count) read `threadsPublisher` and `openThreadPublisher` instead. Each is a
  `CurrentValueSubject` sent in the property's `willSet`, the same values at the same moment `@Published` sent them.
- A new list of site names (story 1135) bumps an observed revision that `messages` reads, so every bubble's chips
  redraw, as the old `objectWillChange.send()` did.

## Not split further

The review proposed separate list, thread and action stores. Per-property observation gives what that split was for,
a thread poll that doesn't redraw the list, without moving ChatModel's members between classes. A file split of
ChatModel by feature is left for a later bead.

## Verification

`just test`, `just native-build-mac`. The chat suite on the simulator is outstanding until Xcode's first launch is
done on the Mac (`sudo xcodebuild -runFirstLaunch`).
