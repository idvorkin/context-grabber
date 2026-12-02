# Plan: Grabber watch app (#1599)

Spec: [2026-12-02-watch-app-design.md](../specs/2026-12-02-watch-app-design.md). Stories 1717–1722.

## Decision: WatchConnectivity relay through the phone

| | Watch → Cockpit directly | Watch → phone (WatchConnectivity) → Cockpit |
|---|---|---|
| Reaches the Cockpit | Only if the watch's traffic gets onto the tailnet. The Cockpit is a `*.ts.net` host with no auth header of its own; the watch has no Tailscale. Works at best when it proxies through a nearby iPhone, unverified. | Always, when the phone is reachable: the phone already reaches it. |
| Address, key, outbox, decision rules | Copied into the watch | The phone's own (`ChatCockpit`, `ChatModel` outbox, `ChatDecisionsModel.run`) |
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
  `ChatDecisionsModel` (`run(.option(…), on:, from: "watch")`), activated at launch. Sends go through the same outbox.
- **Watch**: a new `GrabberWatch` target (watchOS app, `com.idvorkin.grabbernative.watchkitapp`, WKCompanionAppBundleIdentifier
  `com.idvorkin.grabbernative`), embedded under `Watch/` in the iOS app, its sources under `native/Watch/`:
  `GrabberWatchApp`, `PhoneLink` (WCSession client with timeouts and a last-good cache), `ThreadsView`, `ThreadView`,
  `AsksView`/`AskView`. Thin views, `#Preview`s on fixtures.
- **Build number**: the stamp-build-number phase covers the watch target, so its CFBundleVersion matches the phone's
  (an embedded watch app with a different CFBundleVersion fails to install).
- **OTA**: `just ota`'s archive carries the watch app; the keyed development export provisions its App ID. A Developer
  key that can't register it is reported, not worked around.

## Slices (one PR each)

1. The target builds, embeds and installs; Chats list over the relay (stories 1717, 1721).
2. A thread's last messages (1718).
3. Reply by dictation or quick reply (1719).
4. Decisions with one-tap options, and a notification tap opening the ask (1720, 1722).

## Verification

Host tests for `WatchRelay` (round trips, trimming, ordering). The watchOS simulator, paired with an iPhone simulator,
in a build lane: the list arrives from the fake Cockpit through the phone. On Igor's wrist after the OTA: everything that
needs a real pairing, dictation and a notification.
