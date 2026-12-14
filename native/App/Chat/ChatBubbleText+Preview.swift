//  Previews of a message's words on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("Words with a link and a table") {
    BubbleText(
      text: """
        Deployed **a82a7722**, see https://example.invalid/builds for the ipa.

        | Device | Build |
        |---|---|
        | iPhone | 4391 |
        | iPad | 4388 |
        """,
      chat: PreviewFixtures.chat, thread: "igor2-88g.1801"
    )
    .padding()
  }
#endif
