//  Previews of one thread on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("New chat") {
    NavigationStack {
      ChatThreadView(newChat: PreviewFixtures.chat, voice: PreviewFixtures.voice, logger: PreviewFixtures.logger)
    }
  }
#endif
