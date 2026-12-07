// Story 2049 (bead context-grabber-1yhr): an unchanged decision stays current on the Top decision card. The oracle is
// the spec's *Complications*: the iPhone, still reading the same decisions, tells the watch again once what it last
// sent is 45 minutes old, and no more often; the card's hour then never runs out while the iPhone reads. A resend wakes
// the face only while more than 20 of the day's 50 complication updates remain, at most about once every 55 minutes;
// otherwise it goes as an ordinary message. A real change still wakes the face while any remain.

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

  func testFeedsSayWhenAPushIsOnlyAResend() {
    var feeds = WatchGlanceFeeds()
    XCTAssertTrue(feeds.offer(reading(at: 0)))
    XCTAssertFalse(feeds.resending, "the first reading is a change")
    XCTAssertTrue(feeds.offer(reading(at: 45 * minute)))
    XCTAssertTrue(feeds.resending, "the same decisions told again")
    XCTAssertTrue(feeds.offer(WatchGlance(.unread, count: 1, countedAt: Date(timeIntervalSince1970: 46 * minute))))
    XCTAssertFalse(feeds.resending, "a new unread count is a change")
    let other = [WatchAsk(id: "igor2-2", title: "Other?", context: "", options: [])]
    XCTAssertTrue(feeds.offer(WatchGlance(asks: other, countedAt: Date(timeIntervalSince1970: 47 * minute))))
    XCTAssertFalse(feeds.resending, "a new top decision is a change")
  }

  private func channel(resend: Bool, onFace: Bool = true, remaining: Int, since: TimeInterval?) -> Bool {
    WatchGlanceFeed.usesComplication(
      resend: resend, complicationOnFace: onFace, remaining: remaining, sinceLastComplication: since)
  }

  func testAResendKeepsTwentyComplicationUpdatesForRealChanges() {
    XCTAssertFalse(channel(resend: true, remaining: 20, since: 3 * 60 * minute), "20 left: the reserve, plain")
    XCTAssertFalse(channel(resend: true, remaining: 5, since: nil))
    XCTAssertTrue(channel(resend: true, remaining: 21, since: 3 * 60 * minute), "above the reserve, it wakes the face")
  }

  func testAResendWakesTheFaceAtMostAbout55MinutesApart() {
    XCTAssertFalse(channel(resend: true, remaining: 40, since: 45 * minute), "the face's reading still fresh: plain")
    XCTAssertFalse(channel(resend: true, remaining: 40, since: 54 * minute))
    XCTAssertTrue(channel(resend: true, remaining: 40, since: 55 * minute), "stale soon: on the complication")
    XCTAssertTrue(channel(resend: true, remaining: 40, since: nil), "none sent on it yet")
    XCTAssertFalse(channel(resend: true, onFace: false, remaining: 50, since: nil), "no complication on the face")
  }

  func testARealChangeStillWakesTheFace() {
    XCTAssertTrue(channel(resend: false, remaining: 1, since: 0), "a change spends one of the last, at once")
    XCTAssertFalse(channel(resend: false, remaining: 0, since: nil), "none left")
    XCTAssertFalse(channel(resend: false, onFace: false, remaining: 50, since: nil), "not on the face")
  }

  func testAWholeDayOfResendsLeavesTheReserve() {
    var remaining = 50
    var last: TimeInterval?
    for t in stride(from: 0, to: 24 * 60 * minute, by: 45 * minute)
    where channel(resend: true, remaining: remaining, since: last.map { t - $0 }) {
      remaining -= 1
      last = t
    }
    XCTAssertLessThanOrEqual(50 - remaining, 24, "at most about 24 a day on the complication")
    XCTAssertGreaterThanOrEqual(remaining, 20, "20 always stay for real changes")
  }
}
