//  #1599, stories 1717, 1721 and 1737: the watch's link to the Cockpit. Every request goes through `WatchRoute`,
//  using the phone until a direct endpoint exists; the last good answer is kept so the wrist still shows what it
//  had and says why. Each request logs its path, never content.

import Foundation
import Observation
import WatchConnectivity
import WatchRelayKit
import WidgetKit
import os

@MainActor
@Observable
final class PhoneLink: NSObject {
  var threads: [WatchThread] { snapshot?.threads ?? [] }
  /// Why the last refresh didn't land, said under the list; nil after one that did.
  private(set) var problem: String?
  private(set) var loading = false

  private struct Snapshot: Codable {
    let threads: [WatchThread]
    let updatedAt: Date
  }

  private static let cache = URL.cachesDirectory.appending(path: "watch-chats.json")
  private var snapshot: Snapshot? = PhoneLink.cachedSnapshot()
  /// Every Chats read, so only the latest lands and asks after a waiting new chat (stories 1751, 2051).
  @ObservationIgnored private let chatsReads = WatchChatsReads()
  /// Each opened thread's last messages and when they landed, kept on disk so a thread opens on what it showed before
  /// (story 1718); its problem when the last read didn't land.
  private(set) var thread: [String: WatchThreadView] = PhoneLink.cachedThreads()
  /// The screens open over Chats; the last is the one showing.
  var path: [WatchScreen] = []
  private var openIDs: [String: Int] = [:]
  private var reading: [String: WatchReading] = [:]
  private static let seenRetryDelays: [Duration] = [.seconds(5), .seconds(15), .seconds(45)]
  private static let threadsCache = URL.cachesDirectory.appending(path: "watch-threads.json")
  /// The replies made here, in memory only (stories 1719, 1725–1728).
  private(set) var outbox = WatchOutbox()
  /// The way that last served a read; nil until one has.
  private var lastRead: WatchPath?
  /// The open asks and each ask screen opened (stories 1720, 1722, 1729–1734, 1741).
  private(set) var decisions = WatchAskBook()
  /// Story 1766: which decision the ask screen shows and since when, so a tap aimed at the one before it answers nothing.
  /// Not observed: no view draws from it.
  @ObservationIgnored private var taps = WatchTapGuard()
  /// The new chat started here, from the tap until its thread opens (story 1749); nil when none is under way.
  private(set) var newChat: WatchNewChat?
  /// The one open input, over whatever screen shows; nil when none is.
  var composing: WatchCompose?
  private var askingNewChat: String?
  /// The ask a tapped "New decision" alert names, opened on top of the chats (story 1722).
  var linkedAsk: String?
  /// The habit line at the bottom of Chats (stories 1799, 2039, 2040; PhoneLink+Habits.swift).
  var habits = PhoneLink.cachedHabits()
  private let log = Logger(subsystem: "com.idvorkin.grabbernative.watchkitapp", category: "route")

  override init() {
    super.init()
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  /// Read Chats again. Only the most recently started read can land and ask after a new chat waiting on the iPhone
  /// (stories 1751, 1752, 2051).
  func refresh() async {
    loading = true
    let countedAt = Date()
    await chatsReads.read(
      fetch: { await send(.threads) },
      land: { routed in
        loading = false
        guard !Task.isCancelled else { return false }
        landThreads(routed, countedAt: countedAt)
        return true
      },
      thenAsk: { if newChat?.isWaiting == true { await deliverNewChat() } })
  }

  private func landThreads(_ routed: WatchRouted, countedAt: Date) {
    switch routed.reply {
    case .threads(let rows):
      let fresh = Snapshot(threads: rows, updatedAt: Date())
      snapshot = fresh
      problem = nil
      // The face's unread count follows the watch's own read (story 1761), as the iPhone's badge counts.
      keep(WatchGlance(unreadIn: rows, countedAt: countedAt))
      if let data = try? JSONEncoder().encode(fresh) {
        try? data.write(to: Self.cache, options: [.atomic, .completeFileProtection])
      }
    case .failed(let reason):
      problem = reason
    case .unavailable:
      problem = routed.line
    case .messages, .delivery, .started, .asks, .ask, .answered, .seen, .habits:
      problem = "The iPhone answered the wrong question"
    }
  }

  /// Read one thread's last messages; the last good copy stays when it can't (stories 1718, 1738).
  func open(_ key: String) async {
    await read(key)
    // A reply waiting on the iPhone is asked after again; the same id posts nothing twice (story 1726).
    for waiting in outbox.waiting(in: key) { await deliver(waiting) }
    await markSeen(key)
  }

  /// Only a thread's latest read changes it.
  @discardableResult
  private func read(_ key: String) async -> Bool {
    let startedAt = Date()
    let id = openIDs[key, default: 0] + 1
    openIDs[key] = id
    thread[key, default: WatchThreadView()].loading = true
    let routed = await send(.thread(key: key))
    guard id == openIDs[key] else { return false }
    var view = thread[key] ?? WatchThreadView()
    var landed = false
    switch routed.reply {
    case .messages(let threadKey, let rows) where threadKey == key:
      view = WatchThreadView(messages: rows, updatedAt: Date(), fresh: true)
      outbox.landed(rows, in: key, startedAt: startedAt)
      landed = true
    case .failed(let reason):
      view.problem = reason
    case .unavailable:
      view.problem = routed.line
    case .threads, .messages, .delivery, .started, .asks, .ask, .answered, .seen, .habits:
      view.problem = "The iPhone answered the wrong question"
    }
    view.loading = false
    thread[key] = view
    if landed { saveThreads() }
    return landed
  }

  /// The end of this message was on screen while Igor looked (story 2027).
  func sawEnd(of message: WatchMessage, in key: String) async {
    guard let view = thread[key], view.fresh, message.canMarkSeen, view.messages.contains(message) else { return }
    reading[key, default: WatchReading()].sawEnd(of: message.id)
    await markSeen(key)
  }

  private func markSeen(_ key: String) async {
    var delays = Self.seenRetryDelays[...]
    while !Task.isCancelled, let view = thread[key], view.fresh, let mark = reading[key]?.next(view.messages) {
      let routed = await send(.seen(thread: key, upToID: mark))
      if routed.reply == .seen(thread: key, upToID: mark) {
        reading[key]?.sent(mark, ok: true)
        // Through refresh: the reload can overtake a refresh and ask after a waiting new chat (story 2051, bead 3hcl).
        await refresh()
        delays = Self.seenRetryDelays[...]
      } else {
        let reread = await readBeforeRetry(key, delays: &delays)
        reading[key]?.sent(mark, ok: false)
        guard reread else { return }
      }
    }
  }

  private func readBeforeRetry(_ key: String, delays: inout ArraySlice<Duration>) async -> Bool {
    while showsThread(key), let delay = delays.popFirst() {
      do { try await Task.sleep(for: delay) } catch { return false }
      guard showsThread(key) else { return false }
      let landed = await read(key)
      if landed { return showsThread(key) }
    }
    return false
  }

  private func showsThread(_ key: String) -> Bool {
    guard case .thread(let shown) = path.last else { return false }
    return shown.key == key
  }

  private func saveThreads() {
    guard let data = try? JSONEncoder().encode(thread) else { return }
    try? data.write(to: Self.threadsCache, options: [.atomic, .completeFileProtection])
  }

  // MARK: Decisions

  func loadAsks() async {
    let read = decisions.startList()
    let countedAt = Date()
    let routed = await send(.asks)
    decisions.landList(read, routed)
    // The face's count follows the watch's own read (story 1757).
    if case .asks(let rows) = routed.reply { keep(WatchGlance(asks: rows, countedAt: countedAt)) }
  }

  /// A count for the complications, kept unless a newer one is; the face redraws only when it changed.
  func keep(_ glance: WatchGlance) {
    guard WatchGlance.keep(glance, in: UserDefaults(suiteName: WatchGlance.appGroup)) else { return }
    WidgetCenter.shared.reloadTimelines(ofKind: glance.kind == .decisions ? "watch-decisions" : "watch-unread")
    if glance.kind == .decisions { WidgetCenter.shared.reloadTimelines(ofKind: "watch-top-decision") }
    log.info("glance \(glance.kind.rawValue, privacy: .public) \(glance.count)")
  }

  /// A tapped complication: its screen, directly (stories 1755, 1756, 2002).
  func open(_ link: WatchLink) {
    switch link {
    case .chats:
      land(on: [])
      Task { await refresh() }
    case .decisions:
      land(on: [.decisions])
      Task { await loadAsks() }
    case .newChat:
      land(on: [])
      openNewChat()
    }
  }

  /// Straight to a screen: an open input closes, so nothing covers it.
  func land(on screens: [WatchScreen]) {
    composing = nil
    path = screens
  }

  /// The new-chat input, unless another chat would be lost (story 1753).
  func openNewChat() {
    guard newChat?.blocksAnother != true else { return }
    composing = .newChat
  }

  /// An ask's screen opened, from the list or a tapped alert: read afresh every time (stories 1722, 1733, 1734).
  func openAsk(_ id: String) async {
    decisions.visit(id)
    await loadAsk(id)
  }

  /// One ask read by id; what the last tap came to stays over whatever the read finds (story 1741).
  func loadAsk(_ id: String) async {
    let read = decisions.startRead(id)
    let routed = await send(.ask(id: id))
    decisions.landRead(id, read, routed)
  }

  /// The ask screen shows this ask's options (story 1766).
  func shown(_ id: String) { taps.shown(id, at: .now) }

  /// Whether a tap on this ask's option, now, may answer it: not in the moment after a different decision appeared
  /// (story 1766). An ignored tap is logged so a report can show it.
  func acceptsTap(on id: String) -> Bool {
    guard taps.accepts(id, at: .now) else {
      log.info("ask tap too soon \(id, privacy: .public)")
      return false
    }
    return true
  }

  /// One tap answers; nothing waits to be sent later (spec *Decisions*).
  func answer(_ ask: WatchAsk, with option: WatchOption) async {
    await tap(ask.id, .answer(ask: ask.id, option: option.key, updatedAt: ask.updatedAt)) {
      $0.landAnswer(ask.id, with: option, $1)
    }
  }

  /// One tap on an ask, an answer or a snooze (bead context-grabber-85wi): sent once, never queued; what may have gone
  /// is read again, never resent, and the list is read after.
  func tap(_ id: String, _ request: WatchRequest, land: (inout WatchAskBook, WatchRouted) -> Bool) async {
    guard decisions.startAnswer(id) else { return }
    let routed = await send(request)
    if land(&decisions, routed) { await loadAsk(id) }
    await loadAsks()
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

  // MARK: A new chat

  /// *New chat*: the dictated first message starts a thread, which opens once the Cockpit has made it (story 1749).
  /// Never over a chat only the watch holds (story 1753).
  func startChat(_ text: String) async {
    guard newChat?.blocksAnother != true, let chat = WatchNewChat(text) else { return }
    newChat = chat
    await deliverNewChat()
  }

  /// *Retry* on a new chat that couldn't send, under its same id: one thread at most (story 1750).
  func retryNewChat() async {
    guard newChat?.retry() == true else { return }
    await deliverNewChat()
  }

  private func deliverNewChat() async {
    guard let chat = newChat, askingNewChat != chat.id else { return }
    askingNewChat = chat.id
    let routed = await send(chat.request)
    if askingNewChat == chat.id { askingNewChat = nil }
    guard newChat?.id == chat.id else { return }
    newChat?.apply(routed)
    switch newChat?.state {
    case .landed(let key):
      await refresh()
      guard newChat?.id == chat.id else { return }
      newChat = nil
      // Only from Chats itself: another screen, or another chat being made, stays as it is (story 1754).
      guard path.isEmpty, composing == nil, linkedAsk == nil else { return }
      let row =
        threads.first { $0.key == key }
        ?? WatchThread(
          key: key, title: WatchRelay.clip(chat.text, to: 40), speaker: "You", lastAt: Date(), unread: false,
          done: false)
      path = [.thread(row)]
    case .unknown:
      await refresh()
    default:
      break
    }
  }

  private static func cachedThreads() -> [String: WatchThreadView] {
    guard let data = try? Data(contentsOf: threadsCache) else { return [:] }
    return (try? JSONDecoder().decode([String: WatchThreadView].self, from: data)) ?? [:]
  }

  /// The iPhone is back: the list and the thread showing catch up by themselves (story 1735), and the habit line.
  private func catchUp() {
    Task { await refresh() }
    Task { await loadHabits() }
    switch path.last {
    case .thread(let shown): Task { await open(shown.key) }
    case .decisions: Task { await loadAsks() }
    case .ask(let id): Task { await loadAsk(id) }
    case nil: Task { await loadAsks() }
    }
  }

  /// One request, by whichever way answers; never throws.
  func send(_ request: WatchRequest) async -> WatchRouted {
    let route = WatchRoute(relay: RelayTransport(), direct: nil)
    let routed: WatchRouted
    if request.tappedAsk != nil {
      routed = await route.answer(request, lastRead: lastRead)
    } else {
      routed = await route.send(request)
    }
    let ok: Bool = {
      switch routed.reply {
      case .failed, .unavailable: false
      case .threads, .messages, .delivery, .started, .asks, .ask, .answered, .seen, .habits: true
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
    guard session.isReachable else {
      Task { @MainActor in self.habitsOutOfReach() }
      return
    }
    Task { @MainActor in self.catchUp() }
  }

  /// The iPhone's push when its counts changed (stories 1757, 2000), as complication user info or plain user info.
  nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    let glances = WatchGlance.glances(from: userInfo)
    guard !glances.isEmpty else { return }
    Task { @MainActor in glances.forEach(self.keep) }
  }
}

/// What a thread screen shows: its last messages, when they landed, and why the last read didn't.
struct WatchThreadView: Codable, Equatable {
  var messages: [WatchMessage] = []
  var updatedAt: Date?
  var problem: String?
  var loading = false
  var fresh = false

  private enum CodingKeys: String, CodingKey { case messages, updatedAt }
}
