//  Previews of Earlier shares on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("Earlier shares") {
    NavigationStack {
      EarlierSharesView(inbox: PreviewFixtures.inbox, logger: PreviewFixtures.logger)
    }
  }
#endif
