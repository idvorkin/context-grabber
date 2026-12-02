//  #1599, stories 1717 and 1718 (plan 2026-12-02-watch-app-plan.md): the phone's side of the watch app's relay. The
//  watch can't reach the tailnet-only Cockpit, so it asks here and this answers using the phone's chat model, which
//  already holds the address, the outbox and the decision rules; a thread is read on its own. Not on the Mac:
//  WatchConnectivity has no session there.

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

    /// What one request came to; `failure` is the log's content-free reason for a `.failed` reply.
    private struct Answer {
      let reply: WatchReply
      var failure: String?

      static let offCockpit = Answer(reply: .unavailable(.phoneOffCockpit))
    }

    /// The answer to one request from the watch.
    private func answer(_ request: WatchRequest) async -> Answer {
      switch request {
      case .threads:
        guard let rows = await chat.readWatchThreads(timeout: WatchRelay.cockpitTimeout) else { return .offCockpit }
        return Answer(reply: .threads(WatchRelay.threads(rows)))
      case .thread(let key):
        return await thread(key)
      case .reply(let thread, let id, let text):
        return await reply(text, to: thread, id: id)
      }
    }

    /// How long a reply waits for the phone's sender before it answers "waiting" (story 1726).
    private static let deliveryWait: Duration = .seconds(8)

    /// A wrist reply into the phone's outbox under the watch's id, so it goes like a reply typed on the phone
    /// (story 1719). An id the outbox already holds is never added again: its delivery is the answer, so *Retry* and
    /// asking after a waiting reply post nothing twice (stories 1726, 1728).
    private func reply(_ text: String, to thread: String, id: String) async -> Answer {
      guard let store = chat.inbox.store else {
        return Answer(reply: .failed(reason: "This build has no App Group, so no Inbox"), failure: "no_app_group")
      }
      if let held = store.item(id) { return Answer(reply: .delivery(id: id, Self.delivery(held.delivery))) }
      var draft = InboxDraft()
      draft.text = text
      do {
        try chat.send(&draft, thread: thread, id: id)
      } catch {
        return Answer(reply: .failed(reason: error.localizedDescription), failure: "inbox_add")
      }
      let until = ContinuousClock.now + Self.deliveryWait
      while ContinuousClock.now < until {
        if let item = store.item(id), item.delivery != .waiting {
          return Answer(reply: .delivery(id: id, Self.delivery(item.delivery)))
        }
        try? await Task.sleep(for: .milliseconds(400))
      }
      return Answer(reply: .delivery(id: id, store.item(id).map { Self.delivery($0.delivery) } ?? .waiting))
    }

    private static func delivery(_ delivery: InboxItem.Delivery) -> WatchDelivery {
      switch delivery {
      case .waiting: .waiting
      case .sent: .sent
      case .refused(let reason): .refused(reason: reason)
      }
    }

    /// A thread's last messages, read whole from the Cockpit on their own: the phone's open thread, its polls and
    /// what it marks seen stay as they are (story 1718). The Cockpit down or away is the phone off the Cockpit
    /// (story 1738); another refusal is its answer.
    private func thread(_ key: String) async -> Answer {
      guard chat.cockpit != ChatCockpit.nowhere else {
        return Answer(reply: .failed(reason: ChatCockpit.noAddress), failure: "no_address")
      }
      guard !chat.inbox.offline else { return .offCockpit }
      var poll = ChatThreadPoll()
      do {
        var request = try poll.request(key, cockpit: chat.cockpit, opening: true)
        request.timeoutInterval = WatchRelay.cockpitTimeout
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if CockpitDown.isDown(status: status) || status == 0 { return .offCockpit }
        if status != 200 {
          return Answer(
            reply: .failed(reason: "Couldn't read this chat from the Cockpit: HTTP \(status)"),
            failure: "http_\(status)")
        }
        _ = poll.apply(status: status, etag: nil, body: data)
        guard let messages = poll.messages else {
          return Answer(
            reply: .failed(reason: "Couldn't read the Cockpit's answer for this chat"), failure: "unreadable")
        }
        return Answer(reply: .messages(key: key, WatchRelay.lastMessages(messages)))
      } catch {
        return .offCockpit
      }
    }

    private func logReply(_ request: WatchRequest?, answer: Answer, encoded: Bool) {
      let reason: String?
      switch answer.reply {
      case .threads, .messages, .delivery: reason = encoded ? nil : "encoding"
      case .failed: reason = answer.failure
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
        let answer: Answer
        if let request {
          answer = await self.answer(request)
        } else {
          answer = Answer(
            reply: .failed(reason: "The iPhone didn't understand the watch"), failure: "garbled_request")
        }
        let message = try? WatchRelay.message(answer.reply)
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
