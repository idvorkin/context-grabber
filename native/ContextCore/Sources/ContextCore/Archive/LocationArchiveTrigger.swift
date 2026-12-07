//  Story 2052: location points stored while the app isn't on screen start an archive run, at most one per 15 minutes,
//  so places reach the Cockpit without waiting for a Health wake or the four-hourly run. Spec: the stats archive design,
//  "Places as they come".

import Foundation

public struct LocationArchiveTrigger: Equatable, Sendable {
  public enum Decision: String, Equatable, Sendable {
    /// Start a run now.
    case run
    /// On screen: the foreground and four-hourly runs cover it.
    case onScreen = "on_screen"
    /// A run was going; points stored after it sent the location stream wait for the next run.
    case duringRun = "during_run"
    /// A run began less than the gap ago.
    case tooSoon = "too_soon"
  }

  /// The least time between the start of the last run, whatever started it, and one started by points.
  public static let minimumGapMs: Int64 = 15 * 60_000

  /// The points stored since the last logged decision that sent nothing new: `too_soon` decisions, counted so the
  /// session log says how many there were without a line for each delivery.
  public private(set) var skipped = 0

  public init() {}

  /// Points were stored at `nowMs`. `lastRunStartedMs` is when the last archive run began, any reason, nil if none has
  /// this launch.
  public mutating func points(nowMs: Int64, onScreen: Bool, running: Bool, lastRunStartedMs: Int64?) -> Decision {
    if onScreen { return .onScreen }
    if running { return .duringRun }
    if let last = lastRunStartedMs, nowMs - last < Self.minimumGapMs {
      skipped += 1
      return .tooSoon
    }
    return .run
  }

  /// The skipped count for a logged decision, reset.
  public mutating func takeSkipped() -> Int {
    defer { skipped = 0 }
    return skipped
  }
}
