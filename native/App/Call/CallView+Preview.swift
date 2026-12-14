//  The call screen's previews (story 082): calling, live, muted, an ended call with its copyable error, and idle, on
//  fixture snapshots that never dial, open the mic or reach the bridge. Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  @MainActor
  enum CallPreviews {
    static func model(_ state: CallState, muted: Bool = false, endedReason: String? = nil) -> CallModel {
      let call = CallModel(
        log: PreviewFixtures.log, database: PreviewFixtures.database, environment: [:], offline: true)
      var snap = CallSnapshot()
      snap.state = state
      snap.backend = .default
      snap.muted = muted
      snap.startedAt = Date().timeIntervalSince1970 * 1000 - 77_000
      if state == .live || state == .ended {
        snap.captions = [
          CaptionRow(id: 1, who: .larry, text: "Card drill. Ready when you are. Fourteen.", pending: false),
          CaptionRow(id: 2, who: .igor, text: "Seven of clubs, then the jack.", pending: false, heard: true),
          CaptionRow(id: 3, who: .larry, text: "Good. Next: the four of hearts.", pending: false),
          CaptionRow(id: 4, who: .igor, text: "So", pending: true),
        ]
      }
      if state == .ended {
        snap.endedReason = endedReason
        snap.endedBadly = endedReason != nil
      }
      call.showForPreview(snap, route: "iPhone Microphone · Speaker", level: muted ? 0 : 0.6)
      return call
    }

    static func screen(_ call: CallModel) -> some View {
      CallView(call: call, onDone: {}, onOpenThread: { _ in })
    }
  }

  #Preview("Live") { CallPreviews.screen(CallPreviews.model(.live)) }
  #Preview("Live, muted") { CallPreviews.screen(CallPreviews.model(.live, muted: true)) }
  #Preview("Calling") { CallPreviews.screen(CallPreviews.model(.connecting)) }
  #Preview("Ended with an error (error on purpose)") {
    CallPreviews.screen(CallPreviews.model(.ended, endedReason: "the bridge closed the line (1006)"))
  }
  #Preview("Idle") { CallPreviews.screen(CallPreviews.model(.idle)) }
#endif
