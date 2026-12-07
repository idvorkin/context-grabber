//  Stories 1775, 1776 (spec 2026-12-02-watch-app-design.md, *Complications*): when the iPhone sends its newest count to
//  the watch face.

import Foundation

/// The iPhone's side of the face's count.
public struct WatchGlanceFeed: Equatable, Sendable {
  /// The count the face should show; nil before any.
  public private(set) var current: WatchGlance?
  /// When the reading last sent was counted; nil before any.
  private var sentCountedAt: Date?

  /// How old the decisions reading last sent may get before the same one goes again (story 2049): under the card's hour
  /// (`WatchDecisionCard.freshFor`), so an unchanged decision never turns "As of" while the iPhone keeps reading.
  public static let resendAfter: TimeInterval = 45 * 60

  public init() {}

  /// A count just read; true when `current` goes to the watch: what it shows changed, or this older read differs from it
  /// and the watch may have kept that older one itself, so it is corrected (story 1776); or, for the decisions, the
  /// same reading read again once the one last sent is `resendAfter` old (story 2049).
  public mutating func offer(_ glance: WatchGlance) -> Bool {
    let held = current
    // A read that began before the held count is old news: dropped here, never sent.
    current = WatchGlance.newest(held, glance)
    let refresh =
      glance.kind == .decisions && current == glance
      && sentCountedAt.map { glance.countedAt.timeIntervalSince($0) >= Self.resendAfter } == true
    guard !glance.shows(sameAs: held) || refresh else { return false }
    if let current { sentCountedAt = current.countedAt }
    return true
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
