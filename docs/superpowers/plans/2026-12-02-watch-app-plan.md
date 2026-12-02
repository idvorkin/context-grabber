# Plan: Grabber watch app (#1599)

Spec: [2026-12-02-watch-app-design.md](../specs/2026-12-02-watch-app-design.md). Stories 1717–1743.

## Decision: one transport, two ways — relay first, direct when it exists

Igor (2026-12-02, via Larry, igor2-88g.1988): "Can we design it so it either relays or goes direct? I think I'll end up
with an endpoint going direct soon."

| | Watch → Cockpit directly | Watch → phone (WatchConnectivity) → Cockpit |
|---|---|---|
| Reaches the Cockpit | Only from a public endpoint (not built yet): today's Cockpit is a tailnet-only `*.ts.net` host the watch can't join | When the watch can reach the phone and the phone can reach the Cockpit |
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
    isn't activated or the phone isn't reachable, `.unavailable(.noReply)` when a sent message times out after 12 seconds, and
  `.unavailable(.phoneOffCockpit)` when the phone answers a read but can't reach the Cockpit. Ships in slice 1.
- `DirectTransport` (watch target): HTTPS to the configured endpoint with the configured key, mapping the same
  `WatchRequest`/`WatchReply` onto it. Slice 1 ships a stub answering `.unavailable(.notSent)` ("not configured"); it's
  built when Igor's endpoint and its contract exist (stories 1737, 1739, 1740). The contract forwards the reply ID as
  the Cockpit's idempotency key, in the same scope as the phone's send. A duplicate reports the original acceptance as
  sent. The contract also carries an answer's `updated_at`.
  - no connection established, or a 401/403 rejecting the endpoint key: `.unavailable(.notSent)`;
  - a timeout or dropped connection after sending, a 502/503/504, or anything that isn't a valid Cockpit reply:
    `.unavailable(.noReply)`;
  - a valid Cockpit reply, refusals included: the application result.
- `WatchRoute` (WatchRelayKit, host-tested): the selection. In slice 5 the direct config is a URL and key synced by
  the phone in the WatchConnectivity application context. Slice 1 uses the relay alone in the app. An application result
  (`.failed`, or an answer's outcome such as `alreadyAnswered`) ends the attempt.
  - With both paths configured, reads and replies try direct first and fall back on any `.unavailable`. A reply keeps
    the same ID on both paths and on *Retry*.
  - With both paths configured, an answer starts on the path that served the last read (direct before the first
    successful read) and falls back only on `.notSent`.
  - On `.noReply` for an answer, `WatchRoute` returns `unconfirmed`, and the screen reads the ask by ID. If direct
    still returns a gateway error and the iPhone serves that read, Igor's next tap starts through the iPhone.
  - The router retains which path served the last read. When no path can serve a read, it maps the attempted paths
    and their reasons to a reachability state for the screen's "Can't reach…" line. The phone's reachability change
    triggers a refresh. Direct reads are tried at the next load or refresh.
- Every request logs `{path, kind, ok}` on the wrist, never content.

## Shape

- **WatchRelayKit** (a target of its own in the `ContextCore` package, on ChatWireKit; `.watchOS(.v11)` added to the
  package platforms): `WatchRelay.swift`, `WatchRoute.swift` and the watch's reply outbox. Not in ChatWireKit itself,
  which the wasm builds compile (Larry's VM), so the watch's code never changes them; it is Linux-portable, so its
  tests run on the Linux rung too. It holds `WatchRequest` / `WatchReply` Codable enums (threads, thread messages, reply, asks, one ask by ID, answer),
  the trimmed `WatchThread` / `WatchMessage` / `WatchAsk` payloads built from `ChatSummary`/`ChatMessage`/`ChatAsk`,
  and their encode/decode to the `[String: Any]` dictionaries WatchConnectivity carries. Both transports keep the
  thread order from `ChatWire.summaries` within live and Done rows and the Cockpit's order for asks. The Chats payload
  carries row metadata. The shared ask payload puts
  `recommendationKey`'s option first and carries both marks, since `ChatAsk.marked` gives only one. Host-tested.
- **Phone**: `App/Watch/WatchBridge.swift`, a `WCSessionDelegate` that answers `WatchRequest`s from `ChatModel` and
  `ChatDecisionsModel` (`run(.answer(option), on:, from: "watch")`), activated at launch. A Chats request uses the
  result of its own list read, independent of iPhone banner timing and Decisions. Replies go through the same outbox. A reply carries
  a lowercase UUID the watch makes once and reuses on *Retry*; it becomes the `InboxItem` id, already the Cockpit's
  idempotency key. The bridge adds an id the store holds only once (`InboxStore.add` would overwrite it) and reports
  that item's delivery instead. An answer returns `run`'s outcome (`done`, `alreadyAnswered`, `changed`, `refused`) and
  is never queued; it carries the `updated_at` the watch showed, so a newer ask comes back as `changed`. A tapped alert's
  ask is read by ID, as the phone's ask screen does.
- **Watch**: a new `GrabberWatch` target (watchOS app, `com.idvorkin.grabbernative.watchkitapp`, WKCompanionAppBundleIdentifier
  `com.idvorkin.grabbernative`), embedded under `Watch/` in the iOS app, its sources under `native/Watch/`:
  `GrabberWatchApp`, `PhoneLink` (WCSession client with timeouts), `ThreadsView`, `ThreadView`, `AsksView`/`AskView`.
  The watch keeps the last successful Chats rows and update time together in a device-local protected cache and holds
  unsent replies in memory only. Thin views,
  `#Preview`s on fixtures.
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
