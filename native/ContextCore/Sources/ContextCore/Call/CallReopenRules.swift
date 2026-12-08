//  Stories 1826-1828 (#1698): a device change reopens a call's audio once. On 2026-12-08 at 05:28 the audio rebuilt
//  itself four times in six seconds: each rebuild's own engine start (1.2-1.4 s after the build, voice processing
//  being slow to come up) raised a configuration change that read as someone else's, and each rebuild failed for a
//  microphone reading 0 Hz while the route switched. A rebuild that set the session's category again also put the
//  call back on AirPods right after the USB mic was chosen. These are the rules; the audio engine applies them.

import Foundation

public enum CallReopenRules {
  /// A configuration change this soon after the audio's own build or engine start is the audio's own doing.
  public static let ownChangeMs = 1_500.0

  public enum ConfigurationChange: Equatable {
    /// The engine still runs, or a heal already owns the audio (a reopened microphone being waited for, whose arm
    /// starts the engine, or a failed rebuild's scheduled retry): nothing to do.
    case ignore
    /// The audio's own build or start raised it; look again once the window is over, in case the engine stopped for
    /// a real change inside it.
    case recheck(afterMs: Double)
    case rebuild
  }

  /// What a configuration change asks of the call's audio. `msSinceOwnStart` is nil before the engine's first start;
  /// `healPending`: a reopen is still waiting for its microphone (story 1827), or a failed rebuild's retry is due.
  public static func onConfigurationChange(
    engineRunning: Bool, healPending: Bool = false, msSinceBuild: Double, msSinceOwnStart: Double?
  ) -> ConfigurationChange {
    if engineRunning || healPending { return .ignore }
    let sinceOwn = min(msSinceBuild, msSinceOwnStart ?? .infinity)
    if sinceOwn < ownChangeMs { return .recheck(afterMs: ownChangeMs - sinceOwn) }
    return .rebuild
  }

  /// How long a reopened microphone that reads no input yet is waited for, and how often it is looked at.
  public static let micWaitMs = 2_000.0
  public static let micPollMs = 250.0

  public enum MicReady: Equatable {
    case arm
    case wait(ms: Double)
    /// Waited `micWaitMs` and it never came: the reopen fails as before, and the heal's retries take over.
    case giveUp
  }

  public static func micReady(inputRate: Double, channels: Int, waitedMs: Double) -> MicReady {
    if inputRate > 0, channels > 0 { return .arm }
    if waitedMs >= micWaitMs { return .giveUp }
    return .wait(ms: min(micPollMs, micWaitMs - waitedMs))
  }

  /// The session's category, mode and options, as the audio wants them or finds them.
  public struct SessionShape: Equatable, Sendable {
    public var category: String
    public var mode: String
    public var options: UInt

    public init(category: String, mode: String, options: UInt) {
      self.category = category
      self.mode = mode
      self.options = options
    }
  }

  /// Story 1828: setting a category again moves the route, so a reopen sets it only when it differs.
  public static func setsCategory(current: SessionShape, wanted: SessionShape) -> Bool { current != wanted }

  /// Story 1828: the microphone chosen for the call (in the devices line or by Larry) that a reopen has to ask for
  /// again because the live input is another one; nil when nothing was chosen or the chosen one is live.
  public static func inputToRestore(chosen: String?, live: String?) -> String? {
    guard let chosen, chosen != live else { return nil }
    return chosen
  }
}
