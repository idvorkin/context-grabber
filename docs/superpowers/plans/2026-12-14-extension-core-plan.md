# Plan: ExtensionCore, what the widgets link instead of ContextCore

Bead: context-grabber-ohxd (Fable review 2026-12-14 #9; Igor approved option A, the widgets only, through the lead
on 2026-12-14). No behaviour change, so no spec change; story in *Building and testing*.

## Why

The widget extension links the whole `ContextCore` product, `BoardCore` included. Its Release executable is 13.4 MB
with about 21,700 BoardCore symbols in it: Swift's metadata keeps them alive, so dead-stripping doesn't remove them.
A widget has a small memory budget, and every device build links and signs ContextCore again for it. The widget uses a
handful of types: the links, the card deal, the Larry widget's snapshot, the Live Activity's kind and call, the usage
tile's numbers and the App Group.

## The rule: nothing moves (as in 2026-11-22-contextcore-targets-plan.md)

`ExtensionCore` is a SwiftPM target that points at existing files under `Sources/ContextCore` with `sources:`;
`ContextCore` `exclude:`s the same list (`extensionSources` in `Package.swift`, written once) and re-exports the module
(`@_exported import ExtensionCore`), so the app and every `import ContextCore` compile unchanged. ExtensionCore depends
on ChatWireKit only, never on BoardCore, and has the same concurrency warnings as ContextCore (story 1988).

## What it holds

The widget's own types and what they need, found by building the target alone: the links (`AppLink` and the timer,
breathing and call presets they carry), the card deal and the roles, the Larry widget's snapshot, the usage tile's
numbers (`TodayGlance`, `UsageSnapshot`, `CockpitUsage`, with the Mirror and daily-strip types they format), the
accessory log's day key, the Live Activity's kind and call, and the App Group id. The exact list is `extensionSources`.

Cycle breakers, the only source edits (moves, no behaviour change):

- `LiveActivityKind` and `LiveActivityAccent` leave `LiveActivityContent.swift` for `LiveActivityKind.swift`:
  `LiveActivityContent` builds the card from the timer and breathing engines and stays in ContextCore.
- `LiveActivityCallTracker` and `LiveActivityPlan` leave `LiveActivityCall.swift` for
  `LiveActivityCallTracker.swift` in ContextCore: they read the call session's snapshots and the timer's card.
- `DailyItem`, `MetricKey`, `CallBackend` and `TimeSpan` leave the files they shared (the daily strip, Weekly, the
  call protocol, Health) for their own files, which ExtensionCore takes without the rest.
- `TodayGlance`'s inits from the Mirror's cards and the strip's values move to `TodayGlance+Mirror.swift` in
  ContextCore.
- The App Group id moves to `AppGroup.id`; `InboxStore.appGroup` reads it, so its callers are unchanged. The local
  day key moves to `LocalDayKey.of`; `AccessoryLog.dateKey` returns it, same value.
- `LarryWidgetSnapshot` keeps the chats not Done itself, the same rule as `ChatListSelection.live`, which stays in
  ContextCore.
- Members the rest of ContextCore or its tests used across the new boundary become `public` (found by the compiler).

## The project

- `GrabberWidgets` depends on the `ExtensionCore` product, not `ContextCore`. Its files and `Shared/`'s
  `import ExtensionCore`; the app, which also compiles `Shared/`, gets the product too (as it has WatchRelayKit).
- The share extension is unchanged: `InboxItem` stores the board's picture and post timing, so leaving BoardCore means
  moving those types, which changes the Inbox's on-disk type and the wasm build (bead context-grabber-njom,
  needs Igor).

## Verify

- Host: `swift build` of every target, ContextCore's tests, lint.
- Mac build, then a Release iOS build: the widget's executable size before and after, in the PR.
- Simulator, widgets profile: the Live Activity and the home and lock widgets render.
