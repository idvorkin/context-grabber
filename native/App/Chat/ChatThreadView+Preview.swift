//  Previews of one thread on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("New chat") {
    NavigationStack {
      ChatThreadView(newChat: PreviewFixtures.chat, voice: PreviewFixtures.voice, logger: PreviewFixtures.logger)
    }
  }
  // Bead context-grabber-l4ly: Larry's thread on the fixture messages, and the same thread with no Cockpit address.
  #Preview("Chat thread: Larry") {
    PreviewFixtures.seedThreadCopy("igor2-88g.1620")
    return NavigationStack {
      ChatThreadView(
        chat: PreviewFixtures.chat, voice: PreviewFixtures.voice, key: "igor2-88g.1620", title: "Larry",
        logger: PreviewFixtures.logger)
    }
  }

  #Preview("Chat thread: no Cockpit (error on purpose)") {
    NavigationStack {
      ChatThreadView(
        chat: PreviewFixtures.brokenChat, voice: PreviewFixtures.voice, key: "igor2-88g.1620", title: "Larry",
        logger: PreviewFixtures.logger)
    }
  }
#endif
