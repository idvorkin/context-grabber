//  The Gym Timer's previews (story 194): the screen upright on fixture models, in each mode, so its controls' sizes
//  and spacing are seen without the simulator. A preview's models never play a cue: nothing here starts a workout.
//  Debug builds only.

#if DEBUG
  import ContextCore
  import SwiftUI

  @MainActor
  enum GymTimerPreviews {
    /// A fresh timer in a mode with a chip chosen; its settings go to the previews' own database.
    static func model(_ mode: GymMode, preset: String = "30sec") -> GymTimerModel {
      let log = PreviewFixtures.log
      let model = GymTimerModel(
        log: log, database: PreviewFixtures.database, liveActivity: LiveActivityController(log: log),
        audioGate: AudioFloorGate())
      model.mode = mode
      if mode == .rounds { model.choosePreset(preset) }
      return model
    }

    static let call = CallModel(log: PreviewFixtures.log, database: PreviewFixtures.database, environment: [:])

    static func screen(_ model: GymTimerModel) -> some View {
      GymTimerView(model: model, call: call, launch: GymTimerLaunch(), onExit: {})
    }
  }

  #Preview("Rounds, 30 SEC") { GymTimerPreviews.screen(GymTimerPreviews.model(.rounds)) }
  #Preview("Rounds, Custom drums") {
    GymTimerPreviews.screen(GymTimerPreviews.model(.rounds, preset: CustomPreset.id))
  }
  #Preview("Stopwatch") { GymTimerPreviews.screen(GymTimerPreviews.model(.stopwatch)) }
  #Preview("Sets") { GymTimerPreviews.screen(GymTimerPreviews.model(.sets)) }
#endif
