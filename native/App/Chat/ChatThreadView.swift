//  One thread as bubbles, with the bar that writes to it.

import BugKit
import ContextCore
import SwiftUI
import UIKit

struct ChatThreadView: View {
  @ObservedObject var chat: ChatModel
  @ObservedObject var inbox: InboxModel
  @ObservedObject private var decisions: ChatDecisionsModel
  let voice: ChatVoiceModel
  private let fixedKey: String?
  private let fixedTitle: String
  let logger: BugLogger
  /// A new chat (#536): the first message it follows (a fresh id per attempt) and the thread it landed in.
  @State private var newThread = ChatNewThread()
  /// A new chat's own name for the bar and the mic, the same across attempts and after it lands.
  @State private var screenID = UUID().uuidString.lowercased()
  /// Why the last Yes or No could not be kept on the phone (#629).
  @State private var reactionProblem: BugProblem?
  /// A message whose Quote in reply was tapped: the bar takes it (#629).
  @State private var quoting: ChatMessage?
  /// Why the last Send to new chat didn't take (context-grabber-9yo); the message stays where it was.
  @State private var moveProblem: BugProblem?
  /// GRABBER_CHAT_HOLD=yes / no / quote / copy: that choice taps itself on Larry's newest message, for the simulator;
  /// new-chat: *Send to new chat* on Igor's newest, the only ones that offer it.
  @State private var holdHook = LaunchHooks.current.chat.hold
  /// A Cockpit thread link tapped in a bubble (story 744): that thread, pushed over this one.
  @State private var jumpTo: String?
  /// #1091: *Board* is asking iCloud for the thread's board, and why the last tap couldn't open it.
  @State private var lookingForBoard = false
  @State private var boardProblem: BugProblem?
  /// Bead context-grabber-dbku: the board slid in over this thread by *Board* or a picture's *Jump to board*.
  @State private var boardJump: BoardJump?
  /// Story 1603: the thread's height, which bounds its decision card.
  @State private var threadHeight: CGFloat = 0
  @FocusState private var composerFocused: Bool
  @State private var softwareKeyboardVisible = false
  @Environment(\.dismiss) private var dismiss
  /// Story 1207: the board this thread was slid in over, so *Board* on it goes back rather than opening a second copy.
  private var cameFromBoard: String?
  /// Story 1223: the boards set aside under this thread, told when it comes and goes.
  private var under = BoardsUnder()

  init(
    chat: ChatModel, voice: ChatVoiceModel, key: String, title: String, logger: @escaping BugLogger,
    cameFromBoard: String? = nil, under: BoardsUnder = BoardsUnder()
  ) {
    self.chat = chat
    self.inbox = chat.inbox
    self.decisions = chat.decisions
    self.voice = voice
    self.fixedKey = key
    self.fixedTitle = title
    self.logger = logger
    self.cameFromBoard = cameFromBoard
    self.under = under
  }

  /// The + (#536): an empty thread with the ordinary bar; its first Send starts the thread.
  init(newChat chat: ChatModel, voice: ChatVoiceModel, logger: @escaping BugLogger) {
    self.chat = chat
    self.inbox = chat.inbox
    self.decisions = chat.decisions
    self.voice = voice
    self.fixedKey = nil
    self.fixedTitle = "New chat"
    self.logger = logger
  }

  private var key: String? { newThread.key(fixedKey: fixedKey) }
  /// A new chat's latest first message while it is still only on the phone.
  private var first: InboxItem? { newThread.first(in: inbox.items) }
  private var messages: [ChatMessage] { key.flatMap { chat.messages[$0] } ?? [] }
  private var answeredBy: String { chat.answeredBy(key) }
  private var pending: [InboxItem] {
    newThread.pending(fixedKey: fixedKey, items: inbox.items, messages: chat.messages)
  }
  /// A new chat takes its first message's first line as the title, as the Cockpit will.
  private var title: String {
    newThread.title(fixedKey: fixedKey, fixedTitle: fixedTitle, threads: chat.threads, first: first)
  }
  private var target: ChatNewThread.Target {
    ChatNewThread.target(fixedKey: fixedKey, landed: newThread.landed, first: first)
  }
  /// The bar's and the mic's name for this screen, the same before and after a new chat lands.
  private var barKey: String { fixedKey ?? "new-" + screenID }

  var body: some View {
    let ask = key.flatMap { decisions.ask(on: $0) }
    let compact = ask != nil && composerFocused && softwareKeyboardVisible
    ScrollViewReader { reader in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 10) {
          if let key, let problem = chat.threadProblem[key], !inbox.offline {
            BugProblemView(
              problem: .grabber(
                problem, context: "ChatThreadView.load", extra: ["thread": .string(key)],
                autoFile: !chat.threadQuiet.contains(key)),
              logger: logger)
          }
          if let key,
            ChatThreadLoading.shows(
              read: chat.messages[key] != nil, pending: pending.count,
              problem: chat.threadProblem[key] != nil, offline: inbox.offline)
          {
            // Story 1608 (#1362): a slow first read showed a blank page for as long as it took to time out.
            HStack(spacing: 8) {
              ProgressView()
              Text(ChatThreadLoading.words).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("chat-thread-loading")
            .onAppear { logger("chat", ["action": "thread_loading_shown", "thread": .string(key)]) }
          }
          let answerFailed = ChatWire.answerFailed(messages)
          let group = ChatSpeaker.isGroup(messages)
          ForEach(messages) { message in
            MessageBubble(
              message: message, thread: key ?? "", answerFailed: answerFailed.contains(message.id), group: group,
              chat: chat,
              logger: logger, react: { react($0, to: message) }, quote: { quote(message) }, copy: { copy(message) },
              sendToNewChat: { sendToNewChat(message) }, openMoved: openMoved)
          }
          // Their own ids: a message that reaches the Cockpit keeps its id, and a shared one in this LazyVStack
          // left the outbox bubble on screen after the Cockpit's had replaced it (seen on the simulator).
          ForEach(pending, id: \.pendingKey) { item in
            PendingBubble(
              item: item, inbox: inbox, thumbnail: inbox.thumbnails[item.id], away: inbox.cockpitAway && !inbox.offline,
              answeredBy: answeredBy, logger: logger
            )
            .contextMenu {
              Button("Delete", role: .destructive) { inbox.delete(item) }
            }
          }
          Color.clear.frame(height: 1).id("bottom")
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
      }
      .defaultScrollAnchor(.bottom)
      .onChange(of: messages.count + pending.count) { _, _ in
        withAnimation { reader.scrollTo("bottom", anchor: .bottom) }
      }
    }
    // Not in the scroll view: it opens at the newest message, so a long thread would hide this.
    .safeAreaInset(edge: .top) {
      VStack(spacing: 0) {
        if let key {
          // #878: the ask whose bead this thread is, pinned above the links.
          ChatDecisionSlot(
            decisions: decisions, ask: ask, line: decisions.line(on: key), voice: voice, logger: logger,
            bodyCap: ChatDecisions.threadCardBodyCap(threadHeight: threadHeight).map { CGFloat($0) },
            dismissKeyboard: compact ? dismissComposer : nil
          )
          ThreadChipsLine(chips: chat.headerChips(key))
          ThreadLinksStrip(chat: chat, thread: key, links: chat.withStates(chat.rowLinks[key] ?? []))
        }
        if let problem = chat.archiveProblem {
          BugProblemView(
            problem: .grabber(problem, context: "ChatThreadView.archive", extra: ["cockpit": .string(chat.cockpit)]),
            logger: logger
          )
          .padding(.horizontal, 12)
          .background(Color(.systemGroupedBackground))
        }
        if let reactionProblem {
          BugProblemView(problem: reactionProblem, logger: logger)
            .padding(.horizontal, 12)
            .background(Color(.systemGroupedBackground))
        }
        if let moveProblem {
          BugProblemView(problem: moveProblem, logger: logger)
            .padding(.horizontal, 12)
            .background(Color(.systemGroupedBackground))
        }
        if let boardProblem {
          BugProblemView(problem: boardProblem, logger: logger)
            .padding(.horizontal, 12)
            .background(Color(.systemGroupedBackground))
        }
      }
    }
    .safeAreaInset(edge: .bottom) {
      ComposeBar(
        chat: chat, voice: voice, thread: barKey, target: target, answeredBy: answeredBy, logger: logger, first: first,
        quoting: $quoting, hideMicPicker: compact,
        place: ChatDrafts.place(sent: newThread.sent, target: target),
        firstMessages: Set(messages.map(\.id) + pending.map(\.id)), focused: $composerFocused
      ) {
        newThread.send(at: target)
      }
    }
    .onGeometryChange(for: CGFloat.self) {
      $0.size.height
    } action: {
      threadHeight = $0
    }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
      guard let screen = note.object as? UIScreen,
        let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
      else { return }
      let overlap = screen.bounds.intersection(frame)
      let shortcutBarAllowance: CGFloat = 80
      softwareKeyboardVisible = !overlap.isNull && overlap.height > shortcutBarAllowance
    }
    .onChange(of: compact) { _, now in
      guard let key else { return }
      chat.logAction("decision_composer_layout", ["thread": key, "compact": now])
      #if targetEnvironment(simulator)
        if now, isComposerDismissHook(ask?.id) { dismissComposer() }
      #endif
    }
    #if targetEnvironment(simulator)
      .task(id: ask?.id) {
        if isComposerDismissHook(ask?.id) { composerFocused = true }
      }
    #endif
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if let board = threadBoard {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            openBoard(board)
          } label: {
            Label(lookingForBoard ? "Looking for the board…" : "Board", systemImage: "pencil.and.scribble")
              .labelStyle(.titleAndIcon)
          }
          .disabled(lookingForBoard)
          .accessibilityIdentifier("chat-thread-board")
        }
      }
      if let key, let action = chat.threads.first(where: { $0.key == key }).flatMap(ChatArchiveAction.menu) {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            if action == .unarchive {
              Button("Unarchive chat", systemImage: "tray.and.arrow.up") {
                Task { await chat.setArchived(key, false, from: "menu") }
              }
            } else {
              Button("Archive chat", systemImage: "archivebox") {
                Task { await chat.setArchived(key, true, from: "menu") }
                dismiss()
              }
            }
          } label: {
            Label("More", systemImage: "ellipsis.circle")
          }
          .accessibilityIdentifier("chat-thread-more")
        }
      }
    }
    // No identifier on the whole screen: SwiftUI hands it down over a contained element's own, and the decision
    // card's `decision-card-<id>` read as `chat-thread` (#878, on the simulator).
    .onAppear {
      under.appeared(screenID)
      if fixedKey == nil { chat.newChatScreen(screenID, shown: true, landed: key) }
      chat.trace("thread appeared", ["key": key ?? "new"])
      if let key { chat.open(key, screen: screenID, inChat: !under.inWhiteboard) }
    }
    .onDisappear {
      if fixedKey == nil { chat.newChatScreen(screenID, shown: false, landed: key) }
      chat.trace("thread left", ["key": key ?? "new"])
      if let key { chat.close(key, screen: screenID) }
      chat.viewGone()
      under.left(screenID)
    }
    // A new chat becomes its thread once the Cockpit has the first message: the same screen, now live.
    .onChange(of: first?.chatThread) { _, thread in
      if let landed = newThread.firstMoved(to: thread) {
        chat.open(landed, screen: screenID, inChat: !under.inWhiteboard)
      }
    }
    .onChange(of: messages.last?.id, initial: true) { runHoldHook() }
    .navigationDestination(item: $jumpTo) { target in
      ChatThreadView(
        chat: chat, voice: voice, key: target, title: chat.title(of: target), logger: logger, under: under)
    }
    .navigationDestination(item: $boardJump) { jump in
      if let screen = chat.boardScreen(jump.board, key, under) { screen }
    }
    .environment(\.jumpToBoard, { board, from in go(toBoard: board, from: from) })
    // Story 744: an Inbox chip, in a bubble or the strip above, opens its thread here; any other link as ever.
    .environment(\.openURL, OpenURLAction(handler: openInApp))
    .chatTextSize()
  }

  private func dismissComposer() { composerFocused = false }

  #if targetEnvironment(simulator)
    private func isComposerDismissHook(_ ask: String?) -> Bool {
      guard let ask else { return false }
      return ProcessInfo.processInfo.environment["GRABBER_CHAT_DECISION_DISMISS"] == ask
    }
  #endif

  /// #1091, story 1125: the board this thread belongs to, for *Board* in the bar.
  private var threadBoard: ChatThreadBoard? {
    ChatThreadBoard.find(thread: key, messages: messages, deviceThreads: WhiteboardThreads().all())
  }

  /// Stories 1122, 1123: iCloud is asked first, as for a picture's *Jump to board*; a board that can't open says why here.
  private func openBoard(_ found: ChatThreadBoard) {
    // Story 569 (#1454): a web ink board's page opens in the browser; iCloud never has it.
    if let web = WebInkBoard(board: found.board) {
      boardProblem = nil
      Task { boardProblem = await chat.openWebBoard(web, "thread_board") }
      return
    }
    lookingForBoard = true
    boardProblem = nil
    let started = ProcessInfo.processInfo.systemUptime
    Task {
      let problem = await chat.findBoard(found.board, "ChatThreadView.openBoard")
      lookingForBoard = false
      logger(
        "ui",
        [
          "action": "thread_open_board", "thread": .string(key ?? ""), "board": .string(found.board),
          "via": .string(found.source.rawValue), "found": .string(problem == nil ? "yes" : "no"),
          "ms": .int(Int((ProcessInfo.processInfo.systemUptime - started) * 1000)),
        ])
      boardProblem = problem
      if problem == nil { go(toBoard: found.board, from: "thread_board") }
    }
  }

  /// Bead context-grabber-dbku: a found board slides in over this thread, or, when it is the board this thread was
  /// slid over, this thread goes back to it; a board open elsewhere is brought forward as a link brings it.
  private func go(toBoard board: String, from: String) {
    let how = BoardChatJump.how(
      .board(board), cameFrom: cameFromBoard.map(BoardChatJump.Target.board),
      openElsewhere: chat.boardOpenElsewhere(board))
    logger(
      "jump",
      [
        "from": .string(from), "thread": .string(key ?? ""), "to": "board", "board": .string(board),
        "how": .string(how.rawValue), "through_list": .bool(how.throughList),
      ])
    switch how {
    case .wentBack: dismiss()
    case .broughtForward: chat.openBoard(board)
    case .slidIn: boardJump = BoardJump(board: board)
    }
  }

  /// Story 744: a Cockpit thread the list knows opens here, an unknown one on the Cockpit; any other link as before.
  private func openInApp(_ url: URL) -> OpenURLAction.Result {
    guard let jump = ChatCockpitLink.jump(url, from: key, known: Set(chat.threads.map(\.key))) else {
      return .systemAction
    }
    switch jump {
    case .here:
      chat.logAction("cockpit_link", ["thread": key ?? "", "opened": "here"])
      return .handled
    case .thread(let target):
      chat.logAction("cockpit_link", ["thread": key ?? "", "opened": "app"])
      jumpTo = target
      return .handled
    case .web(let page):
      chat.logAction("cockpit_link", ["thread": key ?? "", "opened": "browser"])
      return .systemAction(page)
    }
  }

  private func runHoldHook() {
    guard let choice = holdHook.flatMap(ChatHold.init(hook:)) else { return }
    let mine = choice == .sendToNewChat
    guard let message = messages.last(where: { $0.fromIgor == mine && !$0.isSystem }) else { return }
    holdHook = nil
    switch choice {
    case .quote: quote(message)
    case .copy: copy(message)
    case .react(let reaction): react(reaction, to: message)
    case .sendToNewChat: sendToNewChat(message)
    }
  }

  private func quote(_ message: ChatMessage) {
    quoting = message
    logHeld("quote", message)
  }

  private func copy(_ message: ChatMessage) {
    UIPasteboard.general.string = message.text
    logHeld("copy", message)
  }

  private func logHeld(_ action: String, _ message: ChatMessage) {
    guard let key else { return }
    chat.logAction(action, ["thread": key, "message": message.id])
  }

  /// Send to new chat (context-grabber-9yo): the message moves to a chat of its own, which opens over this one. A
  /// refusal leaves it here and says why.
  private func sendToNewChat(_ message: ChatMessage) {
    guard let key else { return }
    Task {
      switch await chat.sendToNewChat(message, from: key) {
      case .moved(let thread, _):
        moveProblem = nil
        jumpTo = thread
      case .refused(let why):
        moveProblem = .grabber(
          ChatMove.problem(why), context: "ChatThreadView.sendToNewChat",
          extra: ["thread": .string(key), "message": .string(message.id), "cockpit": .string(chat.cockpit)])
      case nil: break
      }
    }
  }

  /// The old chat's *Moved to a new chat* line: its new chat, over this one.
  private func openMoved(_ thread: String) {
    chat.logAction("moved_link", ["thread": key ?? "", "to": thread])
    jumpTo = thread
  }

  /// Yes or No, sent at once as an ordinary message (#629). The bar's draft is left alone.
  private func react(_ reaction: ChatReaction, to message: ChatMessage) {
    guard let key else { return }
    // Something still on its way is newer than anything the Cockpit shows.
    let newest = pending.isEmpty && messages.last(where: { !$0.isSystem })?.id == message.id
    var draft = InboxDraft()
    draft.text = reaction.text(answering: message, newest: newest)
    do {
      try chat.send(&draft, thread: key)
      reactionProblem = nil
      chat.logAction(
        "reaction", ["reaction": reaction.rawValue, "thread": key, "message": message.id, "newest": newest])
    } catch {
      reactionProblem = .grabber(
        "Your \(reaction.label) could not be kept on the phone: \(error.localizedDescription)",
        context: "ChatThreadView.react",
        extra: ["thread": .string(key), "message": .string(message.id), "reaction": .string(reaction.rawValue)])
      chat.logReactionFailure(error, reaction: reaction, thread: key, message: message.id)
    }
  }
}
