//  Chat with Larry (spec 2026-10-25-native-chat-design.md, plan 2026-10-25-native-chat-plan.md): the Cockpit's chat
//  threads read here, one thread polled while it is on screen, and Larry's replies noticed in the background. What
//  Igor writes goes through the Inbox's store and sender (`InboxModel`), so it works offline and lands once.

import BackgroundTasks
import BugKit
import Combine
import ContextCore
import Foundation
import SwiftUI
import UserNotifications

@MainActor
@Observable
final class ChatModel {
  /// Settable for the archive (`ChatArchiver`), which moves a row at once and puts it back on a refusal.
  var threads: [ChatSummary] = [] {
    willSet { threadsSubject.send(newValue) }
  }
  /// The list's rows as they change, before each change lands, as `@Published` sent them: the widget's, the watch's
  /// and the windows' names follow it.
  var threadsPublisher: AnyPublisher<[ChatSummary], Never> { threadsSubject.eraseToAnyPublisher() }
  @ObservationIgnored private let threadsSubject = CurrentValueSubject<[ChatSummary], Never>([])
  /// Each thread's messages, from its last read. Read through `messages`, which also redraws when the Cockpit's site
  /// names change, since a bubble's chips read them.
  private var threadMessages: [String: [ChatMessage]] = [:]
  var messages: [String: [ChatMessage]] {
    _ = siteNamesRevision
    return threadMessages
  }
  /// Story 1135: bumped when a new list of site names arrives, so every chip redraws.
  private var siteNamesRevision = 0
  /// What the list and each thread show when the Cockpit can't be read, in ContextCore with its host tests.
  @ObservationIgnored private var problems = ChatReadProblems()
  /// What the views read of `problems`: they redraw when it changes (`changeProblems`).
  private var problemsShown = ChatReadProblems().shown
  /// Why the list could not be read; nil once it has been.
  var listProblem: String? { _ = problemsShown; return problems.listProblem }
  var threadProblem: [String: String] { _ = problemsShown; return problems.threadProblem }
  /// Whether the list's problem, and each thread's, came from an outage (or the device offline): it files nothing.
  var listQuiet: Bool { _ = problemsShown; return problems.listQuiet }
  var threadQuiet: Set<String> { _ = problemsShown; return problems.threadQuiet }
  /// Bead context-grabber-ght3: Chat's screens as state, so a widget tap can close them; their rules are in
  /// ContextCore with its host tests (`ChatScreens`).
  @ObservationIgnored private var screens = ChatScreens()
  /// What the views read of `screens`: they redraw when it changes, not for the bookkeeping beside it.
  private var screensShown = ChatScreens().shown
  /// The thread on screen, polled while it is; the app's window names follow it (`openThreadPublisher`).
  private(set) var openThread: String? {
    willSet { openThreadSubject.send(newValue) }
  }
  var openThreadPublisher: AnyPublisher<String?, Never> { openThreadSubject.eraseToAnyPublisher() }
  @ObservationIgnored private let openThreadSubject = CurrentValueSubject<String?, Never>(nil)
  /// A thread a link asked for (a notification's tap): pushed over the list when it opens.
  var linkThread: String? {
    get { _ = screensShown; return screens.linkThread }
    set { changeScreens { $0.linkThread = newValue } }
  }
  /// Story 1714: the ask whose card a "New decision" alert or its link opened, shown first, with nothing before it.
  var linkAsk: String? {
    get { _ = screensShown; return screens.linkAsk }
    set { changeScreens { $0.linkAsk = newValue } }
  }
  /// The ask whose card is on screen now: nil while a chat opened from it covers it.
  var askOnScreen: String? { askScreen.isUp ? linkAsk : nil }
  @ObservationIgnored var askScreen = ScreenOwner()
  /// Story 1784: Decisions, opened by its link, with nothing before it.
  var linkDecisions: Bool {
    get { _ = screensShown; return screens.linkDecisions }
    set { changeScreens { $0.linkDecisions = newValue } }
  }
  /// The list's *Earlier shares*, pushed over it.
  var earlierSharesOpen: Bool {
    get { _ = screensShown; return screens.earlierSharesOpen }
    set { changeScreens { $0.earlierSharesOpen = newValue } }
  }
  /// A decision's chat, from Decisions (its card's *Open chat*, or a search hit).
  var decisionsChat: ChatOpened? {
    get { _ = screensShown; return screens.decisionsChat }
    set { changeScreens { $0.decisionsChat = newValue } }
  }
  /// A decision card's chat (*Open chat*), and its *Decisions*, from the card a link or an alert opened.
  var askChat: ChatOpened? {
    get { _ = screensShown; return screens.askChat }
    set { changeScreens { $0.askChat = newValue } }
  }
  var askDecisions: Bool {
    get { _ = screensShown; return screens.askDecisions }
    set { changeScreens { $0.askDecisions = newValue } }
  }
  /// Decisions is on screen, however it was opened.
  @ObservationIgnored var decisionsScreen = ScreenOwner()
  /// The new chat on screen: not up while something covers it.
  @ObservationIgnored private(set) var newChatOnScreen = ScreenOwner()
  func showsInChat(_ thread: String) -> Bool {
    _ = screensShown
    return screens.showsInChat(thread)
  }
  /// The list is in front: one a link opened a screen over can still say it is on screen.
  var listInFront: Bool {
    _ = screensShown
    return screens.listInFront(listOnScreen: listOnScreen)
  }
  /// The + (#536): a new, empty thread is on screen, its first Send starts it.
  var newChatOpen: Bool {
    get { _ = screensShown; return screens.newChatOpen }
    set { changeScreens { $0.newChatOpen = newValue } }
  }
  /// Which new chat is on screen: a fresh one replaces, in place, one whose first message has gone (#1578).
  var newChatID: Int {
    _ = screensShown
    return screens.newChatID
  }
  /// Story 579: the new chat is Chat's first screen (the home screen's +), with no list under it.
  var newChatAtRoot: Bool {
    _ = screensShown
    return screens.newChatAtRoot
  }
  /// Chat opened some other way, or gone from the screen: the list is its first screen again.
  func leaveNewChatRoot() {
    changeScreens { $0.leaveNewChatRoot() }
  }

  /// Every change to the screens goes through here: the views are told only when what they read changed, as each
  /// screen's own published flag told them before (`ChatScreens.shown`).
  @discardableResult
  private func changeScreens<T>(_ body: (inout ChatScreens) -> T) -> T {
    var next = screens
    let result = body(&next)
    screens = next
    if next.shown != screensShown { screensShown = next.shown }
    return result
  }

  /// The same for the problems (`ChatReadProblems.shown`).
  private func changeProblems<T>(_ body: (inout ChatReadProblems) -> T) -> T {
    var next = problems
    let result = body(&next)
    problems = next
    if next.shown != problemsShown { problemsShown = next.shown }
    return result
  }

  /// The same for the threads' links (`ChatThreadLinks.shown`).
  private func changeLinks(_ body: (inout ChatThreadLinks) -> Void) {
    var next = threadLinks
    body(&next)
    threadLinks = next
    if next.shown != linksShown { linksShown = next.shown }
  }
  @ObservationIgnored private var newChatVoice = ChatNewChatVoice()
  /// The last archive from the list, offered back for five seconds (#589); the archive sets it.
  var undoArchive: [ChatSummary] = []
  /// Why the last archive or unarchive didn't take; the archive sets it.
  var archiveProblem: String?
  /// Archiving's rules (#589, #599), in ContextCore with its host tests: this model only holds what it changes.
  @ObservationIgnored private lazy var archiver = ChatArchiver(
    list: self, cockpit: cockpit,
    transport: { request in
      let (data, response) = try await CockpitHTTP.data(for: request)
      return (data, (response as? HTTPURLResponse)?.statusCode)
    })
  /// Story 1709: thread actions the Cockpit described as `post`, waiting until it takes them, kept across launches
  /// in the settings table. In ContextCore with its host tests.
  @ObservationIgnored private lazy var actions = ChatActionQueue(
    pending: database.setting(Self.pendingActionsKey)
      .flatMap { try? JSONDecoder().decode([ChatPendingAction].self, from: Data($0.utf8)) } ?? [],
    cockpit: cockpit,
    transport: { request in
      let (data, response) = try await CockpitHTTP.data(for: request)
      return (data, (response as? HTTPURLResponse)?.statusCode)
    },
    save: { [weak self] pending in
      guard let data = try? JSONEncoder().encode(pending) else { return }
      self?.database.setSetting(Self.pendingActionsKey, String(decoding: data, as: UTF8.self))
    },
    log: { [weak self] fields in self?.log.event("chat", fields) })
  private static let pendingActionsKey = "chat_pending_actions"
  /// What waits on each thread, for its row's *Not sent yet*.
  private(set) var waitingActions: [String: [ChatPendingAction]] = [:]
  /// Story 1709: an action the Cockpit didn't do because a newer message came, as a quiet note on its row.
  private(set) var actionNotes: [String: String] = [:]
  /// Story 1709: the last action the Cockpit refused (404, 409), with its reason, for a copyable error.
  var actionProblem: ChatActionQueue.Answered?
  /// The list is on screen: only then do its replies count as shown, as it opens and at each refresh (local review).
  var listOnScreen: Bool { listScreen.isUp }
  @ObservationIgnored var listScreen = ScreenOwner() {
    didSet {
      if listScreen.isUp, !oldValue.isUp, !threads.isEmpty { recordShown(threads) }
    }
  }
  /// Story 1136: while the list shows an outage's problem on screen, it reads again this often.
  static let listRetrySeconds = 15.0
  @ObservationIgnored private var listRetry: Task<Void, Never>?
  /// #603, set by the app: why a board can't be opened (nil when it can), given the board and where it was asked from.
  @ObservationIgnored var findBoard: @MainActor (String, String) async -> BugProblem? = { _, _ in nil }
  /// #603, set by the app: leaves the thread for that board.
  @ObservationIgnored var openBoard: @MainActor (String) -> Void = { _ in }
  /// Story 569 (#1454), set by the app: a web ink board's page in the browser, given where it was opened from, and the
  /// problem when it can't open. The app can't draw one, so it is never looked for among the app's boards.
  @ObservationIgnored var openWebBoard: @MainActor (WebInkBoard, String) async -> BugProblem? = { _, _ in nil }
  /// Bead context-grabber-dbku, set by the app: the board's own screen, slid in over a thread, told which thread it was
  /// jumped from and the boards set aside under it; nil when the board isn't here.
  @ObservationIgnored var boardScreen:
    @MainActor (_ board: String, _ fromThread: String?, _ under: BoardsUnder) -> AnyView? = {
      _, _, _ in nil
    }
  /// Bead context-grabber-dbku, story 1208, set by the app: the board is already open on this device (its own window,
  /// the whiteboard behind), so a jump brings that one forward instead of opening a second copy.
  @ObservationIgnored var boardOpenElsewhere: @MainActor (String) -> Bool = { _ in false }
  /// The list or a thread has left the screen: when Chat is closing, a link waiting for it goes on (bead
  /// context-grabber-mzdf). It also leaves when a thread is pushed over it, which the stack tells apart.
  @ObservationIgnored var viewGone: @MainActor () -> Void = {}
  /// Links in a thread (#736): the folds, remembered across launches, and each thread's links from its last read,
  /// in ContextCore with its host tests.
  @ObservationIgnored private var threadLinks: ChatThreadLinks
  /// What the views read of `threadLinks` (`changeLinks`).
  private var linksShown: ChatThreadLinks.Shown
  /// Threads whose strip of links Igor folded away.
  var foldedLinks: Set<String> {
    _ = linksShown
    return threadLinks.folded
  }
  /// Each thread's links: the open thread's strip and a wide list's rows.
  var rowLinks: [String: [ChatLink]] {
    _ = linksShown
    return threadLinks.links
  }
  /// Bead context-grabber-exg6: the list's reads, and each thread's, in order; only the newest finished one shows.
  private var listOrder = ChatReadClock()
  /// When `threads` was last read whole; nil before any read, so an empty list then is no count (story 1793).
  var listCountedAt: Date? { listOrder.readAt }
  @ObservationIgnored private var threadOrder: [String: ChatReadOrder] = [:]
  /// "Chats load slow" (2026-11-25, cockpit story 346): each thread's cursor, ETag and raw rows, so a poll asks only
  /// for what changed; the list's ETag and its last rows, so an unchanged list is a 304.
  @ObservationIgnored private var threadPolls: [String: ChatThreadPoll] = [:]

  /// Story 1798: the chips an open thread's header shows, the same as its row: what the thread's last read gave, else
  /// what the list's row has (a thread not read yet this launch).
  func headerChips(_ key: String) -> [ChatThreadChip] {
    threadPolls[key]?.chips ?? threads.first { $0.key == key }?.chips ?? []
  }
  @ObservationIgnored private var listCache = ChatListCache()
  /// Polls answered "no change" since the thread opened, and the bytes all its reads brought: logged when it closes.
  @ObservationIgnored private var polls = ChatPollTally()

  static let backgroundTask = "com.idvorkin.grabbernative.chat"
  static let notifiedKey = "chat_notified"
  static let askedKey = "chat_asked_notifications"
  static let foldedLinksKey = ChatThreadLinks.settingKey
  /// Larry's *Looks done* proposals turned down on this phone (#1098), remembered across launches.
  @ObservationIgnored private var declined = ChatLooksDoneDeclined()
  /// How often an open thread is read again.
  static let pollSeconds = 4.0
  /// How soon iOS may run the next background check (it decides when).
  static let backgroundInterval: TimeInterval = 15 * 60

  let inbox: InboxModel
  /// Larry's open asks as decision cards (#878).
  let decisions: ChatDecisionsModel
  private let log: SessionLog
  private let database: AppDatabase
  let cockpit: String
  @ObservationIgnored private var poll: Task<Void, Never>?
  /// #809: which of each open thread's reads log an `outbox_thread` line.
  @ObservationIgnored private var outboxLogged: [String: ChatOutboxLook.ThreadLog] = [:]

  init(inbox: InboxModel, log: SessionLog, database: AppDatabase, cockpit: String) {
    self.inbox = inbox
    self.log = log
    self.database = database
    self.cockpit = cockpit
    decisions = ChatDecisionsModel(log: log, inbox: inbox, cockpit: cockpit)
    threadLinks = ChatThreadLinks(saved: database.setting(Self.foldedLinksKey))
    linksShown = threadLinks.shown
    inbox.didAdd = { [weak self] in self?.askForNotificationsOnce() }
    decisions.readThread = { [weak self] key in await self?.readAgain(key) }
    declined = .restored(database.setting(ChatLooksDoneDeclined.settingKey))
    restoreSiteNames()
  }

  // MARK: Turning down Larry's proposals (#1098)

  /// A swipe's *Not done*, or a Review's unticked proposals on *Archive (N)*: the mark goes at once and stays gone
  /// until the Cockpit drops that proposal.
  func declineLooksDone(_ keys: [String], from: String) {
    let new = declined.decline(keys)
    guard !new.isEmpty else { return }
    saveDeclined()
    threads = declined.masked(threads)
    for key in new { log.event("chat", ["action": "looks_done_declined", "thread": key, "from": from]) }
  }

  /// A list the Cockpit answered, with what this phone turned down taken off it.
  private func shown(_ rows: [ChatSummary]) -> [ChatSummary] {
    let before = declined
    let shown = declined.fresh(rows)
    if declined != before {
      saveDeclined()
      log.event("chat", ["action": "looks_done_forgotten", "threads": before.keys.subtracting(declined.keys).count])
    }
    return shown
  }

  private func saveDeclined() { database.setSetting(ChatLooksDoneDeclined.settingKey, declined.saved) }

  // MARK: Links in a thread (#736)

  func setLinksFolded(_ key: String, _ folded: Bool) {
    changeLinks { $0.setFolded(key, folded) }
    if let saved = threadLinks.saved { database.setSetting(Self.foldedLinksKey, saved) }
    log.event("chat", ["action": "links_folded", "thread": key, "folded": folded])
  }

  /// Where a chip was tapped: the strip, All links, or the list. Never the link itself.
  func logLinkOpened(_ link: ChatLink, thread: String, from place: String) {
    log.event("chat", ["action": "link_opened", "thread": thread, "from": place, "kind": link.kind.logName])
  }

  /// A wide list's row reads its thread's links once per new activity; a failure only logs, the row shows none.
  func readRowLinks(_ thread: ChatSummary) async {
    guard threadLinks.rowNeedsRead(thread), !inbox.offline, cockpit != ChatCockpit.nowhere
    else { return }
    do {
      let request = try ChatWire.threadRequest(thread.key, cockpit: cockpit)
      let (data, response) = try await CockpitHTTP.data(for: request)
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard status == 200, let rows = ChatWire.messages(data) else {
        return rowLinksFailed(thread, "HTTP \(status)")
      }
      changeLinks { $0.rowRead(thread, rows) }
    } catch is CancellationError {
    } catch let error as URLError where error.code == .cancelled {
    } catch {
      rowLinksFailed(thread, error.localizedDescription)
    }
  }

  /// Logged once per thread and activity; the next activity tries again. A read the row cancelled is tried again.
  private func rowLinksFailed(_ thread: ChatSummary, _ why: String) {
    changeLinks { $0.rowFailed(thread) }
    log.event("chat", ["action": "links_read_failed", "thread": thread.key, "reason": why])
  }

  // MARK: A pull request's state on its chip (#736, option C)

  /// What the Cockpit last said of each PR ref; a chip whose ref is missing shows its number alone.
  private(set) var prStates: [String: ChatLink.PullRequestState] = [:]
  /// The states and whether checks are failing, in ContextCore with its host tests: a Cockpit that stays down is logged
  /// once.
  @ObservationIgnored private var prWatch = ChatPRWatch()

  /// The links as their chips read, with the states known so far.
  func withStates(_ links: [ChatLink]) -> [ChatLink] { ChatPRStates.applied(prStates, to: links) }

  /// Asks the Cockpit for these PRs' states until cancelled: the open thread's and a wide list's `.task`.
  /// ponytail: polls every 30 s (5 s while a ref is pending); /pr-states/stream (SSE, snapshot then deltas, resumed by
  /// Last-Event-ID, ends after 10 min) would flip a chip at once — the upgrade if half a minute feels slow.
  func watchPRStates(_ refs: [String], from place: String) async {
    guard !refs.isEmpty else { return }
    while !Task.isCancelled {
      let pending = await readPRStates(refs, from: place)
      try? await Task.sleep(for: .seconds(pending ? ChatPRStates.pendingSeconds : ChatPRStates.pollSeconds))
    }
  }

  /// One check; true when the Cockpit is still looking a ref up. Offline or with no address it asks nothing.
  private func readPRStates(_ refs: [String], from place: String) async -> Bool {
    guard !inbox.offline, cockpit != ChatCockpit.nowhere else { return false }
    do {
      let (data, response) = try await CockpitHTTP.data(for: try ChatPRStates.request(refs, cockpit: cockpit))
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard status == 200, let answer = ChatPRStates.parse(data) else {
        let said = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
        let why = status == 200 ? "bad answer: \(said ?? "unreadable")" : "HTTP \(status)"
        prStatesFailed(why, refs: refs.count, from: place)
        return false
      }
      if prWatch.answered(refs, answer) { prStates = prWatch.states }
      return answer.pending
    } catch is CancellationError {
    } catch let error as URLError where error.code == .cancelled {
    } catch {
      prStatesFailed(error.localizedDescription, refs: refs.count, from: place)
    }
    return false
  }

  /// The chips keep what they showed; only the log hears of it, once until a check succeeds.
  private func prStatesFailed(_ why: String, refs: Int, from place: String) {
    guard prWatch.failed() else { return }
    log.event("chat", ["action": "pr_states_failed", "reason": why, "refs": refs, "from": place])
  }

  // MARK: Site names from the Cockpit (story 1135)

  private static let siteNamesKey = "chat_site_names"
  /// A Cockpit without the list (or down) is logged once a launch, not on every chat opened.
  private static var siteNamesFailed = false

  /// The last list the Cockpit gave, kept across launches; the shipped names until there is one.
  private func restoreSiteNames() {
    guard let saved = database.setting(Self.siteNamesKey), let names = ChatSiteNames.parse(Data(saved.utf8)) else {
      return
    }
    ChatSiteNames.current = names
  }

  /// Asks the Cockpit for its site names when a chat opens. A new list redraws the chips and is kept; a failure or an
  /// unreadable answer keeps what the chips read now, and only the log hears of it.
  private func readSiteNames() async {
    guard !inbox.offline, cockpit != ChatCockpit.nowhere else { return }
    do {
      let (data, response) = try await CockpitHTTP.data(for: try ChatSiteNames.request(cockpit: cockpit))
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard status == 200, let names = ChatSiteNames.parse(data) else {
        siteNamesFailed(status == 200 ? "unreadable" : "HTTP \(status)")
        return
      }
      guard names != ChatSiteNames.current else { return }
      ChatSiteNames.current = names
      changeLinks { $0.relabel() }
      database.setSetting(Self.siteNamesKey, String(decoding: names.saved, as: UTF8.self))
      siteNamesRevision += 1
      log.event("chat", ["action": "site_names_read", "sites": names.names.count])
    } catch is CancellationError {
    } catch let error as URLError where error.code == .cancelled {
    } catch {
      siteNamesFailed(error.localizedDescription)
    }
  }

  private func siteNamesFailed(_ why: String) {
    guard !Self.siteNamesFailed else { return }
    Self.siteNamesFailed = true
    log.event("chat", ["action": "site_names_failed", "reason": why])
  }

  func title(of key: String) -> String {
    threads.first { $0.key == key }?.title ?? movedTitles[key] ?? "Chat"
  }

  /// Who a message on this thread goes to: a skill's name on its thread (#632), otherwise Larry.
  func answeredBy(_ key: String?) -> String { threads.first { $0.key == key }?.answeredBy ?? "Larry" }

  /// Live threads with a reply Igor has not read, plus what has not left the phone: the tile's number.
  var badgeCount: Int { threads.filter { !$0.done && $0.unread > 0 }.count + inbox.waitingCount }

  // MARK: The list

  /// A watch read failing is logged once a spell, until one lands.
  @ObservationIgnored private var watchReadFailing = false

  private func watchReadFailed(_ why: String) {
    guard !watchReadFailing else { return }
    watchReadFailing = true
    log.event("chat", ["action": "watch_read_failed", "reason": why])
  }

  func readWatchThreads(timeout: TimeInterval) async -> [ChatSummary]? {
    guard !inbox.offline, cockpit != ChatCockpit.nowhere else { return nil }
    let ticket = listOrder.start()
    let rows: [ChatSummary]
    do {
      let read = try await readList(timeout: timeout)
      guard let fresh = read.rows else {
        // Only the watch hears this failure: it moves nothing, so an older phone read may still land (story 2001).
        watchReadFailed("HTTP \(read.status)")
        return nil
      }
      rows = fresh
      watchReadFailing = false
    } catch {
      // Only the watch hears this failure: it moves nothing, so an older phone read may still land (story 2001).
      watchReadFailed(error.localizedDescription)
      return nil
    }
    // In the order of the phone's own reads, so the watch never gets an older list than the phone has (story 2001).
    return ChatReadClock.watchList(listOrder.finish(ticket), read: rows, shown: threads) { landed in
      threads = shown(landed)
      listReadLanded()
      return threads
    }
  }

  func refreshList(reason: String) async {
    inbox.reload()
    showWaitingActions()
    guard !inbox.offline else { return }
    // Story 1709: what waited goes first, so the list read after it shows its effect.
    await sendWaitingActions(why: reason)
    guard cockpit != ChatCockpit.nowhere else {
      return listFailed(ChatCockpit.noAddress, reason: reason, kind: .other, problem: ChatCockpit.noAddress)
    }
    let ticket = listOrder.start()
    do {
      let (read, _, status) = try await readList(step: TraceStep.listRead(reason: reason))
      // An older read finishing after a newer one has shown never puts its answer or problem back (exg6).
      guard listOrder.mayShow(ticket) else {
        return await refreshOvertaken(ticket, reason: reason)
      }
      guard let rows = read else {
        if CockpitDown.isDown(status: status) {
          return listDownFailed(CockpitDown.how(status: status), why: "HTTP \(status)", reason: reason)
        }
        return listFailed(
          "the Cockpit answered HTTP \(status)", reason: reason, kind: CockpitOutage.kind(status: status))
      }
      listOrder.landed(ticket)
      threads = shown(rows)
      listReadLanded()
      if reason == "pull" { archiveProblem = nil }
      // On screen is seen: a reply shown in the list never notifies later. A refresh behind Home does not count.
      if listOnScreen { recordShown(rows) }
      // #878: the rows' *Decision waiting* and the Decisions row come from the open asks.
      await decisions.refresh(reason: reason)
      log.event(
        "chat",
        [
          "action": "refreshed", "why": reason, "threads": rows.count,
          "unread": rows.filter { !$0.done && $0.unread > 0 }.count,
        ])
    } catch  where ChatReadOrder.isCancellation(error) {
      // Leaving the list mid-read, or iOS cutting it short, is not a failure: what the list showed stays (exg6).
      log.event("chat", ["action": "refresh_cancelled", "why": reason])
    } catch {
      guard listOrder.mayShow(ticket) else {
        return await refreshOvertaken(ticket, reason: reason)
      }
      if CockpitDown.isDown(error) {
        return listDownFailed(CockpitDown.how(error), why: error.localizedDescription, reason: reason)
      }
      listFailed(
        error.localizedDescription, reason: reason, kind: CockpitOutage.kind(error),
        problem: CockpitReach.problem(error, otherwise: Self.listFailure))
    }
  }

  /// A list read is what shows now, so the list has no problem and any outage is over.
  private func listReadLanded() {
    logOutageEnded(changeProblems { $0.listLanded(now: Self.nowMs) })
  }

  /// A newer list read came first: the decisions are still read, and a retry goes on while no newer read has landed.
  private func refreshOvertaken(_ ticket: ChatReadClock.Ticket, reason: String) async {
    log.event("chat", ["action": "refresh_stale", "why": reason])
    await decisions.refresh(reason: reason)
    // Last, because `retryList` cancels the retry this runs in; one already cancelled has a newer retry.
    if reason == "retry", !Task.isCancelled, !listOrder.hasNewer(than: ticket) { retryList() }
  }

  /// The Cockpit's list with this phone's archive changes over it, nil when it could not be read, and the newest read's
  /// (bead context-grabber-zzri). The caller publishes it with no await in between. `step`: how it is timed, if at all
  /// (story 1921).
  private func readList(
    timeout: TimeInterval? = nil, step: TraceStep? = nil
  ) async throws -> (rows: [ChatSummary]?, newest: [ChatSummary]?, status: Int) {
    let epoch = archiver.epoch
    let ticket = listCache.start()
    var request = try ticket.poll.request(cockpit: cockpit)
    if let timeout { request.timeoutInterval = timeout }
    let (data, response) = try await AppTracing.data(for: request, step: step)
    let http = response as? HTTPURLResponse
    let status = http?.statusCode ?? 0
    // A 304 is the list held, unchanged: the rows last read, with this phone's archive changes over them.
    guard
      let answer = listCache.answered(
        ticket, status: status, etag: http?.value(forHTTPHeaderField: "ETag"),
        decoded: status == 200 ? ChatWire.summaries(data) : nil)
    else { return (nil, nil, status) }
    // Started before an archive change or its answer, it would put the thread back where it was: read again.
    if !archiver.isCurrent(epoch) { return try await readList(timeout: timeout, step: step) }
    return (archiver.overlaid(answer.rows), archiver.overlaid(answer.newest), 200)
  }

  private static let listFailure = ChatReadProblems.listFailure

  private func listFailed(_ why: String, reason: String, kind: CockpitOutage.Kind, problem: String? = nil) {
    let shown = problem ?? "\(Self.listFailure): \(why)"
    let failure = changeProblems { $0.listFailed(shown, kind: kind, now: Self.nowMs) }
    fileOutage(failure.report)
    log.event("chat", ["action": "refresh_failed", "why": reason, "reason": why])
    if failure.retry { retryList() }
  }

  /// Stories 1604–1606: the list's read found the Cockpit down. The banner, with the rows last read kept under it,
  /// shows at once on an empty list, else at the second failure in a row; the list keeps reading meanwhile.
  private func listDownFailed(_ how: String, why: String, reason: String) {
    let failure = changeProblems {
      $0.listDown(how, loaded: !threads.isEmpty, now: Self.nowMs, timeZone: .current)
    }
    fileOutage(failure.report)
    log.event(
      "chat",
      [
        "action": "refresh_failed", "why": reason, "reason": why, "down": true, "shown": failure.shown,
        "failures": failure.failures,
      ])
    retryList()
  }

  /// Story 1602: while the Cockpit is away the list reads again until it reads or the list leaves the screen.
  private func retryList() {
    guard listOnScreen else { return }
    listRetry?.cancel()
    listRetry = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.listRetrySeconds))
      guard let self, !Task.isCancelled, self.listOnScreen, self.problems.listKeepsRetrying else { return }
      await self.refreshList(reason: "retry")
    }
  }

  /// Story 1136: an outage that has lasted long enough files its one report, with the screen's context.
  private func fileOutage(_ outage: ChatReadProblems.OutageReport?) {
    guard let outage else { return }
    log.event(
      "chat",
      [
        "action": "cockpit_outage", "state": "filed", "ms": outage.ms, "failures": outage.failures,
        "where": outage.context,
      ])
    var fields: [String: JSONValue] = outage.thread.map { ["thread": .string($0)] } ?? ["cockpit": .string(cockpit)]
    fields["outage_ms"] = .int(Int(outage.ms))
    fields["failures"] = .int(outage.failures)
    let report = BugProblem.grabber(outage.message, context: outage.context, extra: fields)
    Task { await BugProblemFiler.current?.file(report) }
  }

  /// Story 1136: a read got through, so any outage is over.
  private func logOutageEnded(_ ended: CockpitOutage.Ended?) {
    guard let ended else { return }
    log.event(
      "chat",
      ["action": "cockpit_outage", "state": "ended", "ms": ended.ms, "failures": ended.failures, "filed": ended.filed])
  }

  private static var nowMs: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

  // MARK: Archiving (#589)

  /// One change at a time per thread, so an Undo while the archive is unanswered waits for that answer.
  func setArchived(_ key: String, _ archive: Bool, from: String) async {
    await archiver.setArchived(key, archive, from: from)
  }

  /// Several threads together (#599): one problem names every thread that didn't take.
  func setArchived(_ keys: [String], _ archive: Bool, from: String) async {
    await archiver.setArchived(keys, archive, from: from)
  }

  // MARK: Described actions (story 1708, 1709)

  /// A `post` action from a thread's long press: it waits on the phone, then goes at once if the network is there.
  func perform(_ action: ChatThreadAction, thread: String, from: String) async {
    logAction("thread_action", ["thread": thread, "id": action.id, "kind": action.kind.rawValue, "from": from])
    actionNotes[thread] = nil
    actionProblem = nil
    let seen = threads.first { $0.key == thread }?.lastId
    guard actions.add(action, thread: thread, seen: seen, nowMs: Self.nowMs) else { return }
    showWaitingActions()
    guard !inbox.offline else { return }
    await sendWaitingActions(why: "tap")
    await refreshList(reason: "thread_action")
  }

  private func sendWaitingActions(why: String) async {
    guard !actions.pending.isEmpty else { return }
    let report = await actions.send(why: why)
    showWaitingActions()
    for answered in report.notDone {
      actionNotes[answered.action.thread] = answered.note
    }
    if let refused = report.refused.last { actionProblem = refused }
  }

  private func showWaitingActions() {
    waitingActions = Dictionary(grouping: actions.pending, by: \.thread)
  }

  func logAction(_ action: String, _ fields: [String: Any] = [:]) {
    log.event("chat", fields.merging(["action": action]) { _, new in new })
  }

  /// Story 493: a pick that didn't take. The problem's own fields, or for the picker's error its code: never the name.
  func logAttachFailure(_ error: Error) {
    let ns = error as NSError
    let fields = (error as? ChatFile.Problem)?.logFields ?? ["problem": "picker", "domain": ns.domain, "code": ns.code]
    log.event("error", fields.merging(["where": "chat_attach"]) { _, new in new })
  }

  /// Story 542: a Yes or No the phone could not keep. Which one and where, never the words.
  func logReactionFailure(_ error: Error, reaction: ChatReaction, thread: String, message: String) {
    log.event(
      "error",
      [
        "where": "chat_react", "thread": thread, "message": message, "reaction": reaction.rawValue,
        "reason": error.localizedDescription,
      ])
  }

  /// The ticked threads, together (#599). The undo offer covers only this batch.
  func archiveSelected(_ keys: [String]) async {
    await archiver.archiveSelected(keys)
  }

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
  private func load(_ key: String, markSeen: Bool) async -> Bool {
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
  private func seen(_ key: String, shown: [ChatMessage]) async -> Bool {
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

  // MARK: Send to new chat (context-grabber-9yo)

  /// A chat a message was just moved into, titled as the Cockpit answered until its list names it.
  private var movedTitles: [String: String] = [:]
  /// Messages whose move is on its way: a second tap meanwhile does nothing.
  @ObservationIgnored private var moving: Set<String> = []

  /// Moves one of Igor's messages out of `thread` into a new chat. Nil when that message's move is already on its way.
  func sendToNewChat(_ message: ChatMessage, from thread: String) async -> ChatMove.Outcome? {
    guard moving.insert(message.id).inserted else { return nil }
    defer { moving.remove(message.id) }
    let outcome: ChatMove.Outcome
    if inbox.offline {
      outcome = .refused("the phone is offline")
    } else if cockpit == ChatCockpit.nowhere {
      outcome = .refused(ChatCockpit.noAddress)
    } else {
      outcome = await ChatMove.run(thread: thread, message: message.id, cockpit: cockpit) { request in
        let (data, response) = try await CockpitHTTP.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode)
      }
    }
    switch outcome {
    case .moved(let key, let title):
      movedTitles[key] = title
      log.event(
        "chat", ["action": "moved_to_new_chat", "thread": thread, "message": message.id, "ok": true, "to": key])
      // The new chat opens at once; the old one's moved line and the list follow.
      Task {
        await load(thread, markSeen: false)
        await refreshList(reason: "moved")
      }
    case .refused(let why):
      log.event(
        "chat", ["action": "moved_to_new_chat", "thread": thread, "message": message.id, "ok": false, "reason": why])
    }
    return outcome
  }

  // MARK: Writing

  /// Story 1714: an ask's card, straight away: one update with no animation, so a Chat coming up shows the card at
  /// once and one already in front shows it in place (never a multi-hop).
  func openAsk(_ id: String, from source: String) {
    log.event(
      "ui", ["action": "open_ask", "ask": id, "from": source, "list": listOnScreen, "thread": openThread ?? ""])
    var instant = Transaction()
    instant.disablesAnimations = true
    withTransaction(instant) { changeScreens { $0.openAsk(id) } }
  }

  /// DEBUG only: one widget tap's steps and the chat state at each, for bead context-grabber-ght3.
  func trace(_ step: String, _ more: [String: Any] = [:]) {
    #if DEBUG
      var fields: [String: Any] = [
        "step": step, "list": listOnScreen, "thread": openThread ?? "", "link": linkThread ?? "",
        "ask": linkAsk ?? "", "dec": linkDecisions, "newChat": newChatOpen, "root": newChatAtRoot,
      ]
      fields.merge(more) { _, new in new }
      log.event("widget_trace", fields)
    #endif
  }

  /// The chat list with nothing over it (bead context-grabber-ght3): every screen Chat pushes is one of these, so
  /// clearing them is SwiftUI closing each, in one update.
  func showList() {
    changeScreens { $0.showList() }
  }

  /// Story 1784: Decisions, straight away, as `openAsk` opens an ask.
  func openDecisions(from source: String) {
    log.event("ui", ["action": "open_decisions", "from": source, "list": listOnScreen, "thread": openThread ?? ""])
    var instant = Transaction()
    instant.disablesAnimations = true
    withTransaction(instant) { changeScreens { $0.openDecisions() } }
  }

  /// The + (#536): an empty thread with the ordinary bar, not a sheet. `voice`: the button beside it (#637), the same
  /// thread with its mic tapped as it opens. `direct` (#1578, story 577): a link, Shortcut or menu, which lands on the
  /// new chat in one hop: no push sliding over the list, and a new chat already open is kept while nothing has been
  /// sent from it; one that has is replaced in place by a fresh one.
  /// `root` (story 579): the new chat is Chat's first screen, with no list under it; one already open the same way is
  /// kept while nothing has been sent from it, as `direct` keeps one.
  func openNewChat(from source: String, voice: Bool = false, direct: Bool = false, root: Bool = false) {
    // #1365: what the + found, so a tap that opens nothing says why. `was_open` is a new chat already flagged open.
    let wasOpen = root ? newChatAtRoot : newChatOpen
    log.event(
      "ui",
      [
        "action": "open_new_chat", "from": source, "voice": voice, "was_open": wasOpen, "list": listOnScreen,
        "direct": direct, "root": root,
        "thread": openThread ?? "",
      ])
    newChatVoice.open(voice: voice)
    let opened: ChatScreens.NewChatTap
    if direct && !root {
      // One update, no animation: a Chat coming up shows the new chat at once, and one in front shows it in place.
      var instant = Transaction()
      instant.disablesAnimations = true
      opened = withTransaction(instant) { changeScreens { $0.openNewChat(direct: true, root: false) } }
    } else {
      opened = changeScreens { $0.openNewChat(direct: direct, root: root) }
    }
    Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(HomeStack.coverSettles + 1500))
      self?.checkNewChatShown(tap: opened.tap, wasOpen: wasOpen, from: source)
    }
    // A new chat already pushed from the list went down: it comes back once the cover settles, a fresh push.
    guard opened.reopens else { return }
    Task {
      try? await Task.sleep(for: .milliseconds(HomeStack.coverSettles))
      changeScreens { $0.reopenNewChat() }
    }
  }

  /// A new chat's screen came on screen (or went): logged, and the last + counted as answered.
  func newChatScreen(_ id: String, shown: Bool, landed: String?) {
    if shown {
      changeScreens { $0.newChatShown() }
      newChatOnScreen.appeared(id)
    } else {
      newChatOnScreen.left(id)
    }
    log.event(
      "chat",
      [
        "action": shown ? "new_chat_shown" : "new_chat_gone", "landed": landed ?? "",
        "flag": screens.newChatFlagged,
      ])
  }

  /// #1365: a + whose new chat never came on screen, with the state that explains it. Only the latest tap reports.
  private func checkNewChatShown(tap: Int, wasOpen: Bool, from source: String) {
    guard screens.newChatNotShown(tap: tap) else { return }
    log.event(
      "chat",
      [
        "action": "new_chat_not_shown", "from": source, "was_open": wasOpen, "flag": screens.newChatFlagged,
        "list": listOnScreen, "thread": openThread ?? "",
      ])
  }

  /// Whether the new chat coming on screen should start recording, once per tap.
  func takeNewChatVoice() -> Bool { newChatVoice.take() }

  /// One message, kept on the phone first and sent through the Inbox's sender. `thread` nil starts a new one, under
  /// `id` so a new chat's screen can follow its first message to the thread it lands in.
  func send(_ draft: inout InboxDraft, thread: String?, id: String = UUID().uuidString.lowercased()) throws {
    try inbox.add(&draft, id: id, thread: thread)
    if thread == nil { changeScreens { $0.sentFromNewChat() } }
    if let thread { Task { await load(thread, markSeen: false) } }
  }

  /// What the bar held one run-loop after a send (#449): anything left is text the field wrote back.
  func noteBarAfterSend(thread: String, leftChars: Int) {
    log.event("chat", ["action": "bar_after_send", "thread": thread, "left_chars": leftChars])
  }

  private func askForNotificationsOnce() {
    guard database.setting(Self.askedKey) == nil else { return }
    database.setSetting(Self.askedKey, "1")
    Task { [log] in
      let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]))
      log.event("chat", ["action": "notifications_asked", "granted": granted ?? false])
    }
  }

  // MARK: Hearing back

  private var notified: [String: String] {
    get {
      database.setting(Self.notifiedKey).flatMap {
        try? JSONDecoder().decode([String: String].self, from: Data($0.utf8))
      }
        ?? [:]
    }
    set {
      if let data = try? JSONEncoder().encode(newValue) {
        database.setSetting(Self.notifiedKey, String(decoding: data, as: UTF8.self))
      }
    }
  }

  private func recordShown(_ rows: [ChatSummary]) {
    notified = ChatNotify.record(rows, into: notified)
  }

  /// Before the launch finishes, or iOS refuses the handler.
  func registerBackgroundTask() {
    let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.backgroundTask, using: nil) {
      [weak self] task in
      Task { @MainActor in self?.handle(task) }
    }
    if !registered { log.event("error", ["where": "chat_register", "task": Self.backgroundTask]) }
  }

  func scheduleBackgroundCheck() {
    #if targetEnvironment(simulator) || targetEnvironment(macCatalyst)
      log.event("chat", ["action": "schedule_skipped", "reason": ChatCockpit.isMac ? "mac" : "simulator"])
    #else
      let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTask)
      request.earliestBeginDate = Date().addingTimeInterval(Self.backgroundInterval)
      do {
        try BGTaskScheduler.shared.submit(request)
      } catch {
        log.event("error", ["where": "chat_schedule", "message": "\(error)"])
      }
    #endif
  }

  private func handle(_ task: BGTask) {
    scheduleBackgroundCheck()
    let check = Task { [weak self] in
      let ok = await self?.backgroundCheck() ?? false
      // The Larry widget's decisions too, whatever the chat list said, and after its notifications (story 1781).
      await self?.decisions.refresh(reason: "background")
      return ok
    }
    task.expirationHandler = { check.cancel() }
    Task {
      task.setTaskCompleted(success: await check.value)
    }
  }

  /// Reads the list and raises one notification per thread with a reply not yet shown or notified.
  @discardableResult
  func backgroundCheck() async -> Bool {
    let ticket = listOrder.start()
    do {
      let read = try await readList()
      guard let rows = read.rows else {
        // No list shows this failure: it moves nothing, so an older read may still land (story 2001).
        log.event("chat", ["action": "background_check", "ok": false])
        return false
      }
      // A newer list already shown stays (exg6), and what is due comes from the newest list read (zzri).
      if listOrder.mayShow(ticket) {
        listOrder.landed(ticket)
        threads = shown(rows)
        listReadLanded()
      }
      let newest = read.newest ?? rows
      let due = ChatNotify.due(newest, notified: notified)
      var raised = 0
      for summary in due {
        // Story 2038: a thread a Mac has posted in stays quiet, Larry's replies too; the rows say whether one has.
        let verdict = ChatNotify.verdict(summary, rows: await notifyRows(summary.key))
        log.event("chat", ChatNotify.logFields(summary, verdict))
        guard verdict.notifies else { continue }
        await notify(summary)
        raised += 1
      }
      // A quiet reply counts as handled too: it never notifies on a later check.
      notified = ChatNotify.record(newest, into: notified)
      log.event(
        "chat",
        ["action": "background_check", "ok": true, "threads": rows.count, "notified": raised, "due": due.count])
      return true
    } catch {
      // No list shows this failure: it moves nothing, so an older read may still land (story 2001).
      log.event("chat", ["action": "background_check", "ok": false, "reason": error.localizedDescription])
      return false
    }
  }

  /// A due thread's rows, for story 2038's rule; nil when the read fails (the reply then still notifies).
  private func notifyRows(_ key: String) async -> [ChatMessage]? {
    do {
      let (data, response) = try await CockpitHTTP.data(for: try ChatWire.threadRequest(key, cockpit: cockpit))
      guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
      return ChatWire.messages(data)
    } catch {
      return nil
    }
  }

  private func notify(_ summary: ChatSummary) async {
    let content = UNMutableNotificationContent()
    content.title = summary.lastSpeaker
    content.subtitle = summary.title
    content.body = summary.lastText
    content.sound = .default
    content.threadIdentifier = summary.key
    content.userInfo = ["thread": summary.key]
    let request = UNNotificationRequest(
      identifier: "chat-\(summary.key)-\(summary.lastTs)", content: content, trigger: nil)
    do {
      try await UNUserNotificationCenter.current().add(request)
    } catch {
      log.event("error", ["where": "chat_notify", "thread": summary.key, "message": "\(error)"])
    }
  }
}

extension ChatModel: ChatArchiveList {
  func archiveLogged(_ event: ChatArchiver.Event) { log.event("chat", event.fields) }

  func archiveUnarchived() async { await refreshList(reason: "unarchive") }
}

/// A tap on a reply's notification opens its thread; one arriving while the app is open shows unless that thread
/// is already on screen.
final class ChatNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
  var open: (@MainActor (String) -> Void)?
  /// #582, story 829: a held call's notification opens the call screen.
  var openCall: (@MainActor () -> Void)?
  var onScreen: (@MainActor () -> String?)?
  /// Story 1714: a "New decision" alert's tap opens that ask's card; one arriving shows unless that card is on screen.
  var openAsk: (@MainActor (String) -> Void)?
  var askOnScreen: (@MainActor () -> String?)?
  var askArrived: (@MainActor () -> Void)?

  // The completion-handler forms, not the async ones: returning from an async one calls UIKit's completion off the main
  // thread, which raises "Call must be made on main thread" and kills the app on a tapped notification (#610).
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completion: @escaping () -> Void
  ) {
    let thread = response.notification.request.content.userInfo["thread"] as? String
    let call = response.notification.request.content.userInfo["call"] != nil
    let ask = AskPush.askID(from: response.notification.request.content.userInfo)
    Task { @MainActor in
      if let ask { openAsk?(ask) }
      if let thread { open?(thread) }
      if call { openCall?() }
      completion()
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let thread = notification.request.content.userInfo["thread"] as? String
    // A held call's notice with the app in front: the mic is already starting, so it never shows.
    let call = notification.request.content.userInfo["call"] != nil
    let ask = AskPush.askID(from: notification.request.content.userInfo)
    Task { @MainActor in
      if ask != nil { askArrived?() }
      let askShown = ask != nil && ask == askOnScreen?()
      completion(call || askShown || (thread != nil && thread == onScreen?()) ? [] : [.banner, .list, .sound])
    }
  }
}
