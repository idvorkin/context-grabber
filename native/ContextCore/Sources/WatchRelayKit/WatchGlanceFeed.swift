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

  /// Whether the last count to go was only the same decisions told again (story 2049).
  public private(set) var resending = false

  public init() {}

  /// How long after the face last got the counts by a complication transfer a resend may wake it again (story 2049):
  /// just before the card's hour runs out, so at most one such resend about every 55 minutes.
  public static let complicationResendAfter: TimeInterval = 55 * 60
  /// How many of the day's complication transfers a resend always leaves for real changes (story 2049).
  public static let complicationReserve = 20

  /// Whether a push goes as complication data, which wakes the face from Apple's 50 a day, while a Grabber complication
  /// is on the face. A real change does while some remain. A resend does only while more than `complicationReserve`
  /// remain and the last complication transfer is `complicationResendAfter` old (nil: none yet); else it goes as an
  /// ordinary message, read when the watch app next runs (story 2049).
  public static func usesComplication(
    resend: Bool, complicationOnFace: Bool, remaining: Int, sinceLastComplication: TimeInterval?
  ) -> Bool {
    guard complicationOnFace else { return false }
    guard resend else { return remaining > 0 }
    return remaining > complicationReserve && (sinceLastComplication.map { $0 >= complicationResendAfter } ?? true)
  }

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
    let changed = !glance.shows(sameAs: held)
    guard changed || refresh else { return false }
    resending = !changed
    if let current { sentCountedAt = current.countedAt }
    return true
  }
}

/// Both counts' feeds.
public struct WatchGlanceFeeds: Equatable, Sendable {
  private var decisions = WatchGlanceFeed()
  private var unread = WatchGlanceFeed()
  /// Whether the last count to go was only the same decisions told again (story 2049).
  public private(set) var resending = false

  public init() {}

  /// The newest of each count, sent together.
  public var current: [WatchGlance] { [decisions.current, unread.current].compactMap { $0 } }

  public func current(_ kind: WatchGlance.Kind) -> WatchGlance? {
    kind == .decisions ? decisions.current : unread.current
  }

  /// A count just read; true when `current` goes to the watch.
  public mutating func offer(_ glance: WatchGlance) -> Bool {
    let sends = glance.kind == .decisions ? decisions.offer(glance) : unread.offer(glance)
    if sends { resending = glance.kind == .decisions ? decisions.resending : unread.resending }
    return sends
  }
}
