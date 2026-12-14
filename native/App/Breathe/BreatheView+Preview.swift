//  Previews of Box breathing (bead context-grabber-l4ly): the setup screen on a model of its own, and the four ring
//  styles at one point of a breath. BreatheView itself needs the app's model, so these show its setup and rings; a live
//  session runs timers and the Live Activity, which a preview doesn't. Render with
//  `just render-preview App/Breathe/BreatheView+Preview.swift [out.png] [index]`. Debug only.

#if DEBUG
  import ContextCore
  import SwiftUI

  @MainActor
  enum BreathePreview {
    /// The screen's own background (BreatheView.swift's private Ink.background).
    static let background = Color(red: 0x0B / 255, green: 0x0B / 255, blue: 0x0B / 255)

    static func model() -> BreatheModel {
      BreatheModel(
        log: PreviewFixtures.log, database: PreviewFixtures.database,
        liveActivity: LiveActivityController(log: PreviewFixtures.log), audioGate: AudioFloorGate())
    }
  }

  #Preview("Breathe: setup") {
    ZStack {
      BreathePreview.background.ignoresSafeArea()
      BreatheSetup(model: BreathePreview.model(), onExit: {})
    }
    .preferredColorScheme(.dark)
  }

  #Preview("Breathe: the ring styles") {
    ZStack {
      BreathePreview.background.ignoresSafeArea()
      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 32) {
        ForEach(BreathStyle.allCases, id: \.self) { style in
          VStack {
            StyledRing(style: style, progress: 0.62).frame(width: 160, height: 160)
            Text(style.rawValue).foregroundStyle(.white.opacity(0.6))
          }
        }
      }
      .padding()
    }
    .preferredColorScheme(.dark)
  }
#endif
