import BugKit
import SwiftUI

/// Chat's first screen on the home screen's stack: the list, or (story 579, bead context-grabber-b639) the home
/// screen's new chat with no list under it, so Back from it is the home screen.
struct ChatFirstScreen: View {
  @ObservedObject var chat: ChatModel
  let voice: ChatVoiceModel
  let logger: BugLogger

  var body: some View {
    if chat.newChatAtRoot {
      ChatThreadView(newChat: chat, voice: voice, logger: logger).id(chat.newChatID)
    } else {
      ChatListView(chat: chat, voice: voice, logger: logger).id(chat.listVisit)
    }
  }
}
