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
  /// Whether this screen's own read has finished, so "not open" isn't said before the asks came back.
  @State private var read = false

  init(chat: ChatModel, id: String, voice: ChatVoiceModel, logger: @escaping BugLogger) {
    self.chat = chat
    self.decisions = chat.decisions
    self.id = id
    self.voice = voice
    self.logger = logger
  }

  private var ask: ChatAsk? { decisions.shown.first { $0.id == id } }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        AskPushWaitingNote()
        if let ask {
          ChatDecisionFoldable(decisions: decisions, ask: ask, place: "alert", voice: voice, logger: logger)
          NavigationLink {
            ChatThreadView(chat: chat, voice: voice, key: ask.chatToOpen, title: ask.title, logger: logger)
              .onAppear { decisions.openedChat(ask) }
          } label: {
            Label("Open chat", systemImage: "bubble.left.and.bubble.right").font(.footnote)
          }
          .accessibilityIdentifier("ask-open-chat")
          .padding(.leading, 12)
        } else if let problem = decisions.readProblem, read {
          BugProblemView(
            problem: .grabber(
              problem, context: "ChatAskScreen.refresh",
              extra: ["ask": .string(id), "cockpit": .string(chat.cockpit)]),
            logger: logger)
          Button("Retry") { Task { await load(reason: "ask_retry") } }
            .accessibilityIdentifier("ask-retry")
        } else if read {
          notOpen
        } else {
          ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
            .accessibilityIdentifier("ask-loading")
        }
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 8)
    }
    .background(Color(.systemGroupedBackground))
    .navigationTitle("Decision")
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("ask-screen")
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
      NavigationLink {
        ChatDecisionsView(chat: chat, voice: voice, logger: logger)
      } label: {
        Label("Decisions", systemImage: "questionmark.bubble")
      }
      .accessibilityIdentifier("ask-decisions")
    }
  }

  private func load(reason: String) async {
    await decisions.refresh(reason: reason)
    read = true
    chat.logAction(
      "ask_screen",
      ["ask": id, "found": ask != nil, "problem": decisions.readProblem != nil, "reason": reason])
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
