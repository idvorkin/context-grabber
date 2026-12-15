//  The call screen's previews (story 082): calling, live (speaking, listening, sent, not heard yet and heard: stories
//  216, 332, 1837), muted, an ended call with its copyable error, and idle, on
//  fixture snapshots that never dial, open the mic or reach the bridge. Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  @MainActor
  enum CallPreviews {
    /// The live line's states (stories 084, 216, 332, 1837): what Igor's last row is while the call is live.
    enum Turn { case speaking, listening, sent, unheard, heard }

    static func model(
      _ state: CallState, muted: Bool = false, endedReason: String? = nil, turn: Turn = .speaking
    ) -> CallModel {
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
        ]
        let line = "Are you still there? I asked about the four of hearts."
        switch turn {
        case .speaking: snap.captions.append(CaptionRow(id: 4, who: .igor, text: "So", pending: true))
        case .listening: break
        case .sent: snap.captions.append(CaptionRow(id: 4, who: .igor, text: line, pending: true, sent: true))
        case .unheard:
          snap.captions.append(CaptionRow(id: 4, who: .igor, text: line, pending: true, sent: true, unheard: true))
        case .heard: snap.captions.append(CaptionRow(id: 4, who: .igor, text: line, pending: false, heard: true))
        }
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
  #Preview("Live, listening") { CallPreviews.screen(CallPreviews.model(.live, turn: .listening)) }
  #Preview("Live, sent") { CallPreviews.screen(CallPreviews.model(.live, turn: .sent)) }
  #Preview("Live, not heard yet") { CallPreviews.screen(CallPreviews.model(.live, turn: .unheard)) }
  #Preview("Live, heard") { CallPreviews.screen(CallPreviews.model(.live, turn: .heard)) }
  #Preview("Live, muted") { CallPreviews.screen(CallPreviews.model(.live, muted: true)) }
  #Preview("Calling") { CallPreviews.screen(CallPreviews.model(.connecting)) }
  #Preview("Ended with an error (error on purpose)") {
    CallPreviews.screen(CallPreviews.model(.ended, endedReason: "the bridge closed the line (1006)"))
  }
  #Preview("Idle") { CallPreviews.screen(CallPreviews.model(.idle)) }
#endif
