# Plan: Grabber watch app (#1599)

Spec: [2026-12-02-watch-app-design.md](../specs/2026-12-02-watch-app-design.md). Stories 1717–1736.

## Decision: WatchConnectivity relay through the phone

| | Watch → Cockpit directly | Watch → phone (WatchConnectivity) → Cockpit |
|---|---|---|
| Reaches the Cockpit | Only if the watch's traffic gets onto the tailnet. The Cockpit is a `*.ts.net` host with no auth header of its own; the watch has no Tailscale. Works at best when it proxies through a nearby iPhone, unverified. | Always, when the phone is reachable: the phone already reaches it. |
| Address, key, outbox, decision rules | Copied into the watch | The phone's own (`ChatCockpit`, the outbox for replies, `ChatDecisionsModel.run` for answers, which never queue) |
| Away from the phone (watch on its own Wi-Fi/LTE) | Would work only if the tailnet were reachable, which it isn't | Doesn't work; the watch says so and keeps its last view |
| Code | A second Cockpit client on watchOS | A small message protocol plus a bridge on the phone |

Chosen: the relay. It's the only one that reaches a tailnet-only Cockpit reliably, and it reuses the phone's client.
Exercise Analyzer's watch app uses the same pattern (`ExerciseAnalyzerWatch/PhoneLink.swift`).

## Shape

- **ChatWireKit** (`ContextCore` package, already platform-light): add `.watchOS(.v11)` to the package platforms, and
  `Chat/WatchRelay.swift`: `WatchRequest` / `WatchReply` Codable enums (threads, thread messages, reply, asks, answer),
  the trimmed `WatchThread` / `WatchMessage` / `WatchAsk` payloads built from `ChatSummary`/`ChatMessage`/`ChatAsk`,
  and their encode/decode to the `[String: Any]` dictionaries WatchConnectivity carries. Host-tested.
- **Phone**: `App/Watch/WatchBridge.swift`, a `WCSessionDelegate` that answers `WatchRequest`s from `ChatModel` and
  `ChatDecisionsModel` (`run(.answer(option), on:, from: "watch")`), activated at launch. Replies go through the same outbox. A reply carries
  a lowercase UUID the watch makes once and reuses on *Retry*; it becomes the `InboxItem` id, already the Cockpit's
  idempotency key. The bridge adds an id the store holds only once (`InboxStore.add` would overwrite it) and reports
  that item's delivery instead. An answer returns `run`'s outcome (`done`, `alreadyAnswered`, `changed`, `refused`) and
  is never queued; it carries the `updated_at` the watch showed, so a newer ask comes back as `changed`. A tapped alert's
  ask is read by ID, as the phone's ask screen does. Threads keep the order `ChatWire.summaries` gives and asks the
  Cockpit's. The relay puts `recommendationKey`'s option first and sends both marks, since `ChatAsk.marked` gives only one.
- **Watch**: a new `GrabberWatch` target (watchOS app, `com.idvorkin.grabbernative.watchkitapp`, WKCompanionAppBundleIdentifier
  `com.idvorkin.grabbernative`), embedded under `Watch/` in the iOS app, its sources under `native/Watch/`:
  `GrabberWatchApp`, `PhoneLink` (WCSession client with timeouts and a last-good cache; unsent replies live in memory only), `ThreadsView`, `ThreadView`,
  `AsksView`/`AskView`. Thin views, `#Preview`s on fixtures.
- **Build number**: the stamp-build-number phase covers the watch target, so its CFBundleVersion matches the phone's
  (an embedded watch app with a different CFBundleVersion fails to install).
- **OTA**: `just ota`'s archive carries the watch app; the keyed development export provisions its App ID. A Developer
  key that can't register it is reported, not worked around.

## Slices (one PR each)

1. The target builds, embeds and installs; Chats list over the relay (stories 1717, 1721, 1723, 1724, 1735).
2. A thread's last messages (1718).
3. Reply by dictation or quick reply, retry included (1719, 1725–1728).
4. Decisions with one-tap options, and a notification tap opening the ask (1720, 1722, 1729–1734, 1736).

## Verification

Host tests for `WatchRelay` (round trips, trimming, ordering, both marks, a repeated reply id). The watchOS simulator, paired with an iPhone simulator,
in a build lane: the list arrives from the fake Cockpit through the phone. On Igor's wrist after the OTA: everything that
needs a real pairing, dictation and a notification.
