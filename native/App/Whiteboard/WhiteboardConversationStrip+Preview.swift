//  Previews of the whiteboard's chrome (bead context-grabber-l4ly): the problem row above a board, once for an ordinary
//  failure and once for Larry not answering, with its Dismiss. The board, its menus and its note need a live board model
//  and PaperKit, so they have none; the question cards have theirs in WhiteboardQuestionLooks+Preview.swift. Render with
//  `just render-preview App/Whiteboard/WhiteboardConversationStrip+Preview.swift [out.png] [index]`. Debug only.

#if DEBUG
  import BugKit
  import ContextCore
  import SwiftUI

  #Preview("Board problem row: a board that didn't save (error on purpose)") {
    WhiteboardProblemRow(
      problem: .grabber(
        "The board couldn't be saved: the disk is full.", context: "WhiteboardView.save", autoFile: false),
      logger: PreviewFixtures.logger, dismissSilence: {}, retryLarry: {}, dismissStuck: {}
    )
    .padding()
  }

  #Preview("Board problem row: Larry didn't answer (error on purpose)") {
    WhiteboardProblemRow(
      problem: .grabber(
        "Larry didn't answer", context: WhiteboardLarryClock.DidntAnswer.context, autoFile: false),
      logger: PreviewFixtures.logger, dismissSilence: {}, retryLarry: {}, dismissStuck: {}
    )
    .padding()
  }
#endif
