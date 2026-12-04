//  Story 1766 (bead context-grabber-sczt): the watch's ask screen ignores option taps for a moment after a different
//  decision appears on it, as the iPhone's decision cards do (story 1763). A tapped alert replaces the screen's
//  decision at once, so a tap aimed at the one that was there would answer the new one.

import ChatWireKit
import Foundation

public struct WatchTapGuard {
  /// The watch has one place a decision's options show: its ask screen.
  static let place = "watch-ask"
  private var places = ChatDecisionTapGuard.Places()

  public init() {}

  /// The ask screen shows this ask's options. The same ask again starts no new wait.
  public mutating func shown(_ ask: String, at now: ContinuousClock.Instant) {
    places.appeared(ask, in: Self.place, at: now)
  }

  /// Whether a tap on this ask's option, now, may answer it.
  public func accepts(
    _ ask: String, at now: ContinuousClock.Instant, window: TimeInterval = ChatDecisionTapGuard.window
  ) -> Bool {
    places.accepts(ask, in: Self.place, at: now, window: window)
  }
}
