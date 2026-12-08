//  Bead context-grabber-0439 (story 2054): a trigger skipped while an archive run goes (location points stored during
//  it, a Health wake that rode along or came too soon) may bring what the run had already passed, so the run does one
//  more pass, over that trigger's streams only, before it ends, under the same background time. A trigger skipped
//  before the run started its streams is covered by that same pass and kept nowhere. One rule for every trigger; a
//  follow-up is never followed up, so runs never chain. Spec: the stats archive design, "Places as they come".

import Foundation

public struct ArchiveFollowUp: Equatable, Sendable {
  /// The streams each trigger brings: the trail's points, and the three types a Health wake observes.
  public static func streams(_ trigger: String) -> [String] {
    switch trigger {
    case "location": return [ArchiveStream.points]
    case "hr_wake":
      return [
        "HKQuantityTypeIdentifierHeartRate", "HKQuantityTypeIdentifierRestingHeartRate",
        "HKQuantityTypeIdentifierHeartRateVariabilitySDNN",
      ].map(ArchiveStream.health)
    default: return []
    }
  }

  /// The streams of `triggers`, each once, in order: what a follow-up pass reads.
  public static func streams(for triggers: [String]) -> [String] {
    var all: [String] = []
    for stream in triggers.flatMap({ Self.streams($0) }) where !all.contains(stream) { all.append(stream) }
    return all
  }

  /// The triggers skipped while the current run went, in the order they first came.
  public private(set) var skipped: [String] = []
  /// The streams the current pass has started.
  public private(set) var started: Set<String> = []

  public init() {}

  /// The current pass started `stream`.
  public mutating func streamStarted(_ stream: String) { started.insert(stream) }

  /// `trigger` was skipped (too soon, during a run). Kept only when a run is going and has already started one of the
  /// trigger's streams: before that, the pass itself reads what the trigger brought. Answers whether it was kept.
  @discardableResult
  public mutating func skipped(_ trigger: String, running: Bool) -> Bool {
    guard running, Self.streams(trigger).contains(where: started.contains) else { return false }
    if !skipped.contains(trigger) { skipped.append(trigger) }
    return true
  }

  /// A run's pass ended. The triggers to follow up, once, for an ordinary run; nil when nothing was skipped or the pass
  /// was itself the follow-up. Either way what was skipped and started is cleared.
  public mutating func passEnded(wasFollowUp: Bool) -> [String]? {
    defer {
      skipped = []
      started = []
    }
    guard !wasFollowUp, !skipped.isEmpty else { return nil }
    return skipped
  }
}
