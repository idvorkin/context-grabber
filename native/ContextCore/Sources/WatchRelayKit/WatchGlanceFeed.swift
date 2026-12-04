//  Stories 1775, 1776 (spec 2026-12-02-watch-app-design.md, *Complications*): when the iPhone sends its newest count to
//  the watch face.

import Foundation

/// The iPhone's side of the face's count.
public struct WatchGlanceFeed: Equatable, Sendable {
  /// The count the face should show; nil before any.
  public private(set) var current: WatchGlance?

  public init() {}

  /// A count just read; true when `current` goes to the watch: what it shows changed, or this older read differs from it
  /// and the watch may have kept that older one itself, so it is corrected (story 1776).
  public mutating func offer(_ glance: WatchGlance) -> Bool {
    let held = current
    // A read that began before the held count is old news: dropped here, never sent.
    current = WatchGlance.newest(held, glance)
    return !glance.shows(sameAs: held)
  }
}

/// Both counts' feeds.
public struct WatchGlanceFeeds: Equatable, Sendable {
  private var decisions = WatchGlanceFeed()
  private var unread = WatchGlanceFeed()

  public init() {}

  /// The newest of each count, sent together.
  public var current: [WatchGlance] { [decisions.current, unread.current].compactMap { $0 } }

  public func current(_ kind: WatchGlance.Kind) -> WatchGlance? {
    kind == .decisions ? decisions.current : unread.current
  }

  /// A count just read; true when `current` goes to the watch.
  public mutating func offer(_ glance: WatchGlance) -> Bool {
    glance.kind == .decisions ? decisions.offer(glance) : unread.offer(glance)
  }
}
