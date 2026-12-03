//  Story 1775 (spec 2026-12-02-watch-app-design.md, *Complications*): which of the iPhone's counts go to the watch face.

/// The iPhone's side of the face's count.
public struct WatchGlanceFeed: Equatable, Sendable {
  /// The count the face should show; nil before any.
  public private(set) var current: WatchGlance?

  public init() {}

  /// A count just read; true when it goes to the watch.
  public mutating func offer(_ glance: WatchGlance) -> Bool {
    // A read that began before the held count is old news: the watch would reject it, so it is never held as sent.
    let held = current
    let newest = WatchGlance.newest(held, glance)
    current = newest
    return newest.decisions != held?.decisions
  }
}
