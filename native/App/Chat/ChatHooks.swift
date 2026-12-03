//  Chat's launch hooks (docs/TESTING.md); `ChatSendHook` in ContextCore reads the two with a grammar. What a Chat
//  screen taps by itself once it shows is `LaunchHooks.current.chat`, read where it happens.

import ContextCore
import Foundation
import SwiftUI

extension AppModel {
  /// Chat: "<thread>|<text>" written in that thread as the compose bar would ("new|<text>" starts one).
  func runChatSendHook(_ hook: ChatSendHook) {
    var draft = InboxDraft()
    draft.text = hook.body
    do {
      try chat.send(&draft, thread: hook.thread)
    } catch {
      log.event("error", ["where": "chat_hook", "message": "\(error)"])
    }
  }

  /// #633: "<thread>|<path>" attached and sent as the bar would; the document picker can't be driven from a script.
  func runChatSendFileHook(_ hook: ChatSendHook) {
    do {
      var draft = InboxDraft()
      if case .file(let file) = try ChatFile.read(URL(fileURLWithPath: hook.body)) { draft.file = file }
      try chat.send(&draft, thread: hook.thread)
    } catch let problem as ChatFile.Problem {
      log.event("error", problem.logFields.merging(["where": "chat_hook"]) { _, new in new })
    } catch {
      log.event("error", ["where": "chat_hook", "message": "\(error)"])
    }
  }

  /// Story 489: every refused file sent again, as a tap on its Send again would.
  func runChatSendAgainHook() {
    inbox.reload()
    for item in inbox.items where item.canSendAgain { inbox.sendAgain(item) }
  }

  /// #536: Chat with its + already tapped, a new thread on screen; #637: `voice`, the button beside it.
  func runChatNewHook(voice: Bool) { newChat(from: "hook", voice: voice) }

  /// Chat on a new empty chat, as its + (or the mic beside it) would: the hook, the Mac's New Chat
  /// (#745), and the home screen's + (#1604).
  /// `root` (story 579, the home screen's +): with Chat not already up, the new chat is Chat's first screen, so Back
  /// from it is the home screen, never the list. Chat in a window of its own keeps its list. Any new chat asked for while
  /// that one is up stays in its place.
  func newChat(from source: String, voice: Bool = false, root: Bool = false) {
    let asRoot = !windowHolding(.chat) && (showInbox ? chat.newChatAtRoot : root)
    openInbox(from: source, newChatFirst: asRoot)
    chat.openNewChat(from: source, voice: voice, direct: !asRoot, root: asRoot)
  }

  /// Story 1714: one ask's card, with Chat brought up under it (never the list first).
  func openAsk(_ id: String, from source: String) {
    openInbox(from: source)
    chat.openAsk(id, from: source)
  }

  /// Stories 1782–1785: a tap on the Larry widget, in one update with no animation, so what it names is what comes up.
  func openLarryWidget(_ target: LarryWidgetTarget, from source: String) {
    var instant = Transaction()
    instant.disablesAnimations = true
    withTransaction(instant) {
      switch target {
      case .list:
        openInbox(from: source)
        chat.showList()
      case .newChat:
        chat.linkDecisions = false
        newChat(from: source)
      case .decisions:
        openInbox(from: source)
        chat.openDecisions(from: source)
      case .ask(let id): openAsk(id, from: source)
      case .chat(let thread): openWidgetChat(thread, from: source)
      }
    }
  }

  /// The chat already on screen, in the home window or Chat's own, stays as it is with what is being written in it.
  private func openWidgetChat(_ thread: String, from source: String) {
    if chat.openThread == thread, showInbox || windowHolding(.chat) {
      log.event("ui", ["action": "open_chat", "from": source, "thread": thread, "already": true])
      _ = bringForward(.chat, from: source)
      return
    }
    chat.linkDecisions = false
    chat.linkAsk = nil
    openInbox(from: source, thread: thread)
  }

  /// #745, stories 734-735: whether the Mac's New Chat can open one without closing what is in front.
  var newChatLive: Bool {
    MacGoMenu.newChatLive(
      homeInFront: homeInFront, chatInFront: screens.named == .chat && !reporter.flow.isPresented,
      chatHasWindow: windowHolding(.chat))
  }
}
