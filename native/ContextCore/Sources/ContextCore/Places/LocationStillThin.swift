//  Story 3000 (bead context-grabber-r1s9): while the phone sits still iOS hands the trail a fix every 15 s; the trail
//  keeps one per two minutes. A fix is kept when it is more than 25 m from the last kept one, or two minutes or more
//  after it. The real fixture trail thinned this way clusters to the same stays (PlacesStillThinReplayTests). Spec:
//  the native Places design, "A still phone does not go quiet: one point is kept per two minutes".

import Foundation

public struct LocationStillThin: Equatable, Sendable {
  /// A fix this far from the last kept one is a move and always kept.
  public static let moveMetres = 25.0
  /// While still, one fix per this long.
  public static let stillMs = 2 * 60 * 1000.0

  /// A still stretch that ended with a move or a stop: what the session log says of it.
  public struct Stretch: Equatable, Sendable {
    public var dropped: Int
    public var kept: Int
    /// From the stretch's first dropped fix to the move or the stop that ended it, ms.
    public var durationMs: Double
  }

  private var last: LocationPoint?
  private var dropped = 0
  private var keptWhileStill = 0
  private var stillSince: Double?

  public init() {}

  /// The fixes of one delivery that are kept, in order, and every still stretch a move in it ended, in order (a
  /// deferred background delivery can hold several).
  public mutating func keep(_ points: [LocationPoint]) -> (kept: [LocationPoint], ended: [Stretch]) {
    var kept: [LocationPoint] = []
    var ended: [Stretch] = []
    for point in points {
      guard let previous = last else {
        last = point
        kept.append(point)
        continue
      }
      let moved =
        Geo.distance(previous.latitude, previous.longitude, point.latitude, point.longitude) > Self.moveMetres
      if moved {
        if dropped > 0, let since = stillSince {
          ended.append(Stretch(dropped: dropped, kept: keptWhileStill, durationMs: point.timestamp - since))
        }
        dropped = 0
        keptWhileStill = 0
        stillSince = nil
        last = point
        kept.append(point)
      } else if point.timestamp - previous.timestamp >= Self.stillMs {
        if dropped > 0 { keptWhileStill += 1 }
        last = point
        kept.append(point)
      } else {
        if dropped == 0 { stillSince = point.timestamp }
        dropped += 1
      }
    }
    return (kept, ended)
  }

  /// Tracking stopped at `now` (ms): the still stretch still open, if any fix was dropped, and a fresh start.
  public mutating func end(at now: Double) -> Stretch? {
    defer { self = LocationStillThin() }
    guard dropped > 0, let since = stillSince else { return nil }
    return Stretch(dropped: dropped, kept: keptWhileStill, durationMs: now - since)
  }
}
