//  Chat with Larry (spec 2026-10-25-native-chat-design.md, plan 2026-10-25-native-chat-plan.md): the Cockpit's chat
//  threads read here, one thread polled while it is on screen, and Larry's replies noticed in the background. What
//  Igor writes goes through the Inbox's store and sender (`InboxModel`), so it works offline and lands once.

import BugKit
import Combine
import ContextCore
import Foundation
import SwiftUI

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
  var threadMessages: [String: [ChatMessage]] = [:]
  var messages: [String: [ChatMessage]] {
    _ = siteNamesRevision
    return threadMessages
  }
  /// Story 1135: bumped when a new list of site names arrives, so every chip redraws.
  var siteNamesRevision = 0
  /// What the list and each thread show when the Cockpit can't be read, in ContextCore with its host tests.
  @ObservationIgnored var problems = ChatReadProblems()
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
  @ObservationIgnored var screens = ChatScreens()
  /// What the views read of `screens`: they redraw when it changes, not for the bookkeeping beside it.
  private var screensShown = ChatScreens().shown
  /// The thread on screen, polled while it is; the app's window names follow it (`openThreadPublisher`).
  var openThread: String? {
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
  @ObservationIgnored var newChatOnScreen = ScreenOwner()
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
  func changeScreens<T>(_ body: (inout ChatScreens) -> T) -> T {
    var next = screens
    let result = body(&next)
    screens = next
    if next.shown != screensShown { screensShown = next.shown }
    return result
  }

  /// The same for the problems (`ChatReadProblems.shown`).
  func changeProblems<T>(_ body: (inout ChatReadProblems) -> T) -> T {
    var next = problems
    let result = body(&next)
    problems = next
    if next.shown != problemsShown { problemsShown = next.shown }
    return result
  }

  /// The same for the threads' links (`ChatThreadLinks.shown`).
  func changeLinks(_ body: (inout ChatThreadLinks) -> Void) {
    var next = threadLinks
    body(&next)
    threadLinks = next
    if next.shown != linksShown { linksShown = next.shown }
  }
  @ObservationIgnored var newChatVoice = ChatNewChatVoice()
  /// The last archive from the list, offered back for five seconds (#589); the archive sets it.
  var undoArchive: [ChatSummary] = []
  /// Why the last archive or unarchive didn't take; the archive sets it.
  var archiveProblem: String?
  /// Archiving's rules (#589, #599), in ContextCore with its host tests: this model only holds what it changes.
  @ObservationIgnored lazy var archiver = ChatArchiver(
    list: self, cockpit: cockpit,
    transport: { request in
      let (data, response) = try await CockpitHTTP.data(for: request)
      return (data, (response as? HTTPURLResponse)?.statusCode)
    })
  /// Story 1709: thread actions the Cockpit described as `post`, waiting until it takes them, kept across launches
  /// in the settings table. In ContextCore with its host tests.
  @ObservationIgnored lazy var actions = ChatActionQueue(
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
  var waitingActions: [String: [ChatPendingAction]] = [:]
  /// Story 1709: an action the Cockpit didn't do because a newer message came, as a quiet note on its row.
  var actionNotes: [String: String] = [:]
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
  @ObservationIgnored var listRetry: Task<Void, Never>?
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
  @ObservationIgnored var threadLinks: ChatThreadLinks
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
  var listOrder = ChatReadClock()
  /// When `threads` was last read whole; nil before any read, so an empty list then is no count (story 1793).
  var listCountedAt: Date? { listOrder.readAt }
  @ObservationIgnored var threadOrder: [String: ChatReadOrder] = [:]
  /// "Chats load slow" (2026-11-25, cockpit story 346): each thread's cursor, ETag and raw rows, so a poll asks only
  /// for what changed; the list's ETag and its last rows, so an unchanged list is a 304.
  @ObservationIgnored var threadPolls: [String: ChatThreadPoll] = [:]

  /// Story 1798: the chips an open thread's header shows, the same as its row: what the thread's last read gave, else
  /// what the list's row has (a thread not read yet this launch).
  func headerChips(_ key: String) -> [ChatThreadChip] {
    threadPolls[key]?.chips ?? threads.first { $0.key == key }?.chips ?? []
  }
  @ObservationIgnored var listCache = ChatListCache()
  /// Polls answered "no change" since the thread opened, and the bytes all its reads brought: logged when it closes.
  @ObservationIgnored var polls = ChatPollTally()

  static let backgroundTask = "com.idvorkin.grabbernative.chat"
  static let notifiedKey = "chat_notified"
  static let askedKey = "chat_asked_notifications"
  static let foldedLinksKey = ChatThreadLinks.settingKey
  /// Larry's *Looks done* proposals turned down on this phone (#1098), remembered across launches.
  @ObservationIgnored var declined = ChatLooksDoneDeclined()
  /// How often an open thread is read again.
  static let pollSeconds = 4.0
  /// How soon iOS may run the next background check (it decides when).
  static let backgroundInterval: TimeInterval = 15 * 60

  let inbox: InboxModel
  /// Larry's open asks as decision cards (#878).
  let decisions: ChatDecisionsModel
  let log: SessionLog
  let database: AppDatabase
  let cockpit: String
  @ObservationIgnored var poll: Task<Void, Never>?
  /// #809: which of each open thread's reads log an `outbox_thread` line.
  @ObservationIgnored var outboxLogged: [String: ChatOutboxLook.ThreadLog] = [:]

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

  /// What the Cockpit last said of each PR ref; a chip whose ref is missing shows its number alone.
  var prStates: [String: ChatLink.PullRequestState] = [:]
  /// The states and whether checks are failing, in ContextCore with its host tests: a Cockpit that stays down is logged
  /// once.
  @ObservationIgnored var prWatch = ChatPRWatch()
  /// A watch read failing is logged once a spell, until one lands.
  @ObservationIgnored var watchReadFailing = false
  /// A chat a message was just moved into, titled as the Cockpit answered until its list names it.
  var movedTitles: [String: String] = [:]
  /// Messages whose move is on its way: a second tap meanwhile does nothing.
  @ObservationIgnored var moving: Set<String> = []
}

extension ChatModel: ChatArchiveList {
  func archiveLogged(_ event: ChatArchiver.Event) { log.event("chat", event.fields) }

  func archiveUnarchived() async { await refreshList(reason: "unarchive") }
}
