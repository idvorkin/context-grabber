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
  func newChat(from source: String, voice: Bool = false, root: Bool = false, fromWidget: Bool = false) {
    let asRoot = !windowHolding(.chat) && (showInbox ? chat.newChatAtRoot : root)
    openInbox(from: source, newChatFirst: asRoot, fromWidget: fromWidget)
    chat.openNewChat(from: source, voice: voice, direct: !asRoot, root: asRoot)
  }

  /// Story 1714: one ask's card, with Chat brought up under it (never the list first).
  func openAsk(_ id: String, from source: String, fromWidget: Bool = false) {
    openInbox(from: source, fromWidget: fromWidget)
    chat.openAsk(id, from: source)
  }

  /// Stories 1782–1785, 2011: a tap on the Larry widget, in one update with no animation, so what it names is what
  /// comes up.
  /// Unless that is already in front in Chat, Chat's stack is built again under it, so nothing left open covers it.
  func openLarryWidget(_ target: LarryWidgetTarget, from source: String) {
    var instant = Transaction()
    instant.disablesAnimations = true
    chat.trace("tap: \(target.word)", ["id": target.id ?? ""])
    #if DEBUG
      Task { @MainActor [weak self] in
        for ms in [50, 150, 400, 1000] {
          try? await Task.sleep(for: .milliseconds(ms))
          self?.chat.trace("after \(ms) ms")
        }
      }
    #endif
    withTransaction(instant) {
      let inFront = widgetTargetInFront(target)
      chat.trace("in front: \(inFront)")
      let wasThread = chat.linkThread
      if !inFront { chat.showList() }
      switch target {
      case .newChat: newChat(from: source, fromWidget: true)
      case .ask(let id): openAsk(id, from: source, fromWidget: true)
      case .list, .decisions, .chat:
        if inFront {
          log.event(
            "ui", ["action": "larry_widget_tap", "from": source, "thread": chat.openThread ?? "", "already": true])
          _ = bringChatForward(from: source, fromWidget: true)
          return
        }
        if case .chat(let thread) = target {
          guard wasThread == thread else { return openInbox(from: source, thread: thread, fromWidget: true) }
          // The same chat under something it opened (another chat, a board): set again in this update, the state
          // wouldn't change and what covers it would stay. It closes here and opens next turn (bead
          // context-grabber-ght3).
          Task { @MainActor [weak self] in
            await Task.yield()
            var again = Transaction()
            again.disablesAnimations = true
            withTransaction(again) { self?.openInbox(from: source, thread: thread, fromWidget: true) }
            self?.chat.trace("reopened", ["key": thread])
          }
          return
        }
        openInbox(from: source, fromWidget: true)
        if target == .decisions { chat.openDecisions(from: source) }
      }
    }
  }

  /// What is in front stays as it is: the list's search and ticks, what is being written in a chat or a new chat. A
  /// decision's card in front becomes the one asked for, in place. A chat slid in over a whiteboard is not Chat's.
  private func widgetTargetInFront(_ target: LarryWidgetTarget) -> Bool {
    guard showInbox || windowHolding(.chat) else { return false }
    switch target {
    case .list: return chat.listInFront
    case .newChat: return chat.newChatOnScreen.isUp
    case .decisions: return chat.decisionsScreen.isUp
    case .ask: return chat.askOnScreen != nil
    case .chat(let thread): return chat.showsInChat(thread)
    }
  }

  /// #745, stories 734-735: whether the Mac's New Chat can open one without closing what is in front.
  var newChatLive: Bool {
    MacGoMenu.newChatLive(
      homeInFront: homeInFront, chatInFront: screens.named == .chat && !reporter.flow.isPresented,
      chatHasWindow: windowHolding(.chat))
  }
}
