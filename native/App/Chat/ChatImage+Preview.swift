//  Previews of a picture in a thread on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("A picture that can't load") {
    ChatImage(
      url: URL(string: PreviewCockpit.address + "/files/board.png") ?? URL(fileURLWithPath: "/"), message: "m1",
      board: "board-603", chat: PreviewFixtures.chat, logger: PreviewFixtures.logger
    )
    .padding()
  }
#endif
