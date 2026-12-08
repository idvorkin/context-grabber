//  Stories 1826-1828 (#1698): the session's shape, read and wanted, for the rule that a reopen sets the category only
//  when it differs (CallReopenRules in ContextCore).

import AVFoundation
import ContextCore

extension CallAudioEngine {
  /// What `configureCategory` sets.
  static var callShape: CallReopenRules.SessionShape {
    CallReopenRules.SessionShape(
      category: AVAudioSession.Category.playAndRecord.rawValue, mode: AVAudioSession.Mode.voiceChat.rawValue,
      options: AVAudioSession.CategoryOptions([.defaultToSpeaker, .allowBluetoothA2DP, .allowBluetoothHFP]).rawValue)
  }

  static func sessionShape(_ session: AVAudioSession) -> CallReopenRules.SessionShape {
    CallReopenRules.SessionShape(
      category: session.category.rawValue, mode: session.mode.rawValue, options: session.categoryOptions.rawValue)
  }
}
