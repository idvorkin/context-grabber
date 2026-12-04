//  Bead context-grabber-udt4, stories 1810–1813: a live call's dropped connection reconnects to the same conversation.
//  The bridge keeps a conversation for `graceMs` after its socket drops; the phone tries again every 2 s for the first
//  10 s, then every 5 s, and gives up when the grace is over.

import Foundation

public enum CallResume {
  /// How long the bridge keeps a dropped call's conversation (Larry, 2026-12-04).
  public static let graceMs = 90_000.0

  /// Delay to the next slot measured from the drop; the final slot is the deadline.
  public static func nextTry(elapsed: Double) -> Double? {
    guard elapsed < graceMs else { return nil }
    let elapsed = max(0, elapsed)
    let step = elapsed < 10_000 ? 2_000.0 : 5_000.0
    let next = ((elapsed / step).rounded(.down) + 1) * step
    return min(next, graceMs) - elapsed
  }
}

/// The two tones of a reconnecting call, played from bundled files into the call's own audio (story 1813).
public enum CallCue: String, Sendable {
  case reconnecting
  case back
}
