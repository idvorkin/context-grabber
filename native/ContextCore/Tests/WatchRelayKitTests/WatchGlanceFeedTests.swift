// Stories 1775, 1776: the oracle is the spec's *Complications*: a slow read that began before a newer count changes
// nothing on the face and never stops the next current count from reaching it; one that differs sends a correction.
// The watch is its own keep rule, on real defaults.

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

  /// The phone reads `glance`; a push sends the newest count, as WatchBridge does, and the watch keeps or rejects it.
  private func read(_ glance: WatchGlance, _ feed: inout WatchGlanceFeed) {
    if feed.offer(glance), let current = feed.current { WatchGlance.keep(current, in: defaults) }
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
    XCTAssertFalse(feed.offer(glance(3, at: 15)), "an older read with the same count spends none either")
    XCTAssertTrue(feed.offer(glance(2, at: 20)), "an older, different count asks for a correcting push")
    XCTAssertEqual(feed.current, glance(3, at: 30), "the push sends the newest count, never the older one")
  }

  func testACorrectingPushFixesAnOldCountTheWatchKeptItself() {
    var feed = WatchGlanceFeed()
    read(glance(3, at: 10), &feed)
    XCTAssertEqual(face, "3")
    // The watch asks at 19; the phone's slow read for it starts at 20. Meanwhile another phone read finds 3 again.
    XCTAssertFalse(feed.offer(glance(3, at: 30)), "an equal newer count pushes nothing")
    // The slow read ends with 2: the watch keeps it, stamped when it asked, and the phone drops it.
    WatchGlance.keep(glance(2, at: 19), in: defaults)
    XCTAssertEqual(face, "2")
    read(glance(2, at: 20), &feed)
    XCTAssertEqual(face, "3", "the correcting push puts the face right")
    XCTAssertEqual(WatchGlance.read(from: defaults), glance(3, at: 30))
  }

  // Story 1792: answering keeps the read's time, and the new number still reaches the face.
  func testAnAnswerHereReachesTheFaceWithTheReadsTime() {
    var feed = WatchGlanceFeed()
    read(glance(2, at: 10), &feed)
    read(glance(1, at: 10), &feed)
    XCTAssertEqual(face, "1")
    XCTAssertEqual(WatchGlance.read(from: defaults), glance(1, at: 10))
  }

  func testReadingAChatLowersItsCountWithoutChangingEitherReadTime() {
    var feeds = WatchGlanceFeeds()
    let decisions = glance(2, at: 10)
    let chatReadAt = Date(timeIntervalSince1970: 20)
    let before = WatchGlance(.unread, count: 3, countedAt: chatReadAt)
    let after = WatchGlance(.unread, count: 2, countedAt: chatReadAt)
    XCTAssertTrue(feeds.offer(decisions))
    XCTAssertTrue(feeds.offer(before))
    XCTAssertTrue(feeds.offer(after))
    XCTAssertEqual(feeds.current, [decisions, after])
  }
}
