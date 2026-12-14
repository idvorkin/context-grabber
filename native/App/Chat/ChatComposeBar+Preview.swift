//  Previews of the bar under a thread on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("Compose bar") {
    @Previewable @State var quoting: ChatMessage?
    @Previewable @FocusState var focused: Bool
    VStack {
      Spacer()
      ComposeBar(
        chat: PreviewFixtures.chat, voice: PreviewFixtures.voice, thread: "igor2-88g.1801",
        target: .thread("igor2-88g.1801"), answeredBy: "Larry", logger: PreviewFixtures.logger, first: nil,
        quoting: $quoting, hideMicPicker: false, place: .thread("igor2-88g.1801"), focused: $focused)
    }
  }
#endif
