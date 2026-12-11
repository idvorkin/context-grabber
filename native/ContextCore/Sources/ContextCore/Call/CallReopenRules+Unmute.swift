//  Story 1829 (#1698): a mic still exact zeros after the call's one reset has its mutes lifted, once. On 2026-12-08
//  calls 03bf and 159b sent Larry exact zeros past the reset, which builds the audio again but leaves a mute held by
//  iOS or the echo canceller where it was; 159b came back only after Igor tapped Mute, then Unmute. Lifting the mutes
//  is not a reopen: it costs no gap, spends no reset and leaves every reopen rule (the one reset, the deferrals) alone.

import Foundation

extension CallReopenRules {
  /// What lifting the mutes does; empty when nothing holds the mic muted and the call isn't on the iPhone's screen.
  public struct Unmute: Equatable, Sendable {
    /// iOS's own microphone mute for the app.
    public var appInput = false
    /// The echo canceller's mute on the call's input.
    public var voiceProcessingInput = false
    /// Ask the iPhone to unmute its call (a CallKit call), so it and the app agree the call is unmuted.
    public var callKit = false

    public init(appInput: Bool = false, voiceProcessingInput: Bool = false, callKit: Bool = false) {
      self.appInput = appInput
      self.voiceProcessingInput = voiceProcessingInput
      self.callKit = callKit
    }

    public var isEmpty: Bool { !appInput && !voiceProcessingInput && !callKit }
    /// For the log: `app_input,vp_input,callkit`, or `none`.
    public var logValue: String {
      let names = [(appInput, "app_input"), (voiceProcessingInput, "vp_input"), (callKit, "callkit")]
        .filter(\.0).map(\.1)
      return names.isEmpty ? "none" : names.joined(separator: ",")
    }
  }

  /// What a mic still exact zeros after the call's one reset does about its mutes.
  public enum Lift: Equatable, Sendable {
    case lift
    /// Bead context-grabber-xb4i: a Mute Igor tapped is still on its way to the iPhone; look again once it lands.
    case wait
    case no
  }

  /// A Mute asked of the iPhone this long ago that never landed counts as settled, so it never holds the silence off.
  public static let muteSettleMs = 2_000.0

  /// Only after the call's one reset was spent (until then the reset is the heal), only once a call, never on hold,
  /// never while a Mute is on its way to the iPhone (`muteRequestAgeMs`, nil when none is), and never once Igor muted.
  public static func lift(
    restartSpent: Bool, alreadyTried: Bool, muted: Bool, onHold: Bool, muteRequestAgeMs: Double? = nil
  ) -> Lift {
    guard restartSpent, !alreadyTried, !onHold else { return .no }
    if muteRequestPending(ageMs: muteRequestAgeMs) { return .wait }
    return muted ? .no : .lift
  }

  /// After the audio's answer: the iPhone is asked to unmute only if Igor hasn't muted, and no Mute of his is on its
  /// way (bead context-grabber-xb4i: the unmute would queue behind it and undo it).
  public static func asksCallKit(_ lifted: Unmute, muted: Bool, muteRequestAgeMs: Double?) -> Bool {
    lifted.callKit && !muted && !muteRequestPending(ageMs: muteRequestAgeMs)
  }

  static func muteRequestPending(ageMs: Double?) -> Bool {
    guard let ageMs else { return false }
    return ageMs < muteSettleMs
  }

  /// Which mutes to lift, from what the audio reads now. `vpInputMuted` is nil when there is no echo canceller to ask.
  /// Igor's own mute is checked again here, since the reading comes back from the audio after a hop.
  public static func unmute(appInputMuted: Bool, vpInputMuted: Bool?, callKit: Bool, muted: Bool) -> Unmute {
    guard !muted else { return Unmute() }
    return Unmute(appInput: appInputMuted, voiceProcessingInput: vpInputMuted == true, callKit: callKit)
  }

  /// How long a lift gets to bring the mic back before the silence is said: on 159b Igor's voice came back 3.4 s after
  /// his Unmute, so a second (the reset's wait) would flash the problem over a recovery still on its way.
  public static let unmuteGraceMs = 4_000.0

  /// Whether zeros may be said as *delivering silence* now. `msSinceLift` is nil when nothing was lifted this call.
  public static func saysSilence(msSinceLift: Double?) -> Bool {
    guard let msSinceLift else { return true }
    return msSinceLift >= unmuteGraceMs
  }
}
