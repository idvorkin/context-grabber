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
    private var activationFailed = false
    private var replyFailed = false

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
        guard let rows = await chat.readWatchThreads() else { return .unavailable(.phoneOffCockpit) }
        return .threads(WatchRelay.threads(rows))
      case .thread(let key):
        return await thread(key)
      }
    }

    /// A thread's last messages, read whole from the Cockpit on their own: the phone's open thread, its polls and
    /// what it marks seen stay as they are (story 1718). The Cockpit down or away is the phone off the Cockpit
    /// (story 1738); another refusal is its answer.
    private func thread(_ key: String) async -> WatchReply {
      guard chat.cockpit != ChatCockpit.nowhere else { return .failed(reason: ChatCockpit.noAddress) }
      guard !chat.inbox.offline else { return .unavailable(.phoneOffCockpit) }
      var poll = ChatThreadPoll()
      do {
        let (data, response) = try await URLSession.shared.data(
          for: poll.request(key, cockpit: chat.cockpit, opening: true))
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if case .failed = poll.apply(status: status, etag: nil, body: data) {
          if CockpitDown.isDown(status: status) || status >= 500 || status == 0 {
            return .unavailable(.phoneOffCockpit)
          }
          return .failed(reason: "Couldn't read this chat from the Cockpit: HTTP \(status)")
        }
        return .messages(key: key, WatchRelay.lastMessages(poll.messages ?? []))
      } catch {
        return .unavailable(.phoneOffCockpit)
      }
    }

    private func logReply(_ request: WatchRequest?, answer: WatchReply, encoded: Bool) {
      let reason: String?
      switch answer {
      case .threads, .messages: reason = encoded ? nil : "encoding"
      case .failed: reason = "garbled_request"
      case .unavailable(let unavailable): reason = unavailable.rawValue
      }
      var fields: [String: Any] = ["request": request?.kind ?? "garbled", "ok": reason == nil]
      if let reason {
        guard !replyFailed else { return }
        replyFailed = true
        fields["where"] = "watch_reply"
        fields["reason"] = reason
        log.event("error", fields)
      } else {
        replyFailed = false
        fields["action"] = "answered"
        log.event("watch", fields)
      }
    }
  }

  extension WatchBridge: WCSessionDelegate {
    nonisolated func session(
      _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
    ) {
      let paired = session.isPaired
      let installed = session.isWatchAppInstalled
      let systemError = error.map { ($0 as NSError).domain }
      let code = error.map { ($0 as NSError).code }
      Task { @MainActor in
        var fields: [String: Any] = ["state": state.rawValue, "paired": paired, "installed": installed]
        if state == .activated && systemError == nil {
          self.activationFailed = false
          fields["action"] = "activated"
          self.log.event("watch", fields)
        } else if !self.activationFailed {
          self.activationFailed = true
          fields["where"] = "watch_activation"
          fields["domain"] = systemError
          fields["code"] = code
          self.log.event("error", fields)
        }
      }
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
        let message = try? WatchRelay.message(answer)
        self.logReply(request, answer: answer, encoded: message != nil)
        reply.send(message ?? [:])
      }
    }
  }

  /// WatchConnectivity's reply handler, carried across to the main actor; WCSession calls it from any thread.
  private struct UncheckedReply: @unchecked Sendable {
    let send: ([String: Any]) -> Void
  }

#endif
