//  Bead context-grabber-0439 (story 2054): a trigger skipped while an archive run goes (location points stored during
//  it, a Health wake that rode along or came too soon) may bring what the run had already passed, so the run does one
//  more pass before it ends, under the same background time. One rule for every trigger; a follow-up is never followed
//  up, so runs never chain. Spec: the stats archive design, "Places as they come".

import Foundation

public struct ArchiveFollowUp: Equatable, Sendable {
  /// The triggers skipped while the current run went, in the order they first came.
  public private(set) var skipped: [String] = []

  public init() {}

  /// `trigger` was skipped (too soon, during a run). Kept only when a run is going: its end is when to look again.
  /// Answers whether it was kept.
  @discardableResult
  public mutating func skipped(_ trigger: String, running: Bool) -> Bool {
    guard running else { return false }
    if !skipped.contains(trigger) { skipped.append(trigger) }
    return true
  }

  /// A run's pass ended. The triggers to follow up, once, for an ordinary run; nil when nothing was skipped or the pass
  /// was itself the follow-up. Either way what was skipped is cleared.
  public mutating func passEnded(wasFollowUp: Bool) -> [String]? {
    defer { skipped = [] }
    guard !wasFollowUp, !skipped.isEmpty else { return nil }
    return skipped
  }
}
