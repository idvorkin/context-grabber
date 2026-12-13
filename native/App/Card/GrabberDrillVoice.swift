//  Story 6000 (the trainer's story 079): the stack drill said aloud, in Grabber Native. ThinkACardUI's `DrillVoice`
//  plays Igor's bundled clips, but takes the audio session for playback with no say from the host, and a live call's
//  voice-chat session must not be taken. So each phrase first asks the app's audio floor, as the card prompt does
//  (`mayTheCardSpeak`): during a call the drill deals, shows and grades in silence. Stopping always goes through.

import ThinkACardCore
import ThinkACardUI

@MainActor
final class GrabberDrillVoice: DrillSpeaking {
  private let voice: DrillSpeaking
  private let maySpeak: @MainActor () -> Bool
  private let log: SessionLog

  init(voice: DrillSpeaking, log: SessionLog, maySpeak: @escaping @MainActor () -> Bool) {
    self.voice = voice
    self.log = log
    self.maySpeak = maySpeak
  }

  func say(_ card: Card) {
    guard allowed("card") else { return }
    voice.say(card)
  }

  func say(position: Int) {
    guard allowed("position") else { return }
    voice.say(position: position)
  }

  func stop() { voice.stop() }

  /// The log names which half was held back, never the card or the position.
  private func allowed(_ half: String) -> Bool {
    guard maySpeak() else {
      voice.stop()  // a phrase still sounding as the call starts gives the session back
      log.event("drill_voice", ["action": "held", "why": "audio_floor", "half": half])
      return false
    }
    return true
  }
}
