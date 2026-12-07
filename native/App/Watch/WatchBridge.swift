//  #1599, stories 1717–1720, 1722, 1726, 1728–1734, 1749–1752 (plan 2026-12-02-watch-app-plan.md): the phone's side
//  of the watch app's relay. The watch can't reach the tailnet-only Cockpit, so it asks here and this answers using
//  the phone's chat model, which already holds the address, the outbox and the decision rules; a thread is read on
//  its own. Not on the Mac: WatchConnectivity has no session there.

#if os(iOS) && !targetEnvironment(macCatalyst)

  import Combine
  import ContextCore
  import Foundation
  import WatchConnectivity
  import WatchRelayKit

  @MainActor
  final class WatchBridge: NSObject {
    let chat: ChatModel
    /// The daily strip the watch's habit line reads and taps (stories 1799, 2039; WatchBridge+Habits.swift).
    let strip: DailyStripModel?
    private let log: SessionLog
    private let database: AppDatabase
    private var activationFailed = false
    private var replyFailed = false
    /// The decisions and unread counts, pushed to the watch face whenever either changes (stories 1757, 2000). An older
    /// read never reaches it (stories 1791, 2001); the feeds' correcting push (story 1776) is a backstop.
    private var glanceWatch: AnyCancellable?
    private var unreadWatch: AnyCancellable?
    /// Holds the newest of each count: every push sends both, also once the session activates (stories 1761, 1775).
    private var feeds = WatchGlanceFeeds()
    private var watchInstalled = false
    private var complicationOnFace = false
    /// When the counts last went as complication data, which a resend waits on (story 2049).
    private var lastComplicationPush: Date?

    init(chat: ChatModel, strip: DailyStripModel?, log: SessionLog, database: AppDatabase) {
      self.chat = chat
      self.strip = strip
      self.log = log
      self.database = database
      super.init()
      guard WCSession.isSupported() else { return }
      WCSession.default.delegate = self
      WCSession.default.activate()
      #if targetEnvironment(simulator)
        if let ask = ProcessInfo.processInfo.environment["GRABBER_WATCH_REQUEST"] { askAsTheWatch(ask) }
      #endif
      // An empty list before a first read, offline or with no address is no count (stories 1758, 1778).
      glanceWatch = chat.decisions.$asks
        .compactMap { asks in
          chat.decisions.countedAt.map { WatchGlance(asks: asks.map(WatchAsk.init), countedAt: $0) }
        }
        .sink { [weak self] glance in
          guard let self, self.feeds.offer(glance) else { return }
          self.pushGlance(resend: self.feeds.resending)
        }
      // Chats with a reply not yet read, each once, as the badge counts them; none before a first list read.
      unreadWatch = chat.$threads
        .compactMap { [weak chat] rows in
          chat?.listCountedAt.map {
            WatchGlance(.unread, count: rows.filter { !$0.done && $0.unread > 0 }.count, countedAt: $0)
          }
        }
        .sink { [weak self] unread in
          guard let self, self.feeds.offer(unread) else { return }
          self.pushGlance(resend: self.feeds.resending)
        }
    }

    /// The count to the watch: as complication data while a Grabber complication is on the active face (Apple
    /// allows 50 a day, and it wakes the watch app), else as plain user info, delivered when the watch app next runs.
    /// `resend`: only the same decisions told again (story 2049), as complication data only while more than the
    /// reserve remain and the last went 55 minutes ago; as plain user info it leaves a queued complication transfer.
    private func pushGlance(resend: Bool = false) {
      let session = WCSession.default
      let glances = feeds.current
      guard !glances.isEmpty, session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
        let info = try? WatchGlance.userInfo(glances)
      else { return }
      let complication = WatchGlanceFeed.usesComplication(
        resend: resend, complicationOnFace: session.isComplicationEnabled,
        remaining: session.remainingComplicationUserInfoTransfers,
        sinceLastComplication: lastComplicationPush.map { Date().timeIntervalSince($0) })
      // Only the newest count matters: a queued older one is dropped.
      for transfer in session.outstandingUserInfoTransfers
      where !WatchGlance.glances(from: transfer.userInfo).isEmpty
        && (complication || !resend || !transfer.isCurrentComplicationInfo)
      {
        transfer.cancel()
      }
      if complication {
        session.transferCurrentComplicationUserInfo(info)
        lastComplicationPush = Date()
      } else {
        session.transferUserInfo(info)
      }
      log.event(
        "watch",
        [
          "action": "glance_pushed", "decisions": feeds.current(.decisions)?.count ?? -1,
          "unread": feeds.current(.unread)?.count ?? -1,
          "complication": complication, "resend": resend,
          "left": session.remainingComplicationUserInfoTransfers,
        ])
    }

    /// Push only when the watch app or a complication has just become reachable: other changes don't spend the day's 50.
    private func watchStateChanged(installed: Bool, complication: Bool) {
      let gained = (installed && !watchInstalled) || (complication && !complicationOnFace)
      watchInstalled = installed
      complicationOnFace = complication
      if gained { pushGlance() }
    }

    /// What one request came to; `failure` is the log's content-free reason for a `.failed` reply.
    struct Answer {
      let reply: WatchReply
      var failure: String?

      static let offCockpit = Answer(reply: .unavailable(.phoneOffCockpit))
    }

    /// The answer to one request from the watch.
    /// `deadline`: when the watch's wait leaves no more time to ask the Cockpit, counted from the request's arrival.
    private func answer(_ request: WatchRequest, by deadline: ContinuousClock.Instant) async -> Answer {
      switch request {
      case .threads:
        guard let rows = await chat.readWatchThreads(timeout: WatchRelay.cockpitTimeout) else { return .offCockpit }
        return Answer(reply: .threads(WatchRelay.threads(rows)))
      case .thread(let key):
        return await thread(key)
      case .reply(let thread, let id, let text):
        return await reply(text, to: thread, id: id)
      case .newChat(let id, let text):
        return await newChat(text, id: id)
      case .seen(let thread, let upToID):
        return await seen(thread, upToID: upToID)
      case .asks:
        if let unread = await readAsks(by: deadline) { return unread }
        return Answer(reply: .asks(chat.decisions.asks.map(WatchAsk.init)))
      case .ask(let id):
        if let unread = await readAsks(by: deadline) { return unread }
        // Only open asks are listed: one not among them is finished. The list carries no recorded answer.
        return Answer(
          reply: .ask(
            id: id, chat.decisions.asks.first { $0.id == id }.map { .open(WatchAsk($0)) } ?? .finished(recorded: nil)))
      case .answer(let id, let option, let updatedAt):
        return await answer(id, option: option, updatedAt: updatedAt, by: deadline)
      case .snooze(let id, let preset):
        return await snooze(id, preset: preset, by: deadline)
      case .habits:
        return Answer(reply: habitsReply(tap: nil))
      case .habit(let item):
        return Answer(reply: habitsReply(tap: item))
      }
    }

    /// The open asks read afresh; nil when they were, else the answer that says why not. A read cancelled, or
    /// overtaken by a tap on the phone or a newer read that failed, is made once more.
    func readAsks(by deadline: ContinuousClock.Instant) async -> Answer? {
      let decisions = chat.decisions
      guard decisions.cockpit != ChatCockpit.nowhere else {
        return Answer(reply: .failed(reason: ChatCockpit.noAddress), failure: "no_address")
      }
      for _ in 1...2 {
        guard let timeout = WatchAnswerPost.timeLeft(until: deadline) else { return .offCockpit }
        switch await decisions.read(reason: "watch", timeout: timeout) {
        case .fresh: return nil
        case .dropped: continue
        case .away: return .offCockpit
        case .failed(let why, let code):
          return Answer(reply: .failed(reason: "Couldn't read the decisions from the Cockpit: \(why)"), failure: code)
        }
      }
      return Answer(reply: .failed(reason: "The decisions changed on the iPhone — try again"), failure: "dropped")
    }

    /// One tap's answer, through the phone's own decision rules (`ChatDecisionsModel.run`, from "watch"); never
    /// queued (stories 1720, 1730–1732). The version the watch showed decides *changed* before anything is sent.
    private func answer(
      _ id: String, option key: String, updatedAt: String, by deadline: ContinuousClock.Instant
    ) async -> Answer {
      func answered(_ answer: WatchAnswer) -> Answer { Answer(reply: .answered(ask: id, answer)) }
      let decisions = chat.decisions
      // Phone offline: not sent, said as the phone off the Cockpit, which an answer never tries another way after.
      if let unread = await readAsks(by: deadline) {
        guard case .failed(let why) = unread.reply else { return unread }
        return Answer(reply: .answered(ask: id, .refused("\(why) — not sent")), failure: unread.failure)
      }
      guard let ask = decisions.asks.first(where: { $0.id == id }) else { return answered(.alreadyAnswered) }
      guard ask.updatedAt == updatedAt else { return answered(.changed(WatchAsk(ask))) }
      guard let option = ask.options.first(where: { $0.key == key }) else {
        return answered(.refused("that option is no longer offered"))
      }
      let post = WatchAnswerPost(deadline: deadline)
      guard
        let outcome = await decisions.run(
          .answer(option), on: ask, from: "watch", transport: { try await post.send($0) })
      else {
        return answered(.refused("an answer to this ask is already on its way"))
      }
      switch outcome {
      case .done: return answered(.done)
      case .alreadyAnswered: return answered(.alreadyAnswered)
      case .changed(let fresh): return answered(.changed(fresh.map(WatchAsk.init)))
      case .refused(let why):
        switch post.state {
        case .unsettled: return answered(.unconfirmed)
        case .notSent: return .offCockpit
        case .unused, .settled: return answered(.refused(why))
        }
      }
    }

    /// How long a reply waits for the phone's sender before it answers "waiting" (story 1726).
    private static let deliveryWait: Duration = .seconds(8)

    /// A wrist reply into the phone's outbox under the watch's id, so it goes like a reply typed on the phone
    /// (story 1719). An id taken before is never added again: where that reply is now is the answer, so *Retry* and
    /// asking after a waiting reply post nothing twice (stories 1726, 1728).
    private func reply(_ text: String, to thread: String, id: String) async -> Answer {
      guard let store = chat.inbox.store else {
        return Answer(reply: .failed(reason: "This build has no App Group, so no Inbox"), failure: "no_app_group")
      }
      if let held = store.item(id) { return Answer(reply: .delivery(id: id, Self.delivery(held.delivery))) }
      if taken.contains(id) { return await gone(id, from: thread) }
      var draft = InboxDraft()
      draft.text = text
      do {
        try chat.send(&draft, thread: thread, id: id)
      } catch {
        return Answer(reply: .failed(reason: error.localizedDescription), failure: "inbox_add")
      }
      recordTaken(id)
      let until = ContinuousClock.now + Self.deliveryWait
      while ContinuousClock.now < until {
        guard let item = store.item(id) else { return await gone(id, from: thread) }
        if item.delivery != .waiting { return Answer(reply: .delivery(id: id, Self.delivery(item.delivery))) }
        try? await Task.sleep(for: .milliseconds(400))
      }
      guard let item = store.item(id) else { return await gone(id, from: thread) }
      return Answer(reply: .delivery(id: id, Self.delivery(item.delivery)))
    }

    /// A reply taken before that the outbox no longer holds: delivered when its thread lists it, else deleted here.
    private func gone(_ id: String, from thread: String) async -> Answer {
      let sent = Answer(reply: .delivery(id: id, .sent))
      if chat.messages[thread]?.contains(where: { $0.id == id }) == true { return sent }
      switch await read(thread) {
      case .unread(let answer): return answer
      case .messages(let messages, _):
        if messages.contains(where: { $0.id == id }) { return sent }
        return Answer(reply: .delivery(id: id, .refused(reason: "Deleted on the iPhone")))
      }
    }

    /// A new chat from the wrist (stories 1749–1752): its first message into the phone's outbox with no thread, under the
    /// watch's id, as *Start a chat* sends one; the Cockpit makes the thread. An id taken before is never added again,
    /// so *Retry* makes one thread at most; where it is now is the answer.
    private func newChat(_ text: String, id: String) async -> Answer {
      guard let store = chat.inbox.store else {
        return Answer(reply: .failed(reason: "This build has no App Group, so no Inbox"), failure: "no_app_group")
      }
      if let held = store.item(id) { return started(id, held) }
      if taken.contains(id) { return startedGone(id) }
      var draft = InboxDraft()
      draft.text = text
      do {
        // The Inbox's own add, not the phone's new-chat screen's send: that screen's bookkeeping stays its own.
        try chat.inbox.add(&draft, id: id, thread: nil)
      } catch {
        return Answer(reply: .failed(reason: error.localizedDescription), failure: "inbox_add")
      }
      recordTaken(id)
      let until = ContinuousClock.now + Self.deliveryWait
      while ContinuousClock.now < until {
        guard let item = store.item(id) else { return startedGone(id) }
        if item.delivery != .waiting { return started(id, item) }
        try? await Task.sleep(for: .milliseconds(400))
      }
      guard let item = store.item(id) else { return startedGone(id) }
      return started(id, item)
    }

    private func started(_ id: String, _ item: InboxItem) -> Answer {
      switch item.delivery {
      case .waiting: return Answer(reply: .started(id: id, .waiting))
      case .refused(let reason): return Answer(reply: .started(id: id, .refused(reason: reason)))
      case .sent:
        guard let thread = item.chatThread else { return Answer(reply: .started(id: id, .unknown)) }
        recordLanded(id, in: thread)
        return Answer(reply: .started(id: id, .landed(thread: thread)))
      }
    }

    /// A new chat the outbox no longer holds (dropped once its thread was read, or deleted here): its thread when it
    /// was seen landing, else Chats will say.
    private func startedGone(_ id: String) -> Answer {
      Answer(reply: .started(id: id, landedThreads[id].map { .landed(thread: $0) } ?? .unknown))
    }

    /// The threads the watch's new chats landed in, kept across launches: the outbox forgets an item once its thread
    /// is read, and a *Retry* after that still opens the thread.
    private static let landedKey = "watch_new_chat_threads"
    private static let landedLimit = 50

    private var landedThreads: [String: String] {
      var map: [String: String] = [:]
      for line in (database.setting(Self.landedKey) ?? "").split(separator: "\n") {
        let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
        if parts.count == 2 { map[parts[0]] = parts[1] }
      }
      return map
    }

    private func recordLanded(_ id: String, in thread: String) {
      guard landedThreads[id] == nil else { return }
      let lines = (database.setting(Self.landedKey) ?? "").split(separator: "\n").map(String.init)
      database.setSetting(
        Self.landedKey, (lines + ["\(id)\t\(thread)"]).suffix(Self.landedLimit).joined(separator: "\n"))
    }

    /// The last replies and new chats taken from the watch, kept across launches: the outbox drops an item once
    /// the Cockpit lists it or Igor deletes it, and its id must not be added again.
    private static let takenKey = "watch_reply_ids"
    private static let takenLimit = 200

    private var taken: [String] {
      (database.setting(Self.takenKey) ?? "").split(separator: "\n").map(String.init)
    }

    private func recordTaken(_ id: String) {
      database.setSetting(Self.takenKey, (taken + [id]).suffix(Self.takenLimit).joined(separator: "\n"))
    }

    private static func delivery(_ delivery: InboxItem.Delivery) -> WatchDelivery {
      switch delivery {
      case .waiting: .waiting
      case .sent: .sent
      case .refused(let reason): .refused(reason: reason)
      }
    }

    /// A thread's last messages, read whole from the Cockpit on their own: the phone's open thread and its polls stay
    /// as they are (story 1718), and nothing is marked read until the watch says so (story 2027). The Cockpit down or away is the phone off the Cockpit
    /// (story 1738); another refusal is its answer.
    private func thread(_ key: String) async -> Answer {
      switch await read(key) {
      case .messages(let messages, let seen):
        Answer(reply: .messages(key: key, WatchRelay.lastMessages(messages, seen: seen)))
      case .unread(let answer): answer
      }
    }

    private enum ThreadRead {
      case messages([ChatMessage], seen: String?)
      case unread(Answer)
    }

    private func read(_ key: String) async -> ThreadRead {
      guard chat.cockpit != ChatCockpit.nowhere else {
        return .unread(Answer(reply: .failed(reason: ChatCockpit.noAddress), failure: "no_address"))
      }
      guard !chat.inbox.offline else { return .unread(.offCockpit) }
      var poll = ChatThreadPoll()
      do {
        var request = try poll.request(key, cockpit: chat.cockpit, opening: true)
        request.timeoutInterval = WatchRelay.cockpitTimeout
        let (data, response) = try await CockpitHTTP.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if CockpitDown.isDown(status: status) || status == 0 { return .unread(.offCockpit) }
        if status != 200 {
          return .unread(
            Answer(
              reply: .failed(reason: "Couldn't read this chat from the Cockpit: HTTP \(status)"),
              failure: "http_\(status)"))
        }
        _ = poll.apply(status: status, etag: nil, body: data)
        guard let messages = poll.messages else {
          return .unread(
            Answer(
              reply: .failed(reason: "Couldn't read the Cockpit's answer for this chat"), failure: "unreadable"))
        }
        return .messages(messages, seen: WatchSeen.mark(in: data))
      } catch {
        return .unread(.offCockpit)
      }
    }

    #if targetEnvironment(simulator)
      /// Launch hook `GRABBER_WATCH_REQUEST=threads` (bead context-grabber-zzri), `habits` or `habit:<item>` (stories
      /// 1799, 2039): the watch's request, a moment after launch, through the handler a paired watch's message
      /// reaches. Logs `watch` hook_reply with the number of chats the watch would get (`threads: -1` when none), or
      /// for the habits the reply's kind and its values (or its reason).
      private func askAsTheWatch(_ ask: String) {
        let request: WatchRequest? =
          switch ask {
          case "threads": .threads
          case "habits": .habits
          case _ where ask.hasPrefix("habit:"): .habit(item: String(ask.dropFirst("habit:".count)))
          default: nil
          }
        guard let request, let message = try? WatchRelay.message(request) else {
          return log.event("error", ["where": "watch_request_hook", "request": ask])
        }
        Task { @MainActor [weak self] in
          try? await Task.sleep(for: .seconds(3))
          guard let self else { return }
          self.session(WCSession.default, didReceiveMessage: message) { reply in
            var threads: Int?
            var said: [String: String] = [:]
            switch try? WatchRelay.reply(from: reply) {
            case .threads(let rows)?: threads = rows.count
            case .habits(let strip)?:
              said = [
                "reply": "habits", "habits": strip.habits.map { "\($0.item)=\($0.value)" }.joined(separator: " "),
              ]
            case .failed(let reason)?: said = ["reply": "failed", "reason": reason]
            default: if case .threads = request { threads = -1 } else { said = ["reply": "none"] }
            }
            Task { @MainActor [weak self, threads, said] in
              var fields: [String: Any] = said
              fields["action"] = "hook_reply"
              fields["request"] = ask
              if let threads { fields["threads"] = threads }
              self?.log.event("watch", fields)
            }
          }
        }
      }
    #endif

    /// The Cockpit marks the thread read up to the message the watch showed to its end (story 2027), then the phone's
    /// list catches up, and with it the face.
    private func seen(_ key: String, upToID: String) async -> Answer {
      guard chat.cockpit != ChatCockpit.nowhere else {
        return Answer(reply: .failed(reason: ChatCockpit.noAddress), failure: "no_address")
      }
      guard !upToID.isEmpty else {
        return Answer(reply: .failed(reason: "No message to mark read"), failure: "no_message_id")
      }
      guard !chat.inbox.offline else { return .offCockpit }
      do {
        var request = try ChatWire.seenRequest(key, upToID: upToID, cockpit: chat.cockpit)
        request.timeoutInterval = WatchRelay.cockpitTimeout
        let (data, response) = try await CockpitHTTP.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if CockpitDown.isDown(status: status) || status == 0 { return .offCockpit }
        if status == 409,
          (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["code"] as? String == "same_second"
        {
          return Answer(reply: .failed(reason: "Another reply arrived in the same second"), failure: "same_second")
        }
        guard status == 200 else {
          return Answer(
            reply: .failed(reason: "Couldn't mark this chat read: HTTP \(status)"), failure: "http_\(status)")
        }
        Task { _ = await chat.readWatchThreads(timeout: WatchRelay.cockpitTimeout) }
        return Answer(reply: .seen(thread: key, upToID: upToID))
      } catch {
        return .offCockpit
      }
    }

    private func logReply(_ request: WatchRequest?, answer: Answer, encoded: Bool) {
      let reason: String?
      switch answer.reply {
      case .threads, .messages, .delivery, .started, .asks, .ask, .answered, .seen, .habits:
        reason = encoded ? answer.failure : "encoding"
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
      let complication = session.isComplicationEnabled
      let systemError = error.map { ($0 as NSError).domain }
      let code = error.map { ($0 as NSError).code }
      Task { @MainActor in
        var fields: [String: Any] = ["state": state.rawValue, "paired": paired, "installed": installed]
        if state == .activated && systemError == nil {
          self.activationFailed = false
          self.watchInstalled = false
          self.complicationOnFace = false
          self.watchStateChanged(installed: installed, complication: complication)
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

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
      guard session.activationState == .activated else { return }
      let installed = session.isWatchAppInstalled
      let complication = session.isComplicationEnabled
      Task { @MainActor in self.watchStateChanged(installed: installed, complication: complication) }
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
      let deadline = ContinuousClock.now + .seconds(WatchRelay.cockpitTimeout)
      Task { @MainActor in
        let answer: Answer
        if let request {
          answer = await self.answer(request, by: deadline)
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

  /// One answer's POST inside what is left of the watch's wait, and whether the Cockpit settled it.
  @MainActor
  final class WatchAnswerPost {
    enum State { case unused, notSent, unsettled, settled }

    private(set) var state = State.unused
    private let deadline: ContinuousClock.Instant

    init(deadline: ContinuousClock.Instant) { self.deadline = deadline }

    /// Seconds left to ask the Cockpit; nil when there is too little to start.
    static func timeLeft(until deadline: ContinuousClock.Instant) -> TimeInterval? {
      let left = (deadline - .now) / .seconds(1)
      return left >= 1 ? left : nil
    }

    func send(_ request: URLRequest) async throws -> (Data, Int?) {
      state = .notSent
      guard let timeout = Self.timeLeft(until: deadline) else { throw URLError(.timedOut) }
      var request = request
      request.timeoutInterval = timeout
      do {
        let (data, status) = try await ChatDecisionsModel.transport(request)
        state = ChatDecisions.settles(status: status, body: data) ? .settled : .unsettled
        return (data, status)
      } catch {
        if !ChatDecisions.neverSent(error) { state = .unsettled }
        throw error
      }
    }
  }

  /// WatchConnectivity's reply handler, carried across to the main actor; WCSession calls it from any thread.
  private struct UncheckedReply: @unchecked Sendable {
    let send: ([String: Any]) -> Void
  }

#endif
