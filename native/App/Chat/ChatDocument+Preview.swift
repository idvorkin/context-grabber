//  Previews of a document in a thread on PreviewFixtures' offline data (TESTING.md, rung 1.7). Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  #Preview("A PDF in a thread") {
    ChatDocument(
      url: URL(string: PreviewCockpit.address + "/files/notes.pdf") ?? URL(fileURLWithPath: "/"), ref: "notes.pdf",
      name: "notes.pdf", localName: "notes.pdf", ext: "pdf", label: "PDF", message: "m1",
      logger: PreviewFixtures.logger
    )
    .padding()
  }
#endif
