// Stories 1775, 1776: the oracle is the spec's *Complications*: a slow read that began before a newer count changes
// nothing on the face and never stops the next current count from reaching it; one that differs sends a correction.
// The watch is its own keep rule, on real defaults.

import ContextCore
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

  // MARK: The unread count (stories 2000, 2001): the phone's list, its read order, its feeds and the watch, together

  private struct Phone {
    var clock = ChatReadClock()
    var feeds = WatchGlanceFeeds()
    var unread = 0
  }

  private func at(_ t: TimeInterval) -> Date { Date(timeIntervalSince1970: t) }

  private var unreadFace: String { WatchGlance.count(WatchGlance.read(.unread, from: defaults)) }

  /// The phone's list changed to `n` unread, at its last full read's time, as WatchBridge hears it.
  private func publish(_ n: Int, _ phone: inout Phone) {
    phone.unread = n
    guard let readAt = phone.clock.readAt else { return XCTFail("no read yet") }
    guard phone.feeds.offer(WatchGlance(.unread, count: n, countedAt: readAt)) else { return }
    phone.feeds.current.forEach { WatchGlance.keep($0, in: defaults) }
  }

  /// A read of the list ends with `n` unread; what whoever asked is given, nil for nothing.
  private func end(_ ticket: ChatReadClock.Ticket, with n: Int, _ phone: inout Phone) -> Int? {
    switch phone.clock.finish(ticket) {
    case .lands: publish(n, &phone)
    case .useShown: break
    case .nothing: return nil
    }
    return phone.unread
  }

  private func watchKeeps(_ n: Int?, askedAt t: TimeInterval) {
    if let n { WatchGlance.keep(WatchGlance(.unread, count: n, countedAt: at(t)), in: defaults) }
  }

  func testTheWatchsSlowChatsReadNeverLeavesAnOldUnreadCount() {
    var phone = Phone()
    XCTAssertEqual(end(phone.clock.start(at: at(10)), with: 3, &phone), 3)
    let forWatch = phone.clock.start(at: at(20))
    XCTAssertEqual(end(phone.clock.start(at: at(30)), with: 3, &phone), 3)
    let answer = end(forWatch, with: 2, &phone)
    XCTAssertEqual(answer, 3, "the watch is given the newer list")
    watchKeeps(answer, askedAt: 19)
    XCTAssertEqual(unreadFace, "3")
  }

  func testReadingAChatAfterTheWatchsReadLowersTheFace() {
    var phone = Phone()
    XCTAssertEqual(end(phone.clock.start(at: at(10)), with: 3, &phone), 3)
    watchKeeps(end(phone.clock.start(at: at(20)), with: 2, &phone), askedAt: 19)
    XCTAssertEqual(unreadFace, "2")
    publish(1, &phone)
    XCTAssertEqual(unreadFace, "1", "a chat read here keeps the list's time and still reaches the face")
  }

  func testAWatchsReadThatEndsBeforeANewerOneStillUpdates() {
    var phone = Phone()
    let forWatch = phone.clock.start(at: at(20))
    let next = phone.clock.start(at: at(30))
    watchKeeps(end(forWatch, with: 2, &phone), askedAt: 19)
    XCTAssertEqual(unreadFace, "2")
    XCTAssertEqual(end(next, with: 4, &phone), 4)
    XCTAssertEqual(unreadFace, "4")
  }
}
