//  #1599, story 1717 (plan 2026-12-02-watch-app-plan.md): the phone's side of the watch app's relay. The watch can't
//  reach the tailnet-only Cockpit, so it asks here and this answers from the phone's own chat model, which already holds
//  the address, the outbox and the decision rules. Not on the Mac: WatchConnectivity has no session there.

#if os(iOS) && !targetEnvironment(macCatalyst)

  import ContextCore
  import Foundation
  import WatchConnectivity
  import WatchRelayKit

  @MainActor
  final class WatchBridge: NSObject {
    private let chat: ChatModel
    private let log: SessionLog

    init(chat: ChatModel, log: SessionLog) {
      self.chat = chat
      self.log = log
      super.init()
      guard WCSession.isSupported() else { return }
      WCSession.default.delegate = self
      WCSession.default.activate()
    }

    /// The answer to one request from the watch.
    func answer(_ request: WatchRequest) async -> WatchReply {
      switch request {
      case .threads:
        // Off the Cockpit, the watch keeps its own last list and says "Can't reach the Cockpit" (story 1738). The
        // list's banner waits for a second failure in a row on a loaded list, so the first one still answers with
        // the rows last read.
        guard !chat.inbox.offline else { return .unavailable(WatchUnavailable(.phoneOffCockpit, "offline")) }
        await chat.refreshList(reason: "watch")
        if let problem = chat.listProblem {
          if problem == ChatCockpit.noAddress { return .failed(reason: problem) }
          return .unavailable(WatchUnavailable(.phoneOffCockpit, "list read failed"))
        }
        return .threads(WatchRelay.threads(chat.threads))
      }
    }
  }

  extension WatchBridge: WCSessionDelegate {
    nonisolated func session(
      _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
    ) {
      let fields: [String: Any] = [
        "action": "activated", "state": state.rawValue, "paired": session.isPaired,
        "installed": session.isWatchAppInstalled, "error": error.map { "\($0)" } ?? "",
      ]
      Task { @MainActor in self.log.event("watch", fields) }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
      // A watch switch: activate again for the new one.
      session.activate()
    }

    nonisolated func session(
      _ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void
    ) {
      let request = try? WatchRelay.request(from: message)
      let reply = UncheckedReply(send: replyHandler)
      Task { @MainActor in
        let answer: WatchReply
        if let request {
          answer = await self.answer(request)
        } else {
          answer = .failed(reason: "The iPhone didn't understand the watch")
        }
        self.log.event(
          "watch",
          [
            "action": "answered", "request": request?.kind ?? "garbled",
            "ok": { if case .threads = answer { return true } else { return false } }(),
          ])
        reply.send((try? WatchRelay.message(answer)) ?? [:])
      }
    }
  }

  /// WatchConnectivity's reply handler, carried across to the main actor; WCSession calls it from any thread.
  private struct UncheckedReply: @unchecked Sendable {
    let send: ([String: Any]) -> Void
  }

#endif
