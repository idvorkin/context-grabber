//  #1599, stories 1721 and 1737: the watch's two ways to the Cockpit behind `WatchTransport` (plan 2026-12-02-watch-app-plan.md).
//  The relay goes through the iPhone over WatchConnectivity; direct waits for Igor's public endpoint.

import Foundation
import WatchConnectivity
import WatchRelayKit

/// Through the iPhone: one `sendMessage` with a reply. `.unavailable` when the phone can't be reached, so the route
/// can try direct.
struct RelayTransport: WatchTransport {
  static let unreachable = "Can't reach your iPhone"
  let path = WatchPath.relay

  func send(_ request: WatchRequest) async -> WatchReply {
    let session = WCSession.default
    guard session.activationState == .activated, session.isReachable else {
      return .unavailable(reason: Self.unreachable)
    }
    guard let message = try? WatchRelay.message(request) else { return .failed(reason: "Couldn't ask the iPhone") }
    return await withCheckedContinuation { done in
      session.sendMessage(
        message,
        replyHandler: { reply in
          done.resume(returning: (try? WatchRelay.reply(from: reply)) ?? .failed(reason: "The iPhone's answer was garbled"))
        },
        errorHandler: { _ in done.resume(returning: .unavailable(reason: Self.unreachable)) })
    }
  }
}

/// Straight to the Cockpit (story 1737). A stub until the endpoint and its contract exist: it says it isn't
/// configured, so the route always falls back to the relay.
struct DirectTransport: WatchTransport {
  static let notConfigured = "No direct Cockpit endpoint yet"
  let path = WatchPath.direct
  let config: WatchDirectConfig

  func send(_ request: WatchRequest) async -> WatchReply {
    .unavailable(reason: Self.notConfigured)
  }
}
