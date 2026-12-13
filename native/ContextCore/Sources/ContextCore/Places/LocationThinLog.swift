//  Story 3000 (bead context-grabber-8oei): which still stretches the session log names on a line of their own. The
//  phone's 100 m-accuracy fixes often jump more than 25 m, and each jump ends a still stretch, so one line per stretch
//  came about 20 times an hour. A stretch of 10 minutes or more keeps its own `location_thin` line; a shorter one is
//  counted, and the counts ride on the next quarter-hourly `location_point` line, so every dropped fix is still in the
//  log. Spec: the native Places design, "The session log says when it thins, once per real stop".

import Foundation

public struct LocationThinLog: Equatable, Sendable {
  /// A still stretch at least this long gets its own line.
  private static let ownLineMs = 10 * 60 * 1000.0

  /// The short stretches since the counts were last taken, and the fixes they dropped.
  public struct Short: Equatable, Sendable {
    public var stretches: Int
    public var dropped: Int

    public init(stretches: Int = 0, dropped: Int = 0) {
      self.stretches = stretches
      self.dropped = dropped
    }
  }

  public private(set) var short = Short()

  public init() {}

  /// The stretches worth a line of their own, in order; the rest are added to the short counts.
  public mutating func fold(_ stretches: [LocationStillThin.Stretch]) -> [LocationStillThin.Stretch] {
    stretches.filter { stretch in
      if stretch.durationMs >= Self.ownLineMs { return true }
      short.stretches += 1
      short.dropped += stretch.dropped
      return false
    }
  }

  /// The short counts for the quarter-hourly line, and a fresh count.
  public mutating func take() -> Short {
    defer { short = Short() }
    return short
  }
}
