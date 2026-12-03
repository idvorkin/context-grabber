//  Stories 1794–1797 (bead context-grabber-0gon): a chat's bar takes its unsent words back when it comes up and keeps
//  them as they change.

import ContextCore
import SwiftUI

struct ChatDraftKeeping: ViewModifier {
  @Binding var text: String
  let place: ChatDrafts.Place
  let firstMessages: Set<String>
  /// A recording is writing this bar; nothing is put back under it.
  let recording: Bool
  /// Words about to be put in the bar, so they are not read as typing that ends in a Return.
  let willWrite: (String) -> Void
  let chat: ChatModel
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content
      .onAppear {
        ChatDraftStore.shared.problem = { [chat] error in
          chat.logAction("draft_not_kept", ["message": "\((error as NSError).domain) \((error as NSError).code)"])
        }
        if text.isEmpty { take() }
      }
      .onChange(of: text) { _, new in ChatDraftStore.shared.set(new, at: place) }
      .onChange(of: place) { old, new in
        put(ChatDraftStore.shared.moved(from: old, to: new, words: text))
      }
      .onChange(of: firstMessages) { _, _ in
        if text.isEmpty { take() }
      }
      .onChange(of: scenePhase) { _, phase in
        if phase != .active { ChatDraftStore.shared.write() }
      }
      .onDisappear { ChatDraftStore.shared.write() }
  }

  private func take() { put(ChatDraftStore.shared.text(at: place, firstMessages: firstMessages)) }

  private func put(_ words: String) {
    guard words != text, !recording else { return }
    willWrite(words)
    text = words
  }
}
