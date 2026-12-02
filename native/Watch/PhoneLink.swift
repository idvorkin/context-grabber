//  #1599, stories 1717, 1721 and 1737: the watch's link to the Cockpit. Every request goes through `WatchRoute`,
//  using the phone in slice 1; the last good answer is kept so the wrist still shows what it had and says why.
//  Each request logs its path, never content.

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
  /// The screens open over Chats; its last thread is the one showing.
  var path: [WatchThread] = []
  private var openIDs: [String: Int] = [:]
  private static let threadsCache = URL.cachesDirectory.appending(path: "watch-threads.json")
  /// The replies made here, in memory only (stories 1719, 1725–1728).
  private(set) var outbox = WatchOutbox()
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
    case .messages, .delivery:
      problem = "The iPhone answered the wrong question"
    }
  }

  /// Read one thread's last messages; the last good copy stays when it can't (stories 1718, 1738).
  func open(_ key: String) async {
    let id = openIDs[key, default: 0] + 1
    openIDs[key] = id
    thread[key, default: WatchThreadView()].loading = true
    let routed = await send(.thread(key: key))
    guard id == openIDs[key] else { return }
    var view = thread[key] ?? WatchThreadView()
    switch routed.reply {
    case .messages(_, let rows):
      view = WatchThreadView(messages: rows, updatedAt: Date())
    case .failed(let reason):
      view.problem = reason
    case .unavailable:
      view.problem = routed.line
    case .threads, .delivery:
      view.problem = "The iPhone answered the wrong question"
    }
    view.loading = false
    thread[key] = view
    if case .messages = routed.reply { saveThreads() }
    // A reply waiting on the iPhone is asked after again; the same id posts nothing twice (story 1726).
    for waiting in outbox.waiting(in: key) { await deliver(waiting) }
  }

  private func saveThreads() {
    guard let data = try? JSONEncoder().encode(thread) else { return }
    try? data.write(to: Self.threadsCache, options: [.atomic, .completeFileProtection])
  }

  /// A thread's replies still to show under its messages.
  func pending(in key: String) -> [WatchOutgoing] { outbox.pending(in: key, readAt: thread[key]?.updatedAt) }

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
    if case .delivery(_, .sent) = routed.reply { await reread(reply.thread) }
  }

  /// After a sent reply, the thread read again so the reply shows as a message (it leaves the pending rows once a
  /// read lands after it).
  private func reread(_ key: String) async {
    let routed = await send(.thread(key: key))
    guard case .messages(_, let rows) = routed.reply else { return }
    thread[key] = WatchThreadView(messages: rows, updatedAt: Date())
    saveThreads()
  }

  private static func cachedThreads() -> [String: WatchThreadView] {
    guard let data = try? Data(contentsOf: threadsCache) else { return [:] }
    return (try? JSONDecoder().decode([String: WatchThreadView].self, from: data)) ?? [:]
  }

  /// The iPhone is back: the list and the thread showing catch up by themselves (story 1735).
  private func catchUp() {
    Task { await refresh() }
    if let key = path.last?.key { Task { await open(key) } }
  }

  /// One request, by whichever way answers; never throws.
  private func send(_ request: WatchRequest) async -> WatchRouted {
    let route = WatchRoute(relay: RelayTransport(), direct: nil)
    let routed = await route.send(request)
    let ok: Bool = {
      switch routed.reply {
      case .failed, .unavailable: false
      case .threads, .messages, .delivery: true
      }
    }()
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
