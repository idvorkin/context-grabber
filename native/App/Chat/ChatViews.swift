//  Chat with Larry (spec 2026-10-25-native-chat-design.md): the list of threads. One thread, its bubbles and the bar
//  that writes to it are in their own files (Chat*.swift beside this one). What is not on the Cockpit yet shows from
//  this phone's outbox, marked Not sent yet.

import BugKit
import ContextCore
import SwiftUI

/// A plain row button that reports a finger down, so the row can draw the list's pressed highlight behind it.
private struct ChatRowPressStyle: ButtonStyle {
  let pressed: (Bool) -> Void

  func makeBody(configuration: Configuration) -> some View {
    configuration.label.onChange(of: configuration.isPressed) { _, down in pressed(down) }
  }
}

struct ChatListView: View {
  @ObservedObject var chat: ChatModel
  @ObservedObject var inbox: InboxModel
  /// #878: the open asks, for the rows' *Decision waiting* and the Decisions row.
  @ObservedObject var decisions: ChatDecisionsModel
  let voice: ChatVoiceModel
  let logger: BugLogger
  @State private var screenID = UUID().uuidString
  @State private var doneOpen = false
  /// #736: an iPad at full width and the Mac show each row's newest links; an iPhone's list is unchanged.
  @Environment(\.horizontalSizeClass) private var widthClass
  /// #1576, story 1710: an iPhone's row text starts near the card's edge; nil keeps the system's insets elsewhere.
  private var compactRowInsets: EdgeInsets? {
    widthClass == .compact ? EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 12) : nil
  }
  /// #1443, stories 1616-1618: the words in the list's search box and the Cockpit's part of the answer.
  @StateObject private var search: ChatThreadSearchModel
  /// Story 2055: the same words search Larry's asks, open and answered, for the *Asks* group under the chats.
  @StateObject private var askSearch: ChatAskSearchModel

  init(chat: ChatModel, voice: ChatVoiceModel, logger: @escaping BugLogger) {
    self.chat = chat
    self.inbox = chat.inbox
    self.decisions = chat.decisions
    self.voice = voice
    self.logger = logger
    _search = StateObject(
      wrappedValue: ChatThreadSearchModel(log: chat.decisions.log, inbox: chat.inbox, cockpit: chat.cockpit))
    _askSearch = StateObject(
      wrappedValue: ChatAskSearchModel(log: chat.decisions.log, inbox: chat.inbox, cockpit: chat.cockpit, place: .list))
  }

  /// #1443: while words are in the box, the matching threads stand in for the list's picker, rows and Done.
  @ViewBuilder private var searchResults: some View {
    if let problem = search.problem {
      BugProblemView(problem: problem, logger: logger)
    }
    Section {
      let rows = search.rows(chat.threads)
      ForEach(rows) { thread in threadLink(thread, terms: search.terms) }
      let asks = ChatListAsks.rows(askSearch.result, searched: askSearch.searched, terms: search.terms).count
      if let empty = ChatListAsks.emptyLine(
        chats: rows.count, asks: asks, chatsSearching: search.searching, asksSearching: askSearch.searching)
      {
        Text(empty).foregroundStyle(.secondary).accessibilityIdentifier("chat-search-empty")
      }
    }
    ChatListAskGroup(
      chat: chat, decisions: decisions, search: askSearch, terms: search.terms, logger: logger,
      openThread: { key in
        openKey = key
        chat.linkThread = key
      })
  }

  /// The chats whose bead is an open ask (#878).
  private var waiting: Set<String> { ChatDecisions.waiting(chat.threads, asks: decisions.shown) }

  /// #878: *Decisions (N)*, under Larry's pinned thread; none with no open ask, or while ticking.
  @ViewBuilder private var decisionsRow: some View {
    if !decisions.shown.isEmpty && !selection.selecting {
      Button {
        chat.linkDecisions = true
      } label: {
        HStack {
          ChatDecisionsRow(count: decisions.shown.count)
          Spacer()
          Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
            .foregroundStyle(Color(uiColor: .tertiaryLabel))
            .accessibilityHidden(true)
        }
      }
      .accessibilityIdentifier("chat-decisions")
      .listRowInsets(compactRowInsets)
    }
  }

  private var live: [ChatSummary] { ChatListSelection.live(chat.threads) }
  private var done: [ChatSummary] { ChatListSelection.done(chat.threads) }
  /// The PRs a wide list's rows show as chips, for their states (#736, option C); none on a narrow list.
  private var listRefs: [String] {
    guard widthClass == .regular else { return [] }
    let shown = (live + (doneOpen ? done : [])).flatMap { (chat.rowLinks[$0.key] ?? []).prefix(ChatLinks.rowLimit) }
    return ChatPRStates.refs(shown)
  }
  /// Select and Review (#599): what ticks, what *Archive (N)* takes, what shows meanwhile (`ChatListSelection`).
  @State private var selection = ChatListSelection()
  /// Bead context-grabber-qp3m: *All* or *New*, remembered on this device.
  @AppStorage(ChatInboxFilter.defaultsKey) private var inboxSaved = ChatInboxFilter.all.rawValue
  private var inboxFilter: ChatInboxFilter { ChatInboxFilter.restored(inboxSaved) }
  /// The chat open from this list: *New* keeps its row until the list is back on screen.
  @State private var openKey: String?
  /// The thread row a finger is down on, drawn with the list's pressed highlight.
  @State private var pressedKey: String?
  /// GRABBER_CHAT_SELECT=archive: once the list is read, *Review* and *Archive (N)* tap themselves, for the simulator.
  @State private var selectHook = LaunchHooks.current.chat.selectArchive
  @State private var threadLinkHook = LaunchHooks.current.chat.threadLinkAction

  /// A screen over the list, as Chat's state says (bead context-grabber-ght3).
  private func open(_ up: @escaping (ChatModel) -> Bool, _ close: @escaping (ChatModel) -> Void) -> Binding<Bool> {
    Binding(get: { up(chat) }, set: { if !$0 { close(chat) } })
  }

  var body: some View {
    List {
      if inbox.offline {
        Text("No network — what you write goes to Larry when you're back online").font(.footnote)
          .foregroundStyle(.secondary)
      }
      if inbox.store == nil {
        BugProblemView(
          problem: .grabber(
            "This build has no App Group, so nothing shared can reach Chat.", context: "ChatListView.load", extra: [:]),
          logger: logger)
      }
      if let problem = chat.archiveProblem {
        BugProblemView(
          problem: .grabber(problem, context: "ChatListView.archive", extra: ["cockpit": .string(chat.cockpit)]),
          logger: logger)
      }
      // Story 1709: a described action the Cockpit refused (404, 409), with its reason and the state behind it.
      if let refused = chat.actionProblem {
        let title = chat.threads.first { $0.key == refused.action.thread }?.title ?? refused.action.thread
        BugProblemView(
          problem: .grabber(
            "The Cockpit didn't \(refused.action.label.lowercased()) \(title): \(refused.reason)",
            context: "ChatListView.thread_action",
            extra: [
              "cockpit": .string(chat.cockpit), "thread": .string(refused.action.thread),
              "action": .string(refused.action.id), "status": .string(String(refused.status)),
              "reason": .string(refused.reason), "seen": .string(refused.action.seen ?? ""),
            ]),
          logger: logger)
      }
      if let line = ChatArchiver.undoLine(chat.undoArchive) {
        let undo = chat.undoArchive
        HStack {
          Text(line).lineLimit(1)
          Spacer()
          Button("Undo") {
            Task { await chat.setArchived(undo.map(\.key), false, from: "undo") }
          }
          .accessibilityIdentifier("chat-archive-undo")
        }
        .font(.footnote)
      }
      if widthClass != .compact || search.active, let line = selection.reviewLine(chat.threads) {
        HStack {
          Text(line)
          Spacer()
          Button("Review") { review(from: "looks_done") }
            .accessibilityIdentifier("chat-review-done")
        }
        .font(.footnote)
      }
      if let problem = chat.listProblem, !inbox.offline {
        BugProblemView(
          problem: .grabber(
            problem, context: "ChatListView.refresh", extra: ["cockpit": .string(chat.cockpit)],
            autoFile: !chat.listQuiet),
          logger: logger)
      }
      if !chat.pendingThreads.isEmpty {
        Section("Not sent yet") {
          ForEach(chat.pendingThreads) { item in
            PendingThreadRow(
              item: item, inbox: inbox, thumbnail: inbox.thumbnails[item.id], away: inbox.cockpitAway && !inbox.offline,
              logger: logger
            )
            .swipeActions { Button("Delete", role: .destructive) { inbox.delete(item) } }
          }
        }
      }
      if search.active && !selection.selecting {
        searchResults
      } else {
        if !selection.selecting && !chat.threads.isEmpty {
          HStack(spacing: 8) {
            Picker("Show", selection: Binding(get: { inboxFilter }, set: { showInbox($0) })) {
              ForEach(ChatInboxFilter.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("chat-inbox-filter")
            // #1577, story 1711: an iPhone folds "N chats look done · Review" into one small button by the picker.
            if widthClass == .compact, selection.reviewLine(chat.threads) != nil {
              Button {
                review(from: "looks_done")
              } label: {
                // An icon and the count: a Label here draws its icon alone.
                HStack(spacing: 3) {
                  Image(systemName: "checkmark.seal")
                  Text("\(ChatListSelection.looksDone(chat.threads).count)").monospacedDigit()
                }
                .font(.footnote.weight(.medium))
              }
              .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small)
              .fixedSize()
              .accessibilityLabel(selection.reviewLine(chat.threads).map { "Review: \($0)" } ?? "Review")
              .accessibilityIdentifier("chat-review-done")
            }
          }
        }
        if selection.selecting {
          // Bead context-grabber-szom: Review opens on what looks done, Select on every live thread; ticks stay put.
          Picker("Show", selection: Binding(get: { selection.filter }, set: { showFilter($0) })) {
            ForEach(ChatListSelection.Filter.allCases, id: \.self) { Text($0.title).tag($0) }
          }
          .pickerStyle(.segmented)
          .accessibilityIdentifier("chat-select-filter")
        }
        Section {
          let rows = selection.rows(chat.threads, inbox: inboxFilter, keeping: openKey)
          let decisionsAfter = ChatDecisions.rowAfter(rows)
          if decisionsAfter == nil { decisionsRow }
          ForEach(rows) { thread in
            if selection.selecting { tickRow(thread) } else { threadLink(thread) }
            if thread.key == decisionsAfter { decisionsRow }
          }
          if let line = selection.emptyLine(chat.threads, inbox: inboxFilter, keeping: openKey) {
            Text(line).foregroundStyle(.secondary).accessibilityIdentifier("chat-select-empty")
              .listRowInsets(compactRowInsets)
          }
        }
        if selection.showsDone(chat.threads, inbox: inboxFilter) {
          Section {
            DisclosureGroup("Done (\(done.count))", isExpanded: $doneOpen) {
              ForEach(done) { thread in threadLink(thread) }
            }
            .listRowInsets(compactRowInsets)
          }
        }
      }
      if !chat.earlierShares.isEmpty {
        Section {
          Button {
            chat.earlierSharesOpen = true
          } label: {
            HStack {
              Text("Earlier shares (\(chat.earlierShares.count))").foregroundStyle(.primary)
              Spacer()
              Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                .foregroundStyle(Color(uiColor: .tertiaryLabel))
                .accessibilityHidden(true)
            }
          }
          .accessibilityIdentifier("chat-earlier-shares")
          .listRowInsets(compactRowInsets)
        }
      }
      if chat.threads.isEmpty && chat.pendingThreads.isEmpty && chat.listProblem == nil {
        Text("No chats yet. Tap + to start one, or share to Grabber Native from another app.")
          .foregroundStyle(.secondary)
      }
    }
    .navigationTitle("Chat")
    // Inline: the large title drew over the first row once the list had a problem row above it (simulator).
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("chat-list")
    // Above the rows, as the spec says (#1443), on the iPhone too: there iOS's default puts the box in a bottom toolbar,
    // and two quick Backs to Home left that toolbar's empty container over Home's Chat tile (bead context-grabber-6d1b).
    .searchable(
      text: $search.query, placement: .navigationBarDrawer(displayMode: .always), prompt: ChatThreadSearch.prompt
    )
    .onChange(of: search.query) {
      search.changed(chat.threads)
      askSearch.query = search.query
      askSearch.changed()
    }
    .refreshable { await chat.refreshList(reason: "pull") }
    .task {
      await chat.refreshList(reason: "open")
      if let action = threadLinkHook, let thread = chat.threads.first(where: { $0.link != nil }),
        let link = thread.link
      {
        threadLinkHook = nil
        action.perform(link, thread: thread.key, chat: chat, from: "hook")
      }
      if selectHook {
        selectHook = false
        review(from: "hook")
        archivePicked()
      }
    }
    .onAppear {
      chat.listScreen.appeared(screenID)
      chat.trace("list appeared")
      openKey = nil
    }
    .onDisappear {
      chat.listScreen.left(screenID)
      chat.trace("list left")
      chat.viewGone()
    }
    .task(id: listRefs) { await chat.watchPRStates(listRefs, from: "list") }
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button(selection.toggleTitle) {
          if selection.toggle() { chat.logAction("select", ["from": "toolbar"]) }
        }
        .disabled(!selection.canToggle(chat.threads))
        .accessibilityIdentifier("chat-select")
      }
    }
    // #424, story 262: a fixed thumb target. #685, story 506: floating, so the list has the whole screen; its margin lets
    // the last row scroll clear of them.
    .contentMargins(.bottom, 76, for: .scrollContent)
    // #1576, story 1710: on an iPhone the rows get the width; an iPad and the Mac keep the roomier margins.
    .modifier(CompactListMargins(compact: widthClass == .compact))
    .overlay(alignment: .bottomTrailing) {
      HStack(spacing: 12) {
        NewChatVoiceButton(chat: chat, voice: voice)
        Button {
          chat.openNewChat(from: "chat")
        } label: {
          NewChatCircle(systemName: "plus", color: .accentColor)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New chat")
        .accessibilityIdentifier("inbox-add")
        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
      }
      .padding([.horizontal, .bottom], 16)
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("chat-new-bar")
    }
    .safeAreaInset(edge: .bottom) {
      if selection.selecting {
        Button(selection.archiveTitle(chat.threads)) { archivePicked() }
          .buttonStyle(.borderedProminent)
          .disabled(!selection.canArchive(chat.threads))
          .padding(.bottom, 8)
          .accessibilityIdentifier("chat-archive-selected")
      }
    }
    .navigationDestination(isPresented: open({ $0.newChatOpen }, { $0.newChatOpen = false })) {
      ChatThreadView(newChat: chat, voice: voice, logger: logger).id(chat.newChatID)
    }
    .navigationDestination(
      isPresented: open({ $0.linkThread != nil }, { $0.linkThread = nil })
    ) {
      if let key = chat.linkThread {
        ChatThreadView(chat: chat, voice: voice, key: key, title: chat.title(of: key), logger: logger).id(key)
      }
    }
    // Story 1784: Decisions, opened by its link.
    .navigationDestination(isPresented: open({ $0.linkDecisions }, { $0.linkDecisions = false })) {
      ChatDecisionsView(chat: chat, voice: voice, logger: logger)
    }
    .navigationDestination(isPresented: open({ $0.earlierSharesOpen }, { $0.earlierSharesOpen = false })) {
      EarlierSharesView(inbox: inbox, logger: logger)
    }
    // Story 1714: a "New decision" alert's ask, its card first.
    .navigationDestination(
      isPresented: open({ $0.linkAsk != nil }, { $0.linkAsk = nil })
    ) {
      if let id = chat.linkAsk {
        ChatAskScreen(chat: chat, id: id, voice: voice, logger: logger)
      }
    }
    // Story 744: a wide row's Inbox chip opens its thread here too.
    .environment(
      \.openURL,
      OpenURLAction { url in
        switch ChatCockpitLink.jump(url, from: nil, known: Set(chat.threads.map(\.key))) {
        case .thread(let key):
          chat.linkThread = key
          return .handled
        case .web(let page): return .systemAction(page)
        case .here, nil: return .systemAction
        }
      }
    )
    .chatTextSize()
  }

  private func review(from: String) {
    let count = selection.review(chat.threads)
    chat.logAction("select", ["from": from, "count": count])
  }

  private func showInbox(_ filter: ChatInboxFilter) {
    guard filter != inboxFilter else { return }
    inboxSaved = filter.rawValue
    chat.logAction("inbox_filter", ["filter": filter.rawValue])
  }

  private func showFilter(_ filter: ChatListSelection.Filter) {
    guard filter != selection.filter else { return }
    selection.show(filter)
    chat.logAction("select_filter", ["filter": filter.rawValue])
  }

  private func archivePicked() {
    // #1098, story 314: a Review's proposals left unticked are turned down, so the next Review doesn't offer them again.
    chat.declineLooksDone(selection.declined(chat.threads), from: "review")
    let keys = selection.archivePicked(chat.threads)
    Task { await chat.archiveSelected(keys) }
  }

  private func tickRow(_ thread: ChatSummary) -> some View {
    let ticked = selection.ticked(thread.key)
    return HStack(alignment: .center, spacing: 8) {
      Button {
        selection.tick(thread.key)
      } label: {
        HStack(alignment: .top, spacing: 10) {
          Image(systemName: ticked ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(ticked ? Color.accentColor : .secondary)
          ThreadRow(
            thread: thread, decisionWaiting: waiting.contains(thread.key),
            waitingActions: chat.waitingActions[thread.key] ?? [], actionNote: chat.actionNotes[thread.key])
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("chat-tick-\(thread.key)")
      .accessibilityValue(ticked ? "ticked" : "not ticked")
      .accessibilityLabel(ticked ? "Ticked: \(thread.title)" : thread.title)
      // Story 1138 (#1258): the hold Igor reached for opens the chat; the ticks wait behind it.
      .contextMenu {
        Button("Open chat", systemImage: "bubble.left.and.text.bubble.right") { peek(thread, from: "hold") }
        ThreadLinkMenu(chat: chat, thread: thread)
        ThreadActionsMenu(chat: chat, thread: thread)
      }
      Button {
        peek(thread, from: "arrow")
      } label: {
        Image(systemName: "chevron.right.circle").imageScale(.large).foregroundStyle(.secondary)
          .frame(minWidth: 32, minHeight: 32)
      }
      .buttonStyle(.borderless)
      .accessibilityLabel("Open chat")
      .accessibilityIdentifier("chat-tick-open-\(thread.key)")
    }
    .listRowInsets(compactRowInsets)
  }

  /// Story 1138 (#1258): a ticking row's chat, opened as from the list; Back returns to the same ticks.
  private func peek(_ thread: ChatSummary, from: String) {
    openKey = thread.key
    chat.linkThread = thread.key
    chat.logAction("select_open_chat", ["thread": thread.key, "from": from, "ticked": selection.ticked(thread.key)])
  }

  private func threadLink(_ thread: ChatSummary, terms: [String] = []) -> some View {
    // Bead context-grabber-ght3: as state, not a link with its own screen, so a widget tap can close it.
    Button {
      openKey = thread.key
      if !terms.isEmpty { search.opened(thread.key) }
      chat.linkThread = thread.key
    } label: {
      VStack(alignment: .leading, spacing: 6) {
        ThreadRow(
          thread: thread, decisionWaiting: waiting.contains(thread.key), terms: terms,
          waitingActions: chat.waitingActions[thread.key] ?? [], actionNote: chat.actionNotes[thread.key])
        // Borderless chips take their own taps; the rest of the row still opens the thread.
        if widthClass == .regular, let links = chat.rowLinks[thread.key], !links.isEmpty {
          RowLinks(chat: chat, thread: thread.key, links: chat.withStates(links)).padding(.leading, 19)
        }
      }
      .task(id: "\(thread.lastTs) \(inbox.offline)") { if widthClass == .regular { await chat.readRowLinks(thread) } }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(.rect)
    }
    // Drawn as the link it was: the row's own colours, the whole row a target, the chips still their own.
    .buttonStyle(ChatRowPressStyle { pressedKey = $0 ? thread.key : (pressedKey == thread.key ? nil : pressedKey) })
    .listRowBackground(pressedKey == thread.key ? Color(uiColor: .systemGray4) : nil)
    .accessibilityIdentifier("chat-thread-\(thread.key)")
    // #1576, story 1710: on an iPhone a row's text starts near the card's edge; nil keeps the system's insets elsewhere.
    .listRowInsets(compactRowInsets)
    // #1564, story 1706: a thread the Cockpit gave a link offers it on a long press.
    // Story 1708: and the actions the Cockpit describes for it.
    .contextMenu {
      ThreadLinkMenu(chat: chat, thread: thread)
      ThreadActionsMenu(chat: chat, thread: thread)
    }
    // #589: a swipe left archives a live thread, or brings back an archived one.
    .swipeActions {
      switch ChatArchiveAction.swipe(thread) {
      case .unarchive:
        Button("Unarchive") { Task { await chat.setArchived(thread.key, false, from: "swipe") } }.tint(.blue)
      case .archive:
        Button("Archive") { Task { await chat.setArchived(thread.key, true, from: "swipe") } }.tint(.indigo)
      case nil: EmptyView()
      }
    }
    // #1098, story 1120: a swipe from the leading edge turns Larry's *Looks done* down; the thread stays live.
    .swipeActions(edge: .leading) {
      if ChatLooksDoneSwipe.offers(thread) {
        Button("Not done") { chat.declineLooksDone([thread.key], from: "swipe") }.tint(.orange)
      }
    }
  }
}

/// One of the two round thumb targets at the list's lower right.
private struct NewChatCircle: View {
  let systemName: String
  let color: Color

  var body: some View {
    Image(systemName: systemName)
      .font(.title2.weight(.semibold))
      .foregroundStyle(.white)
      .frame(width: 56, height: 56)
      .background(color, in: Circle())
      .contentShape(Circle())
  }
}

/// A new chat already recording (#637, story 500). Its own view so only it redraws with the dictation; dimmed during a
/// call, when a tap still opens the new chat, whose bar says why nothing records (story 503).
private struct NewChatVoiceButton: View {
  let chat: ChatModel
  @ObservedObject var voice: ChatVoiceModel

  var body: some View {
    Button {
      chat.openNewChat(from: "chat", voice: true)
    } label: {
      NewChatCircle(systemName: "mic.fill", color: voice.callLive ? .secondary : .accentColor)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("New chat by voice")
    .accessibilityIdentifier("inbox-add-voice")
    .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
  }
}
