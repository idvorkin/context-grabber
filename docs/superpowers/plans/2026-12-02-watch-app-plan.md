# Plan: Grabber watch app (#1599)

Spec: [2026-12-02-watch-app-design.md](../specs/2026-12-02-watch-app-design.md). Stories 1717–1737.

## Decision: one transport, two ways — relay first, direct when it exists

Igor (2026-12-02, via Larry, igor2-88g.1988): "Can we design it so it either relays or goes direct? I think I'll end up
with an endpoint going direct soon."

| | Watch → Cockpit directly | Watch → phone (WatchConnectivity) → Cockpit |
|---|---|---|
| Reaches the Cockpit | Only from a public endpoint (not built yet): today's Cockpit is a tailnet-only `*.ts.net` host the watch can't join | Whenever the phone is reachable: the phone already reaches it |
| Address, key | The phone hands them over (application context), never typed on the wrist | The phone's own (`ChatCockpit`) |
| Outbox, decision rules | The endpoint's; the watch keeps its in-memory *Retry* | The phone's: the outbox for replies, `ChatDecisionsModel.run` for answers, which never queue |
| Phone away | Works | Doesn't; the watch says so |

Both sit behind one protocol, so the screens never know which one served a request:

```swift
protocol WatchTransport: Sendable {
  var path: WatchPath { get }   // .relay or .direct, for the log
  func send(_ request: WatchRequest) async -> WatchReply
}
```

- `RelayTransport` (watch target): WatchConnectivity `sendMessage` to the phone; `.unavailable` when the session isn't
  activated or the phone isn't reachable. Ships in slice 1.
- `DirectTransport` (watch target): HTTPS to the configured endpoint with the configured key, mapping the same
  `WatchRequest`/`WatchReply` onto it. Slice 1 ships a stub answering `.unavailable` ("not configured"); it's built when
  Igor's endpoint and its contract exist (story 1737).
- `WatchRoute` (WatchRelayKit, host-tested): the selection. With a direct config (URL + key, synced by the phone in the
  WatchConnectivity application context) it tries direct first and falls back to the relay on `.unavailable` (a
  transport failure), not on an application answer such as `.failed` ("ask already answered"); with the relay
  unavailable and direct configured, direct alone; with no config, the relay alone. It returns the reply plus the path
  that answered, or, when both were unavailable, the last path tried and its reason, which the screen shows.
- Every request logs `{path, kind, ok}` on the wrist, never content.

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

1. The target builds, embeds and installs; the transport protocol, the relay, the direct stub and the selection with its
   fallback (host-tested); the Chats list (stories 1717, 1721, 1723, 1724, 1735).
2. A thread's last messages (1718).
3. Reply by dictation or quick reply, retry included (1719, 1725–1728).
4. Decisions with one-tap options, and a notification tap opening the ask (1720, 1722, 1729–1734, 1736).
5. When Igor's direct endpoint exists: `DirectTransport` for real, and the phone syncing its address and key (1737).

## Verification

Host tests for `WatchRelay` (round trips, trimming, ordering, both marks, a repeated reply id). The watchOS simulator, paired with an iPhone simulator,
in a build lane: the list arrives from the fake Cockpit through the phone. On Igor's wrist after the OTA: everything that
needs a real pairing, dictation and a notification.
