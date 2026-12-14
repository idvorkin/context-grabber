//  Previews of the bar's microphone on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("Mic button and picker") {
    VStack(spacing: 16) {
      MicButton(voice: PreviewFixtures.voice, thread: "igor2-88g.1801", draft: "")
      MicPicker(voice: PreviewFixtures.voice)
    }
    .padding()
  }
#endif
