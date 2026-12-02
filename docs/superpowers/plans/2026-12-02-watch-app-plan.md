# Plan: Grabber watch app (#1599)

Spec: [2026-12-02-watch-app-design.md](../specs/2026-12-02-watch-app-design.md). Stories 1717–1743.

## Decision: one transport, two ways — relay first, direct when it exists

Igor (2026-12-02, via Larry, igor2-88g.1988): "Can we design it so it either relays or goes direct? I think I'll end up
with an endpoint going direct soon."

| | Watch → Cockpit directly | Watch → phone (WatchConnectivity) → Cockpit |
|---|---|---|
| Reaches the Cockpit | Only from a public endpoint (not built yet): today's Cockpit is a tailnet-only `*.ts.net` host the watch can't join | Whenever the phone is reachable: the phone already reaches it |
| Address, key | The phone hands them over (application context), never typed on the wrist | The phone's own (`ChatCockpit`) |
| Outbox, decision rules | Decision rules are the Cockpit's; no outbox, so the watch keeps its in-memory *Retry* | The phone's: the outbox for replies, `ChatDecisionsModel.run` for answers, which never queue |
| Phone away | Works | Doesn't; the watch says so |

Both sit behind one protocol, so the screens never know which one served a request:

```swift
protocol WatchTransport: Sendable {
  var path: WatchPath { get }   // .relay or .direct, for the log
  func send(_ request: WatchRequest) async -> WatchReply
}
```

- `RelayTransport` (watch target): WatchConnectivity `sendMessage` to the phone; `.unavailable(.notSent)` when the session
  isn't activated or the phone isn't reachable, `.unavailable(.noReply)` when a sent message times out, and
  `.unavailable(.phoneOffCockpit)` when the phone answers a read but can't reach the Cockpit. Ships in slice 1.
- `DirectTransport` (watch target): HTTPS to the configured endpoint with the configured key, mapping the same
  `WatchRequest`/`WatchReply` onto it. Slice 1 ships a stub answering `.unavailable(.notSent)` ("not configured"); it's
  built when Igor's endpoint and its contract exist (stories 1737, 1739, 1740). The contract must take a reply's id as the
  Cockpit's idempotency key, as the phone's send does, and an answer's `updated_at`. What it returns:
  - no connection, or a 401/403 (the key): `.unavailable(.notSent)`;
  - a timeout or dropped connection after sending, a 502/503/504, or anything that isn't a valid Cockpit reply:
    `.unavailable(.noReply)`;
  - a valid Cockpit reply, refusals included: the application result.
- `WatchRoute` (ChatWireKit, host-tested): the selection. With a direct config (URL + key, synced by the phone in the
  WatchConnectivity application context) it tries direct first, then the relay; with no config, the relay alone. Only
  `.unavailable` falls back, never an application result (`.failed`, or an answer's outcome such as `alreadyAnswered`).
  - Reads and replies fall back on any `.unavailable`; a reply keeps the same id on both ways and on *Retry*.
  - An answer starts on the path that served the last read (direct when none has) and falls back only on `.notSent`.
    On `.noReply` it returns `unconfirmed`, and the screen reads the ask by ID. A 502 on direct makes that read fall back
    to the relay, so Igor's fresh tap starts there.
  - It returns the reply plus the path that answered; when none did, each path tried and its reason, from which the
    screen picks its "Can't reach…" line. No polling: direct is tried on each request, and the phone's reachability
    change triggers a refresh.
- Every request logs `{path, kind, ok}` on the wrist, never content.

## Shape

- **ChatWireKit** (`ContextCore` package, already platform-light): add `.watchOS(.v11)` to the package platforms, and
  `Chat/WatchRelay.swift` and `Chat/WatchRoute.swift`, both listed in `Package.swift`'s `chatWireSources`: `WatchRequest` / `WatchReply` Codable enums (threads, thread messages, reply, asks, one ask by ID, answer),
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
   fallback (host-tested); the Chats list (stories 1717, 1723, 1724, 1735, 1738).
2. A thread's last messages (1718).
3. Reply by dictation or quick reply, retry included (1719, 1725–1728).
4. Decisions with one-tap options, and a notification tap opening the ask (1720, 1722, 1729–1734, 1736, 1741).
5. When Igor's direct endpoint exists: `DirectTransport` for real, and the phone syncing its address and key (1721, 1737,
   1739, 1740, 1742, 1743).

## Verification

Host tests for `WatchRelay` (round trips, trimming, ordering, both marks, a repeated reply id) and for `WatchRoute` against scripted transports
(which results fall back for a read, a reply and an answer; the answer's first path; the line when neither works). The watchOS simulator, paired with an iPhone simulator,
in a build lane: the list arrives from the fake Cockpit through the phone. On Igor's wrist after the OTA: everything that
needs a real pairing, dictation and a notification.
