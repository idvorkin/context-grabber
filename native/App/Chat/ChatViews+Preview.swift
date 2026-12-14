//  Previews of the chat list on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("Chat list, dark") {
    NavigationStack {
      ChatListView(chat: PreviewFixtures.chat, voice: PreviewFixtures.voice, logger: PreviewFixtures.logger)
    }
    .preferredColorScheme(.dark)
  }
#endif
