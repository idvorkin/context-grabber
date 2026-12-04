//  Story 1714 (spec 2026-12-01-ask-notifications-design.md, Decision): the screen a "New decision" alert's tap, or
//  `grabbernative://ask?id=<id>`, opens first. It reads the asks fresh and shows that ask's card, answerable here.
//  An ask no longer open says so and offers Decisions; an unreachable Cockpit is a copyable error with Retry.

import BugKit
import ContextCore
import SwiftUI

struct ChatAskScreen: View {
  @ObservedObject var chat: ChatModel
  @ObservedObject var decisions: ChatDecisionsModel
  let id: String
  let voice: ChatVoiceModel
  let logger: BugLogger
  @State private var screenID = UUID().uuidString
  /// Whether this screen's own read has finished, however it went.
  @State private var finished = false
  /// Whether the Cockpit answered it: only then can an ask that isn't there be called not open.
  @State private var answered = false

  init(chat: ChatModel, id: String, voice: ChatVoiceModel, logger: @escaping BugLogger) {
    self.chat = chat
    self.decisions = chat.decisions
    self.id = id
    self.voice = voice
    self.logger = logger
  }

  private var ask: ChatAsk? { decisions.shown.first { $0.id == id } }

  /// Why the ask can't be shown or called not open, once the read has finished.
  private var problem: String? {
    guard decisions.reachable else {
      return "Could not read this decision: "
        + (chat.cockpit == ChatCockpit.nowhere ? ChatCockpit.noAddress : "the phone is offline")
    }
    if let problem = decisions.readProblem { return problem }
    if answered || decisions.card(id).line != nil { return nil }
    return "Could not read this decision: the read didn't finish"
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        AskPushWaitingNote()
        if let ask {
          ChatDecisionFoldable(
            decisions: decisions, ask: ask, place: "alert", voice: voice, logger: logger, dismissKeyboard: nil
          )
          .id(ask.id)
          Button {
            decisions.openedChat(ask)
            chat.askChat = ChatOpened(key: ask.chatToOpen, title: ask.title)
          } label: {
            Label("Open chat", systemImage: "bubble.left.and.bubble.right").font(.footnote)
          }
          .accessibilityIdentifier("ask-open-chat")
          .padding(.leading, 12)
        } else if !finished {
          ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
            .accessibilityIdentifier("ask-loading")
        } else if let problem {
          BugProblemView(
            problem: .grabber(
              problem, context: "ChatAskScreen.refresh",
              extra: ["ask": .string(id), "cockpit": .string(chat.cockpit)]),
            logger: logger)
          Button("Retry") { Task { await load(reason: "ask_retry") } }
            .accessibilityIdentifier("ask-retry")
        } else {
          notOpen
        }
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 8)
    }
    .background(Color(.systemGroupedBackground))
    .navigationTitle("Decision")
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("ask-screen")
    // Bead context-grabber-ght3: what this card opens, as state, so a widget tap can close it.
    .navigationDestination(
      isPresented: Binding(get: { chat.askChat != nil }, set: { if !$0 { chat.askChat = nil } })
    ) {
      if let open = chat.askChat {
        ChatThreadView(chat: chat, voice: voice, key: open.key, title: open.title, logger: logger).id(open.key)
      }
    }
    .navigationDestination(isPresented: $chat.askDecisions) {
      ChatDecisionsView(chat: chat, voice: voice, logger: logger)
    }
    .onAppear { chat.askScreen.appeared(screenID) }
    .onDisappear { _ = chat.askScreen.left(screenID) }
    .task(id: id) { await load(reason: "ask") }
    .refreshable { await load(reason: "ask_pull") }
    .chatTextSize()
  }

  /// The ask has been answered, closed or snoozed since the alert, or never reached this Cockpit.
  @ViewBuilder private var notOpen: some View {
    VStack(alignment: .leading, spacing: 10) {
      Label("This decision isn't open any more.", systemImage: "checkmark.circle")
        .font(.headline)
        .accessibilityIdentifier("ask-not-open")
      if let line = decisions.card(id).line { ChatDecisionLine(text: line) }
      Button {
        chat.askDecisions = true
      } label: {
        Label("Decisions", systemImage: "questionmark.bubble")
      }
      .accessibilityIdentifier("ask-decisions")
    }
  }

  private func load(reason: String) async {
    if reason == "ask" {
      finished = false
      answered = false
    }
    let fresh = await decisions.refresh(reason: reason)
    guard !Task.isCancelled else { return }
    if fresh { answered = true }
    finished = true
    chat.logAction(
      "ask_screen",
      ["ask": id, "found": ask != nil, "problem": ask == nil && problem != nil, "reason": reason])
  }
}

/// Story 1715: while this install waits for Igor's approval, Decisions and an ask's card say so.
struct AskPushWaitingNote: View {
  @ObservedObject var registrar = AskPushRegistrar.shared

  var body: some View {
    if let note = registrar.waitingNote {
      Label(note, systemImage: "bell.badge")
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("push-waiting")
    }
  }
}
