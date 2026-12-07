// Story 2049 (bead context-grabber-1yhr): an unchanged decision stays current on the Top decision card. The oracle is
// the spec's *Complications*: the iPhone, still reading the same decisions, tells the watch again once what it last
// sent is 45 minutes old, and no more often; the card's hour then never runs out while the iPhone reads.

import WatchRelayKit
import XCTest

final class WatchGlanceResendTests: XCTestCase {
  private let top = [WatchAsk(id: "igor2-1", title: "Ship it?", context: "", options: [])]
  private let minute: TimeInterval = 60

  private func reading(at t: TimeInterval) -> WatchGlance {
    WatchGlance(asks: top, countedAt: Date(timeIntervalSince1970: t))
  }

  func testTheSameReadingGoesAgainOnceTheLastSentIs45MinutesOld() {
    var feed = WatchGlanceFeed()
    XCTAssertTrue(feed.offer(reading(at: 0)), "the first reading goes")
    XCTAssertFalse(feed.offer(reading(at: 10 * minute)), "unchanged and fresh: nothing spent")
    XCTAssertFalse(feed.offer(reading(at: 44 * minute)))
    XCTAssertTrue(feed.offer(reading(at: 45 * minute)), "45 minutes on, the same reading goes again")
    XCTAssertEqual(feed.current?.countedAt, Date(timeIntervalSince1970: 45 * minute))
    XCTAssertFalse(feed.offer(reading(at: 60 * minute)), "counted from the last one sent")
    XCTAssertTrue(feed.offer(reading(at: 90 * minute)))
  }

  func testWhileTheIPhoneKeepsReadingTheCardNeverTurnsOld() {
    var feed = WatchGlanceFeed()
    var onWatch: WatchGlance?
    for t in stride(from: 0, through: 6 * 60 * minute, by: 5 * minute) {
      let read = reading(at: t)
      if feed.offer(read) { onWatch = feed.current }
      let card = WatchDecisionCard(onWatch, at: Date(timeIntervalSince1970: t + 4 * minute))
      XCTAssertEqual(card, .waiting(count: 1, top: onWatch?.top), "at minute \(Int(t / minute))")
    }
  }

  func testAtMostOneResendEvery45Minutes() {
    var feed = WatchGlanceFeed()
    var sent = 0
    for t in stride(from: 0, to: 24 * 60 * minute, by: minute) where feed.offer(reading(at: t)) { sent += 1 }
    XCTAssertLessThanOrEqual(sent, 33, "about 32 a day, the first included")
  }

  func testAnOlderReadOfTheSameDecisionsNeverGoesAsAResend() {
    var feed = WatchGlanceFeed()
    XCTAssertTrue(feed.offer(reading(at: 100 * minute)))
    XCTAssertFalse(feed.offer(reading(at: 0)), "a read begun before the one sent is old news")
  }

  func testTheUnreadCountIsNotResent() {
    var feed = WatchGlanceFeed()
    let unread = { (t: TimeInterval) in WatchGlance(.unread, count: 2, countedAt: Date(timeIntervalSince1970: t)) }
    XCTAssertTrue(feed.offer(unread(0)))
    XCTAssertFalse(feed.offer(unread(3 * 60 * minute)), "no card turns old on it")
  }
}
