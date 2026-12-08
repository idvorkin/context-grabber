# Plan: Grabber watch app (#1599)

Spec: [2026-12-02-watch-app-design.md](../specs/2026-12-02-watch-app-design.md). Stories 1717–1744 and 1749–1754.

## Decision: one transport, two ways — relay first, direct when it exists

Igor (2026-12-02, via Larry, igor2-88g.1988): "Can we design it so it either relays or goes direct? I think I'll end up
with an endpoint going direct soon."

| | Watch → Cockpit directly | Watch → phone (WatchConnectivity) → Cockpit |
|---|---|---|
| Reaches the Cockpit | Only from a public endpoint (not built yet): today's Cockpit is a tailnet-only `*.ts.net` host the watch can't join | When the watch can reach the phone and the phone can reach the Cockpit |
| Address, key | The phone hands them over (application context), never typed on the wrist | The phone's own (`ChatCockpit`) |
| Outbox, decision rules | Decision rules are the Cockpit's; no outbox, so the watch keeps its in-memory *Retry* | The phone's: the outbox for replies and new chats, `ChatDecisionsModel.run` for answers, which never queue |
| Phone away | Works | Doesn't; the watch says so |

Both sit behind one protocol, so the screens never know which one served a request:

```swift
protocol WatchTransport: Sendable {
  var path: WatchPath { get }   // .relay or .direct, for the log
  func send(_ request: WatchRequest) async -> WatchReply
}
```

- `RelayTransport` (watch target): WatchConnectivity `sendMessage` to the phone; `.unavailable(.notSent)` when the session
  isn't activated or the phone isn't reachable, `.unavailable(.noReply)` when a sent message times out after 12 seconds or the reply to an answer is garbled, and
  `.unavailable(.phoneOffCockpit)` when the phone can't reach the Cockpit for a read, or to send an answer. Ships in slice 1.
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
  - With both paths configured, reads try direct first and fall back on any `.unavailable`. Slice 3 adds replies, and slice 6 new chats, that
    follow the same path order and keep the same ID on both paths and on *Retry*.
  - Slice 4 tracks the path that served the last read for use when sending an answer. With both paths configured,
    an answer starts on that path (direct before the first
    successful read) and falls back only on `.notSent`.
  - On `.noReply` for an answer, `WatchRoute` returns `unconfirmed`, and the screen reads the ask by ID. If direct
    still returns a gateway error and the iPhone serves that read, Igor's next tap starts through the iPhone.
  - When no path can serve a read, the router maps the attempted paths and their reasons to the screen's
    "Can't reach…" line. When the phone becomes reachable, the watch refreshes Chats and the screen
    showing (a thread, Decisions or an ask) and uses each one's latest request's result.
- [Watch relay diagnostics](../../DEBUGGING.md#the-session-log)

## Shape

- **WatchRelayKit** is a Linux-portable SwiftPM target in the `ContextCore` package, which now supports watchOS 11.
  It depends on ChatWireKit and stays outside the wasm builds. In slice 1, `WatchRelay.swift` carries Chats requests
  and replies in a JSON `Data` body under the WatchConnectivity dictionary's `body` key, with dates in Unix seconds.
  It projects `ChatSummary` into row metadata and preserves the list order. `WatchRoute.swift` selects the transport.
  Slice 2 adds the thread request and `WatchMessage`: the speaker from `ChatSpeaker`, the last ten messages without
  system rows and openers, each clipped at a word near 600 characters. Slice 4 adds ask payloads. The shared ask
  payload puts `recommendationKey`'s option first and carries both marks, since `ChatAsk.marked` gives only one.
- **Phone** uses `App/Watch/WatchBridge.swift`, a `WCSessionDelegate` activated at launch. A Chats request makes its
  own `ChatModel` list read, independent of Decisions, ordered with the phone's own reads ([Chat](../specs/2026-10-25-native-chat-design.md), *How old a list is*).
  In slice 2 a thread request reads that thread whole through its own `ChatThreadPoll`, leaving the phone's open thread,
  polls alone; it marks nothing read. The watch sends `.seen(thread:upToID:)` once the end of each unread reply was on
  screen (stories 2027–2030). The phone posts `up_to_id`, so the Cockpit can refuse a cutoff that shares its second with
  a later reply. Retry after a fresh thread read, with delays of 5, 15 and 45 seconds. A successful mark leads only to a
  Chats read. Both reads and the mark give up after 9 seconds, inside the watch's 12.
  In slice 3, replies go through the phone's existing outbox. A reply carries
  a lowercase UUID the watch makes once and reuses on *Retry*; it becomes the `InboxItem` id, already the Cockpit's
  idempotency key. The bridge adds an id the store holds only once (`InboxStore.add` would overwrite it) and reports
  that item's delivery instead. After adding one it waits up to 8 seconds for the sender, then answers `waiting`; the
  watch asks again, under the same id, when that thread opens or refreshes. It also keeps the last 200 ids it took, across launches: a taken id the store has since
  dropped is never added again. It is sent if its thread lists it, else it was deleted on the iPhone. In slice 4 the bridge calls `ChatDecisionsModel.run(.answer(option), on:, from: "watch")`.
  An answer returns `run`'s outcome (`done`, `alreadyAnswered`, `changed`, `refused`), or `unconfirmed` when the POST
  left with no valid Cockpit reply back (a dropped connection, a timeout, a gateway's page). The asks read and the POST
  share one 9-second deadline from the request's arrival; past it nothing is sent. An answer is never queued; it carries the `updated_at` the watch showed, so a newer ask comes back as `changed`. The
  Cockpit has no single-ask endpoint: an ask read by ID is looked up among the open asks, and one not there is finished
  with no recorded answer.
  In slice 6 a new chat is added to the same outbox with no thread, through the Inbox's own add rather than
  `ChatModel.send`, so the iPhone's new-chat screen is untouched. Its id joins the taken ids, and the bridge also keeps
  the threads the last 50 new chats landed in, so a *Retry* after the outbox dropped the item still opens the thread.
  A taken id with neither answers `unknown`.
- **Watch** uses the `GrabberWatch` target (`com.idvorkin.grabbernative.watchkitapp`, `WKCompanionAppBundleIdentifier`
  `com.idvorkin.grabbernative`), embedded under `Watch/` in the iOS app. Slice 1 adds `GrabberWatchApp`, `PhoneLink`
  and `ThreadsView` under `native/Watch/`, with fixture previews for Chats. The watch keeps the last successful Chats
  rows and update time together in a device-local protected cache. Slice 2 adds `ThreadView` and keeps each thread's last
  copy the same way; only a thread's latest read changes it. Slice 3 adds `ReplySheet` and `WatchOutbox` (WatchRelayKit,
  host-tested), the in-memory replies and their states. Slice 4 adds `AsksView`/`AskView` and `WatchAskBook`
  (WatchRelayKit, host-tested), the asks and ask screens, where only the latest read lands.
  Slice 6 adds `WatchNewChat` (WatchRelayKit, host-tested), the one new chat under way, in memory. Each follow-up
  uses the same chat id. `PhoneLink` uses `WatchChatsReads` (WatchRelayKit) to sequence regular refreshes, reloads
  after a read mark, and reloads after a new chat arrives.
- **Build number** matches the phone's because the stamp-build-number phase covers the watch target
  (an embedded watch app with a different CFBundleVersion fails to install).
- **OTA** uses the archive that embeds the watch app. The keyed development export needs a key that can provision its
  App ID. [Deployment and signing](../../DEPLOYING.md#over-the-air-just-ota)

## Slices (one PR each)

1. The target builds, embeds and installs; the transport protocol, the relay, the direct stub and the selection with its
   fallback (host-tested); the Chats list (stories 1717, 1723, 1724, 1735, 1738).
2. A thread's last messages (1718, 1744).
3. Reply by dictation or quick reply, retry included (1719, 1725–1728).
4. Decisions with one-tap options, and a notification tap opening the ask (1720, 1722, 1729–1734, 1736, 1741).
5. When Igor's direct endpoint exists: `DirectTransport` for real, and the phone syncing its address and key (1721, 1737,
   1739, 1740, 1742, 1743).
6. *New chat* on Chats (1749–1754).

## Verification

Slice 4 adds host cases for ask option marks and routing answers after an uncertain delivery.
The testing guide owns the checks for each rung. [Apple Watch verification](../../TESTING.md#apple-watch-verification)
