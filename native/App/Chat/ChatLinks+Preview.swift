//  Previews of a thread's links on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("Links: chips, strip and a row's links") {
    let links = ChatLinks.inThread(PreviewFixtures.messages)
    VStack(alignment: .leading, spacing: 16) {
      ThreadChipsLine(chips: PreviewFixtures.threads.flatMap(\.chips))
      ThreadLinksStrip(chat: PreviewFixtures.chat, thread: "igor2-88g.1801", links: links)
      RowLinks(chat: PreviewFixtures.chat, thread: "igor2-88g.1801", links: links)
      ForEach(links) { link in LinkChip(link: link, open: {}) }
    }
    .padding()
  }
#endif
