// Story 1775: the oracle is the spec's *Complications*: a slow read that began before a newer count changes nothing on
// the face, and never stops the next current count from reaching it. The watch is its own keep rule, on real defaults.

import WatchRelayKit
import XCTest

final class WatchGlanceFeedTests: XCTestCase {
  private var defaults: UserDefaults!
  private let suite = "WatchGlanceFeedTests"

  override func setUp() {
    defaults = UserDefaults(suiteName: suite)
    defaults.removePersistentDomain(forName: suite)
  }

  override func tearDown() { defaults.removePersistentDomain(forName: suite) }

  private func glance(_ n: Int, at t: TimeInterval) -> WatchGlance {
    WatchGlance(decisions: n, countedAt: Date(timeIntervalSince1970: t))
  }

  /// The phone reads `glance`: what it pushes, the watch keeps or rejects.
  private func read(_ glance: WatchGlance, _ feed: inout WatchGlanceFeed) {
    if feed.offer(glance) { WatchGlance.keep(glance, in: defaults) }
  }

  private var face: String { WatchGlance.count(WatchGlance.read(from: defaults)) }

  func testALateOlderCountNeverStopsTheCurrentOneReachingTheFace() {
    var feed = WatchGlanceFeed()
    read(glance(3, at: 20), &feed)
    XCTAssertEqual(face, "3")
    read(glance(2, at: 10), &feed)
    XCTAssertEqual(face, "3", "the older read changes nothing")
    read(glance(2, at: 30), &feed)
    XCTAssertEqual(face, "2", "the current count reaches the face")
  }

  func testAnEqualCountReadLaterStillHoldsOffAnOlderRead() {
    var feed = WatchGlanceFeed()
    read(glance(3, at: 10), &feed)
    XCTAssertFalse(feed.offer(glance(3, at: 30)), "an unchanged count spends none of the day's pushes")
    XCTAssertFalse(feed.offer(glance(2, at: 20)))
    XCTAssertEqual(feed.current, glance(3, at: 30))
  }
}
