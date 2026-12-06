//  #1599, stories 1721, 1737 and 1738: the watch's two ways to the Cockpit behind `WatchTransport` (plan
//  2026-12-02-watch-app-plan.md). The relay goes through the iPhone over WatchConnectivity; direct waits for Igor's
//  public endpoint.

import Foundation
import WatchConnectivity
import WatchRelayKit
import os

/// Through the iPhone: one `sendMessage` with a reply. Out of reach is `.notSent`; sent with nothing back within
/// `WatchRelay.replyTimeout` (or a send error after it left) is `.noReply`.
struct RelayTransport: WatchTransport {
  let path = WatchPath.relay

  func send(_ request: WatchRequest) async -> WatchReply {
    let session = WCSession.default
    guard session.activationState == .activated, session.isReachable else {
      return .unavailable(.notSent)
    }
    guard let message = try? WatchRelay.message(request) else { return .failed(reason: "Couldn't ask the iPhone") }
    let once = Once()
    return await withCheckedContinuation { done in
      let finish: @Sendable (WatchReply) -> Void = { reply in if once.take() { done.resume(returning: reply) } }
      session.sendMessage(
        message,
        replyHandler: { answer in
          if let reply = try? WatchRelay.reply(from: answer) { return finish(reply) }
          // An answer may have got through, so a garbled reply to one is nothing certain (story 1741).
          if request.tappedAsk != nil { return finish(.unavailable(.noReply)) }
          if case .habit = request { return finish(.unavailable(.noReply)) }
          finish(.failed(reason: "The iPhone's answer was garbled"))
        },
        errorHandler: { error in
          let code = (error as NSError).code
          // Not delivered at all (not reachable, not paired, not installed) is notSent; anything later, noReply.
          let unsent: Set<Int> = [
            WCError.notReachable.rawValue, WCError.deviceNotPaired.rawValue, WCError.watchAppNotInstalled.rawValue,
            WCError.companionAppNotInstalled.rawValue, WCError.sessionNotActivated.rawValue,
          ]
          finish(.unavailable(unsent.contains(code) ? .notSent : .noReply))
        })
      Task {
        try? await Task.sleep(for: .seconds(WatchRelay.replyTimeout))
        finish(.unavailable(.noReply))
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

  func send(_ request: WatchRequest) async -> WatchReply {
    .unavailable(.notSent)
  }
}
