//  The decision tap guard (story 1763 on the iPhone, story 1766 on the watch): a decision's buttons ignore taps for a
//  moment after it appears, so a tap aimed at the decision that was there can't answer the one an alert or a link just
//  put in its place. In ChatWireKit, so the watch's relay can use it too.

#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

/// Story 1763: a card's buttons ignore taps for a moment after its decision appears, so a tap aimed at the card that
/// was there can't answer the one an alert or a link just put in its place.
public enum ChatDecisionTapGuard {
  /// Long enough to cover a tap already on its way, short enough not to feel dead.
  public static let window: TimeInterval = 0.6

  public static func accepts(
    shownAt: ContinuousClock.Instant, now: ContinuousClock.Instant, window: TimeInterval = window
  ) -> Bool {
    let elapsed = shownAt.duration(to: now).components
    return Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18 >= window
  }

  /// Each card place's decision and when it took that place. The same decision's card coming back (Back from its chat,
  /// a scroll, an unfold) starts no new window; a new place, or another decision in it, does (Larry, 2026-12-03).
  public struct Places {
    private var shown: [String: (ask: String, since: ContinuousClock.Instant)] = [:]

    public init() {}

    public mutating func appeared(_ ask: String, in place: String, at now: ContinuousClock.Instant) {
      if shown[place]?.ask == ask { return }
      shown[place] = (ask, now)
    }

    public func accepts(
      _ ask: String, in place: String, at now: ContinuousClock.Instant, window: TimeInterval = window
    ) -> Bool {
      let since = shown[place].flatMap { $0.ask == ask ? $0.since : nil } ?? now
      return ChatDecisionTapGuard.accepts(shownAt: since, now: now, window: window)
    }
  }

  public static func simulatorWindow(_ raw: String?) -> TimeInterval? {
    guard let raw, let seconds = TimeInterval(raw), seconds.isFinite, seconds == 0 || seconds >= window else {
      return nil
    }
    return seconds
  }
}
