//  ChatModel: Writing and Chat's screens: an ask, Decisions, the list, the + and sending.

import ContextCore
import Foundation
import SwiftUI
import UserNotifications

extension ChatModel {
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

  func askForNotificationsOnce() {
    guard database.setting(Self.askedKey) == nil else { return }
    database.setSetting(Self.askedKey, "1")
    Task { [log] in
      let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]))
      log.event("chat", ["action": "notifications_asked", "granted": granted ?? false])
    }
  }
}
