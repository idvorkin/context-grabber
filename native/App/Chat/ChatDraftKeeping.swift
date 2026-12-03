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
  @State private var appeared = false

  func body(content: Content) -> some View {
    content
      .onAppear {
        // Covered, its words may have been sent or changed in another bar on the same chat.
        if text.isEmpty || appeared { take() }
        appeared = true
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

  private func take() {
    if let words = chat.keptWords(at: place, firstMessages: firstMessages) { put(words) }
  }

  private func put(_ words: String) {
    guard words != text, !recording else { return }
    willWrite(words)
    text = words
  }
}

extension ChatModel {
  func keptWords(at place: ChatDrafts.Place, firstMessages: Set<String> = []) -> String? {
    ChatDraftStore.shared.take(
      at: place, firstMessages: firstMessages,
      refused: Set(inbox.items.filter { $0.status == .refused }.map(\.id)))
  }
}
