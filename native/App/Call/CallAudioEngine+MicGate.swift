//  Story 1823 (#1698): what could be holding a call's mic silent, for the log. Four calls on 2026-12-08 sent Larry
//  exact zeros past an active restart, and nothing logged said whether iOS, the echo canceller or the app's state was
//  gating the mic. Reading never changes the audio or the route; only `lift` (story 1829) clears a mute.

import AVFoundation
import ContextCore

extension CallAudioEngine {
  /// The fields beside a route change, a rebuild, a mute toggle and each second's level line. `input` is the engine's
  /// input node when the caller owns the engine (the audio queue); without it, the echo canceller's mute is the one
  /// published at the last mic arm.
  static func micGateFields(
    session: AVAudioSession, input: AVAudioInputNode?, appState: String, publishedVPMuted: Bool?
  ) -> [String: Any] {
    var fields: [String: Any] = [
      "app_state": appState,
      "preferred_input": session.preferredInput?.portName ?? "none",
      "app_input_muted": AVAudioApplication.shared.isInputMuted,
    ]
    if let input {
      fields["vp"] = input.isVoiceProcessingEnabled
      fields["vp_input_muted"] = input.isVoiceProcessingInputMuted
    } else if let publishedVPMuted {
      fields["vp_input_muted"] = publishedVPMuted
    }
    return fields
  }

  /// Story 1829 (#1698): the one place a call's audio clears a mic mute: iOS's own for the app, and the echo
  /// canceller's. Called on the audio queue. A refusal is returned for the log, never thrown: the call goes on.
  static func lift(_ lifted: CallReopenRules.Unmute, input: AVAudioInputNode?) -> String? {
    var failure: String?
    if lifted.appInput {
      do { try AVAudioApplication.shared.setInputMuted(false) } catch { failure = "app input: \(describe(error))" }
    }
    if lifted.voiceProcessingInput, let input { input.isVoiceProcessingInputMuted = false }
    return failure
  }
}
