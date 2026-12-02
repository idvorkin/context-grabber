//  #1599, stories 1721, 1737 and 1738: the watch's two ways to the Cockpit behind `WatchTransport` (plan
//  2026-12-02-watch-app-plan.md). The relay goes through the iPhone over WatchConnectivity; direct waits for Igor's
//  public endpoint.

import Foundation
import WatchConnectivity
import WatchRelayKit
import os

/// Through the iPhone: one `sendMessage` with a reply. Out of reach is `.notSent`; sent with nothing back within
/// `timeout` (or a send error after it left) is `.noReply`, so the route can try direct.
struct RelayTransport: WatchTransport {
  let path = WatchPath.relay
  var timeout: Duration = .seconds(12)

  func send(_ request: WatchRequest) async -> WatchReply {
    let session = WCSession.default
    guard session.activationState == .activated, session.isReachable else {
      return .unavailable(WatchUnavailable(.notSent, "the iPhone isn't reachable"))
    }
    guard let message = try? WatchRelay.message(request) else { return .failed(reason: "Couldn't ask the iPhone") }
    let once = Once()
    return await withCheckedContinuation { done in
      let finish: @Sendable (WatchReply) -> Void = { reply in if once.take() { done.resume(returning: reply) } }
      session.sendMessage(
        message,
        replyHandler: { answer in
          finish((try? WatchRelay.reply(from: answer)) ?? .failed(reason: "The iPhone's answer was garbled"))
        },
        errorHandler: { error in
          let code = (error as NSError).code
          // Not delivered at all (not reachable, not paired, not installed) is notSent; anything later, noReply.
          let unsent: Set<Int> = [
            WCError.notReachable.rawValue, WCError.deviceNotPaired.rawValue, WCError.watchAppNotInstalled.rawValue,
            WCError.companionAppNotInstalled.rawValue, WCError.sessionNotActivated.rawValue,
          ]
          finish(.unavailable(WatchUnavailable(unsent.contains(code) ? .notSent : .noReply, "WCError \(code)")))
        })
      Task {
        try? await Task.sleep(for: timeout)
        finish(.unavailable(WatchUnavailable(.noReply, "no answer in \(timeout)")))
      }
    }
  }
}

/// Resumes a continuation once, whichever of the reply, the error and the timeout comes first.
private final class Once: Sendable {
  private let taken = OSAllocatedUnfairLock(initialState: false)
  func take() -> Bool {
    taken.withLock { was in
      defer { was = true }
      return !was
    }
  }
}

/// Straight to the Cockpit (story 1737). A stub until the endpoint and its contract exist: it says it isn't
/// configured, so the route goes on to the relay.
struct DirectTransport: WatchTransport {
  let path = WatchPath.direct
  let config: WatchDirectConfig

  func send(_ request: WatchRequest) async -> WatchReply {
    .unavailable(WatchUnavailable(.notSent, "no direct Cockpit endpoint yet"))
  }
}
