//  ChatModel: One thread: opening and closing it, its polls, the device's copy, its problems and marking it seen.

import ContextCore
import Foundation

extension ChatModel {
  // MARK: One thread

  func open(_ key: String, screen: String, inChat: Bool) {
    changeScreens { $0.threadOpened(key, screen: screen, inChat: inChat) }
    openThread = screens.openThread
    outboxLogged[key] = nil
    log.event(
      "ui",
      [
        "action": "open_chat_thread", "thread": key,
        "archived": threads.first { $0.key == key }.map { $0.archived ? "yes" : "no" } ?? "not_listed",
        "skill": threads.first { $0.key == key }?.skill ?? "",
      ])
    // #878: the card at the top comes from the open asks, read once per open, not on every poll.
    decisions.threadOpened(key)
    Task { await decisions.refresh(reason: "thread") }
    Task { await readSiteNames() }
    showCopy(key)
    poll?.cancel()
    poll = Task { [weak self] in
      var seenOnce = false
      while !Task.isCancelled {
        guard let self, self.openThread == key else { return }
        // Until the first load lands and is marked seen, every poll tries again (local review).
        if await self.load(key, markSeen: !seenOnce) { seenOnce = true }
        try? await Task.sleep(for: .seconds(Self.pollSeconds))
      }
    }
  }

  func close(_ key: String, screen: String) {
    guard changeScreens({ $0.threadClosed(screen: screen) }) else { return }
    openThread = screens.openThread
    poll?.cancel()
    poll = nil
    if let quiet = polls.closed(key) {
      log.event("chat", ["action": "thread_polls", "thread": key, "unchanged": quiet.unchanged, "bytes": quiet.bytes])
    }
    Task { await refreshList(reason: "thread_closed") }
  }

  /// #878: Igor's answer is now a row in the open thread; read it now rather than on the next poll.
  func readAgain(_ key: String) async {
    guard openThread == key else { return }
    await load(key, markSeen: false)
  }

  // MARK: The device's copy of each thread ("Chats load slow", 2026-11-25)

  /// `GRABBER_CHAT_COPIES=off`: no device copy is read or written, so a test sees a thread's first read as before.
  private static let copiesOff = ProcessInfo.processInfo.environment["GRABBER_CHAT_COPIES"] == "off"

  private static var copiesFolder: URL? {
    guard !copiesOff else { return nil }
    return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
      .appendingPathComponent("chat-threads", isDirectory: true)
  }

  private static func copyFile(_ key: String) -> URL? {
    copiesFolder?.appendingPathComponent(ChatWire.encode(key) + ".json")
  }

  /// A thread opened before shows at once from the device's copy; the open's first read then catches it up.
  private func showCopy(_ key: String) {
    guard threadPolls[key] == nil, let file = Self.copyFile(key), let data = try? Data(contentsOf: file),
      let copy = ChatThreadPoll(saved: data)
    else { return }
    threadPolls[key] = copy
    if threadMessages[key] == nil, let rows = copy.messages {
      threadMessages[key] = rows
      log.event("chat", ["action": "thread_copy_shown", "thread": key, "messages": rows.count, "bytes": data.count])
    }
  }

  /// Written off the main thread after a read that changed the thread; a failed write only logs.
  private func saveCopy(_ key: String, _ poll: ChatThreadPoll) {
    guard let data = poll.saved, let folder = Self.copiesFolder, let file = Self.copyFile(key) else { return }
    let log = log
    Task.detached(priority: .utility) {
      do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
      } catch {
        log.event("error", ["where": "chat_thread_copy", "thread": key, "message": error.localizedDescription])
      }
    }
  }

  /// Every whole or changed read is logged with its bytes; "no change" polls are counted and logged when it closes.
  private func logRead(_ key: String, _ outcome: ChatThreadPoll.Outcome, bytes: Int, opening: Bool) {
    polls.read(key, outcome, bytes: bytes)
    switch outcome {
    case .unchanged:
      break
    case .whole(let count):
      log.event(
        "chat",
        ["action": "thread_read", "thread": key, "read": "whole", "messages": count, "bytes": bytes, "open": opening])
    case .changed(let new, let changed):
      log.event(
        "chat",
        [
          "action": "thread_read", "thread": key, "read": "changed", "new": new, "changed": changed, "bytes": bytes,
          "open": opening,
        ])
    case .failed:
      break  // the failure paths below log it
    }
  }

  /// True once the thread was read and, when asked, marked seen.
  @discardableResult
  func load(_ key: String, markSeen: Bool) async -> Bool {
    guard !inbox.offline else { return false }
    guard cockpit != ChatCockpit.nowhere else {
      threadFailed(key, ChatCockpit.noAddress, why: ChatCockpit.noAddress, kind: .other)
      return false
    }
    let ticket = threadOrder[key, default: ChatReadOrder()].start()
    do {
      // The first read of an open is whole (markSeen is true until it lands); later polls ask only for changes.
      let request = try (threadPolls[key] ?? ChatThreadPoll()).request(key, cockpit: cockpit, opening: markSeen)
      let (data, response) = try await AppTracing.data(for: request, step: markSeen ? .chatThread : nil)
      // A poll, a send and an answered card can read at once: only the newest finished read shows (exg6).
      guard threadOrder[key, default: ChatReadOrder()].mayShow(ticket) else {
        log.event("chat", ["action": "thread_read_dropped", "thread": key, "reason": "stale"])
        return false
      }
      let http = response as? HTTPURLResponse
      let status = http?.statusCode ?? 0
      var poll = threadPolls[key] ?? ChatThreadPoll()
      let outcome = poll.apply(status: status, etag: http?.value(forHTTPHeaderField: "ETag"), body: data)
      threadPolls[key] = poll
      logRead(key, outcome, bytes: data.count, opening: markSeen)
      let rows: [ChatMessage]?
      switch outcome {
      case .failed: rows = nil
      case .unchanged: rows = messages[key] ?? poll.messages
      case .whole, .changed:
        rows = poll.messages
        saveCopy(key, poll)
      }
      guard let rows else {
        if CockpitDown.isDown(status: status) {
          threadDownFailed(key, CockpitDown.how(status: status), why: "HTTP \(status)")
          return false
        }
        threadFailed(
          key, "\(Self.threadFailure): HTTP \(status)", why: "HTTP \(status)", kind: CockpitOutage.kind(status: status))
        return false
      }
      let before = threadMessages[key]?.last?.id
      threadMessages[key] = rows
      changeLinks { $0.threadRead(key, rows) }
      logOutageEnded(changeProblems { $0.threadLanded(key, now: Self.nowMs) })
      let landed = ChatThreadLanding.landed(key, rows: rows, before: before, opening: markSeen, items: inbox.items)
      if let last = landed.failedReply {
        log.event(
          "chat",
          [
            "action": "reply_failed", "thread": key, "message": last.id,
            "skill": ChatSpeaker.skillAuthor(last) ?? "",
          ])
      }
      logOutbox(key, rows)
      // A sent message the Cockpit's thread now holds is done with the outbox.
      if !landed.delivered.isEmpty { inbox.forget(landed.delivered) }
      // What is on screen is shown: it never notifies later.
      if let last = rows.last { notified = ChatNotify.record(key, last.ts, into: notified) }
      // The open's first read, or a new reply on screen, is read here and on the laptop.
      if landed.marksSeen {
        return await seen(key, shown: rows)
      }
      return true
    } catch  where ChatReadOrder.isCancellation(error) {
      // Closing the thread mid-read is not a failure: no problem waits for it when it opens again (exg6).
      log.event("chat", ["action": "thread_read_dropped", "thread": key, "reason": "cancelled"])
      return false
    } catch {
      // After any error the next read is a whole one (cockpit story 346); what is on screen stays.
      threadPolls[key]?.forget()
      guard threadOrder[key, default: ChatReadOrder()].mayShow(ticket) else {
        log.event("chat", ["action": "thread_read_dropped", "thread": key, "reason": "stale"])
        return false
      }
      if CockpitDown.isDown(error) {
        threadDownFailed(key, CockpitDown.how(error), why: error.localizedDescription)
        return false
      }
      threadFailed(
        key, CockpitReach.problem(error, otherwise: Self.threadFailure), why: error.localizedDescription,
        kind: CockpitOutage.kind(error))
      return false
    }
  }

  /// #809: the thread's share of the outbox, once per open, again when the sent items it does not hold change, and
  /// once when one has stayed unheld for minutes.
  private func logOutbox(_ key: String, _ rows: [ChatMessage]) {
    let look = ChatOutboxLook.thread(
      key, items: inbox.items, messages: rows, now: Int64(Date().timeIntervalSince1970 * 1000))
    guard outboxLogged[key, default: .init()].logs(look) else { return }
    log.event("chat", look.logFields(thread: key))
  }

  private static let threadFailure = ChatReadProblems.threadFailure

  /// Logged once per spell: a poll that fails the same way again stays quiet.
  private func threadFailed(_ key: String, _ problem: String, why: String, kind: CockpitOutage.Kind) {
    let failure = changeProblems { $0.threadFailed(key, problem, kind: kind, now: Self.nowMs) }
    fileOutage(failure.report)
    if failure.newProblem { log.event("error", ["where": "chat_thread", "thread": key, "message": why]) }
  }

  /// Stories 1604–1606: the thread's read found the Cockpit down. Its banner, the messages last read kept under it,
  /// shows at once on a thread never read, else at the second failed poll in a row; the poll goes on reading.
  private func threadDownFailed(_ key: String, _ how: String, why: String) {
    let failure = changeProblems {
      $0.threadDown(key, how, loaded: messages[key] != nil, now: Self.nowMs, timeZone: .current)
    }
    fileOutage(failure.report)
    guard failure.shown else {
      return log.event(
        "chat", ["action": "thread_read_failed", "thread": key, "reason": why, "down": true, "shown": false])
    }
    if failure.newProblem { log.event("error", ["where": "chat_thread", "thread": key, "message": why]) }
  }

  /// Story 2050: marks the thread read through the newest message `shown`, never one the phone hasn't shown.
  @discardableResult
  func seen(_ key: String, shown: [ChatMessage]) async -> Bool {
    do {
      let (body, response) = try await CockpitHTTP.data(
        for: try ChatSeen.request(key, shown: shown, cockpit: cockpit))
      switch ChatSeen.answer(status: (response as? HTTPURLResponse)?.statusCode, body: body) {
      case .marked: break
      case .sameSecond:
        log.event("chat", ["action": "seen_later", "thread": key, "reason": "same_second"])
        return false
      case .failed(let why):
        log.event("chat", ["action": "seen_failed", "thread": key, "reason": why])
        return false
      }
      threads = listOrder.seen(key, in: threads)
      return true
    } catch {
      log.event("chat", ["action": "seen_failed", "thread": key, "reason": error.localizedDescription])
      return false
    }
  }

  /// This phone's messages for a thread that the Cockpit does not list yet: waiting, refused, or just sent.
  func pending(in key: String) -> [InboxItem] {
    ChatWire.pending(
      in: key, items: inbox.items, messages: messages[key], now: Int64(Date().timeIntervalSince1970 * 1000))
  }

  /// New threads not yet on the Cockpit (a share or a + that has not left the phone, or was refused), and a message
  /// for a chat the list does not hold (#587).
  var pendingThreads: [InboxItem] { ChatWire.pendingThreads(inbox.items, listed: threads) }

  var earlierShares: [InboxItem] { inbox.items.filter(\.isEarlierShare) }
}
