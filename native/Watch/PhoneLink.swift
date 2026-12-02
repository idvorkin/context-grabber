//  #1599, stories 1717, 1721 and 1737: the watch's link to the Cockpit. Every request goes through `WatchRoute`,
//  using the phone until a direct endpoint exists; the last good answer is kept so the wrist still shows what it
//  had and says why. Each request logs its path, never content.

import Foundation
import Observation
import WatchConnectivity
import WatchRelayKit
import os

@MainActor
@Observable
final class PhoneLink: NSObject {
  var threads: [WatchThread] { snapshot?.threads ?? [] }
  var updatedAt: Date? { snapshot?.updatedAt }
  /// Why the last refresh didn't land, said under the list; nil after one that did.
  private(set) var problem: String?
  private(set) var loading = false

  private struct Snapshot: Codable {
    let threads: [WatchThread]
    let updatedAt: Date
  }

  private static let cache = URL.cachesDirectory.appending(path: "watch-chats.json")
  private var snapshot: Snapshot? = PhoneLink.cachedSnapshot()
  private var refreshID = 0
  /// Each opened thread's last messages and when they landed, kept on disk so a thread opens on what it showed before
  /// (story 1718); its problem when the last read didn't land.
  private(set) var thread: [String: WatchThreadView] = PhoneLink.cachedThreads()
  /// The screens open over Chats; the last is the one showing.
  var path: [WatchScreen] = []
  private var openIDs: [String: Int] = [:]
  private static let threadsCache = URL.cachesDirectory.appending(path: "watch-threads.json")
  /// The replies made here, in memory only (stories 1719, 1725–1728).
  private(set) var outbox = WatchOutbox()
  /// The way that last served a read; nil until one has.
  private var lastRead: WatchPath?
  /// The open asks, kept when a read fails, and why it did (story 1729).
  private(set) var asks: [WatchAsk] = []
  private(set) var asksProblem: String?
  private(set) var asksLoaded = false
  /// Each ask screen opened (stories 1720, 1722, 1730–1734, 1741).
  private(set) var askScreens: [String: WatchAskScreen] = [:]
  /// The ask a tapped "New decision" alert names, opened on top of the chats (story 1722).
  var linkedAsk: String?
  private let log = Logger(subsystem: "com.idvorkin.grabbernative.watchkitapp", category: "route")

  override init() {
    super.init()
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func refresh() async {
    refreshID += 1
    let id = refreshID
    loading = true
    let routed = await send(.threads)
    guard id == refreshID else { return }
    loading = false
    guard !Task.isCancelled else { return }
    switch routed.reply {
    case .threads(let rows):
      let fresh = Snapshot(threads: rows, updatedAt: Date())
      snapshot = fresh
      problem = nil
      if let data = try? JSONEncoder().encode(fresh) {
        try? data.write(to: Self.cache, options: [.atomic, .completeFileProtection])
      }
    case .failed(let reason):
      problem = reason
    case .unavailable:
      problem = routed.line
    case .messages, .delivery, .asks, .ask, .answered:
      problem = "The iPhone answered the wrong question"
    }
  }

  /// Read one thread's last messages; the last good copy stays when it can't (stories 1718, 1738).
  func open(_ key: String) async {
    await read(key)
    // A reply waiting on the iPhone is asked after again; the same id posts nothing twice (story 1726).
    for waiting in outbox.waiting(in: key) { await deliver(waiting) }
  }

  /// Only a thread's latest read changes it.
  private func read(_ key: String) async {
    let startedAt = Date()
    let id = openIDs[key, default: 0] + 1
    openIDs[key] = id
    thread[key, default: WatchThreadView()].loading = true
    let routed = await send(.thread(key: key))
    guard id == openIDs[key] else { return }
    var view = thread[key] ?? WatchThreadView()
    switch routed.reply {
    case .messages(_, let rows):
      view = WatchThreadView(messages: rows, updatedAt: Date())
      outbox.landed(rows, in: key, startedAt: startedAt)
    case .failed(let reason):
      view.problem = reason
    case .unavailable:
      view.problem = routed.line
    case .threads, .delivery, .asks, .ask, .answered:
      view.problem = "The iPhone answered the wrong question"
    }
    view.loading = false
    thread[key] = view
    if case .messages = routed.reply { saveThreads() }
  }

  private func saveThreads() {
    guard let data = try? JSONEncoder().encode(thread) else { return }
    try? data.write(to: Self.threadsCache, options: [.atomic, .completeFileProtection])
  }

  // MARK: Decisions

  func loadAsks() async {
    let routed = await send(.asks)
    switch routed.reply {
    case .asks(let rows):
      asks = rows
      asksProblem = nil
      asksLoaded = true
    case .failed(let why): asksProblem = why
    case .unavailable: asksProblem = routed.line
    default: asksProblem = "The iPhone answered the wrong question"
    }
  }

  /// One ask by id: from a tapped alert, a *Retry*, or after an answer couldn't be confirmed (stories 1722, 1733,
  /// 1734, 1741). `note` stays over whatever the read finds.
  func loadAsk(_ id: String, note: String? = nil) async {
    var screen = askScreens[id] ?? WatchAskScreen(ask: asks.first { $0.id == id })
    screen.loading = true
    screen.note = note
    askScreens[id] = screen
    let routed = await send(.ask(id: id))
    switch routed.reply {
    case .ask(_, .open(let ask)):
      screen.ask = ask
      screen.finished = false
      screen.problem = nil
    case .ask(_, .finished(let recorded)):
      screen.finished = true
      screen.recorded = recorded
      screen.problem = nil
      asks.removeAll { $0.id == id }
    case .failed(let why): screen.problem = why
    case .unavailable: screen.problem = routed.line
    default: screen.problem = "The iPhone answered the wrong question"
    }
    screen.loading = false
    askScreens[id] = screen
  }

  /// One tap answers; nothing waits to be sent later (spec *Decisions*).
  func answer(_ ask: WatchAsk, with option: WatchOption) async {
    var screen = askScreens[ask.id] ?? WatchAskScreen(ask: ask)
    guard !screen.sending else { return }
    screen.sending = true
    screen.note = nil
    screen.problem = nil
    askScreens[ask.id] = screen
    let routed = await send(.answer(ask: ask.id, option: option.key, updatedAt: ask.updatedAt))
    screen.sending = false
    switch routed.reply {
    case .answered(_, .done):
      screen.finished = true
      screen.recorded = option.label
      asks.removeAll { $0.id == ask.id }
    case .answered(_, .alreadyAnswered):
      screen.finished = true
      screen.note = WatchAnswer.alreadyAnsweredLine
      asks.removeAll { $0.id == ask.id }
    case .answered(_, .changed(let fresh)):
      screen.note = WatchAnswer.changedLine
      if let fresh {
        screen.ask = fresh
        if let at = asks.firstIndex(where: { $0.id == ask.id }) { asks[at] = fresh }
      } else {
        askScreens[ask.id] = screen
        return await loadAsk(ask.id, note: WatchAnswer.changedLine)
      }
    case .answered(_, .refused(let why)): screen.problem = why
    case .answered(_, .unconfirmed):
      askScreens[ask.id] = screen
      return await loadAsk(ask.id, note: WatchAnswer.unconfirmedLine)
    case .failed(let why): screen.problem = why
    case .unavailable: screen.problem = (routed.line ?? "Can't reach your iPhone") + " — not sent"
    default: screen.problem = "The iPhone answered the wrong question"
    }
    askScreens[ask.id] = screen
  }

  /// A thread's replies still to show under its messages.
  func pending(in key: String) -> [WatchOutgoing] { outbox.pending(in: key) }

  /// Send a reply: it shows at once as sending (story 1719).
  func reply(_ text: String, to key: String) async {
    guard let reply = outbox.add(text, to: key) else { return }
    await deliver(reply)
  }

  /// *Retry* on a reply that couldn't send, under its same id (story 1728).
  func retry(_ id: String) async {
    guard let reply = outbox.retry(id) else { return }
    await deliver(reply)
  }

  private func deliver(_ reply: WatchOutgoing) async {
    let routed = await send(.reply(thread: reply.thread, id: reply.id, text: reply.text))
    outbox.apply(routed, to: reply.id)
    if case .delivery(_, .sent) = routed.reply { await read(reply.thread) }
  }

  private static func cachedThreads() -> [String: WatchThreadView] {
    guard let data = try? Data(contentsOf: threadsCache) else { return [:] }
    return (try? JSONDecoder().decode([String: WatchThreadView].self, from: data)) ?? [:]
  }

  /// The iPhone is back: the list and the thread showing catch up by themselves (story 1735).
  private func catchUp() {
    Task { await refresh() }
    switch path.last {
    case .thread(let shown): Task { await open(shown.key) }
    case .decisions: Task { await loadAsks() }
    case .ask(let id): Task { await loadAsk(id) }
    case nil: Task { await loadAsks() }
    }
  }

  /// One request, by whichever way answers; never throws.
  private func send(_ request: WatchRequest) async -> WatchRouted {
    let route = WatchRoute(relay: RelayTransport(), direct: nil)
    let routed: WatchRouted
    if case .answer = request {
      routed = await route.answer(request, lastRead: lastRead)
    } else {
      routed = await route.send(request)
    }
    let ok: Bool = {
      switch routed.reply {
      case .failed, .unavailable: false
      case .threads, .messages, .delivery, .asks, .ask, .answered: true
      }
    }()
    // The way that last served a read is where an answer starts (plan: an answer's own rule).
    switch routed.reply {
    case .threads, .messages, .asks, .ask: lastRead = routed.path
    default: break
    }
    let tried = routed.tried.map(\.rawValue).joined(separator: ",")
    let missed = routed.misses.map { "\($0.key.rawValue)=\($0.value.rawValue)" }.sorted().joined(separator: ",")
    log.info(
      "request \(request.kind, privacy: .public) path \(routed.path.rawValue, privacy: .public) tried \(tried, privacy: .public) missed \(missed, privacy: .public) ok \(ok)"
    )
    return routed
  }

  private static func cachedSnapshot() -> Snapshot? {
    guard let data = try? Data(contentsOf: cache) else { return nil }
    return try? JSONDecoder().decode(Snapshot.self, from: data)
  }
}

extension PhoneLink: WCSessionDelegate {
  nonisolated func session(
    _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
  ) {
    guard state == .activated else { return }
    Task { @MainActor in self.catchUp() }
  }

  nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
    guard session.isReachable else { return }
    Task { @MainActor in self.catchUp() }
  }
}

/// What a thread screen shows: its last messages, when they landed, and why the last read didn't.
struct WatchThreadView: Codable, Equatable {
  var messages: [WatchMessage] = []
  var updatedAt: Date?
  var problem: String?
  var loading = false

  private enum CodingKeys: String, CodingKey { case messages, updatedAt }
}

/// What an ask's screen shows: the ask, or that it's finished (with the recorded answer when known); a line about the
/// last tap; why the last read or tap failed.
struct WatchAskScreen: Equatable {
  var ask: WatchAsk?
  var finished = false
  var recorded: String?
  var note: String?
  var problem: String?
  var loading = false
  var sending = false
}
