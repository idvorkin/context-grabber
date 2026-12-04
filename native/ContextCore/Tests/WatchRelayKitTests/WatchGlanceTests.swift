// Stories 1755–1757: the watch face's count and links. The oracle is the spec's *Complications*: a dash before any
// count, never a made-up 0; the newest count wins, an older one arriving late changes nothing; a tap lands directly.

import WatchRelayKit
import XCTest

final class WatchGlanceTests: XCTestCase {
  private func glance(_ n: Int, at t: TimeInterval) -> WatchGlance {
    WatchGlance(decisions: n, countedAt: Date(timeIntervalSince1970: t))
  }

  func testADashBeforeAnyCountNeverAMadeUpZero() {
    XCTAssertEqual(WatchGlance.count(nil), "–")
    XCTAssertEqual(WatchGlance.line(nil), "Decisions")
    XCTAssertEqual(WatchGlance.count(glance(0, at: 1)), "0")
  }

  func testTheLineReadsAsWords() {
    XCTAssertEqual(WatchGlance.line(glance(0, at: 1)), "No decisions")
    XCTAssertEqual(WatchGlance.line(glance(1, at: 1)), "1 decision")
    XCTAssertEqual(WatchGlance.line(glance(3, at: 1)), "3 decisions")
  }

  func testANegativeCountIsZero() {
    XCTAssertEqual(glance(-2, at: 1).count, 0)
  }

  func testTheNewestCountWinsAndALateOlderOneChangesNothing() {
    XCTAssertEqual(WatchGlance.newest(nil, glance(2, at: 10)), glance(2, at: 10))
    XCTAssertEqual(WatchGlance.newest(glance(2, at: 10), glance(1, at: 20)), glance(1, at: 20))
    XCTAssertEqual(WatchGlance.newest(glance(1, at: 20), glance(2, at: 10)), glance(1, at: 20))
  }

  func testKeptInTheSharedDefaultsOnlyWhenItChanges() throws {
    let suite = "WatchGlanceTests-\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    XCTAssertNil(WatchGlance.read(from: defaults))
    XCTAssertTrue(WatchGlance.keep(glance(2, at: 10), in: defaults))
    XCTAssertFalse(WatchGlance.keep(glance(2, at: 10), in: defaults))
    XCTAssertFalse(WatchGlance.keep(glance(5, at: 5), in: defaults), "an older count is not kept")
    XCTAssertTrue(WatchGlance.keep(glance(1, at: 20), in: defaults))
    XCTAssertEqual(WatchGlance.read(from: defaults), glance(1, at: 20))
    XCTAssertFalse(WatchGlance.keep(glance(1, at: 30), in: nil))
  }

  func testThePushCrossesFromTheIPhoneIntact() throws {
    let sent = glance(4, at: 1_796_000_000)
    XCTAssertEqual(WatchGlance.glances(from: try WatchGlance.userInfo([sent])), [sent])
    XCTAssertTrue(WatchGlance.glances(from: ["other": 1]).isEmpty)
  }

  // Story 1761: the unread count beside the decisions count, each with its own time.

  private func unread(_ n: Int, at t: TimeInterval) -> WatchGlance {
    WatchGlance(.unread, count: n, countedAt: Date(timeIntervalSince1970: t))
  }

  func testTheUnreadCountReadsAsWords() {
    XCTAssertEqual(WatchGlance.line(nil, .unread), "Unread")
    XCTAssertEqual(WatchGlance.line(unread(0, at: 1), .unread), "No unread chats")
    XCTAssertEqual(WatchGlance.line(unread(1, at: 1), .unread), "1 unread chat")
    XCTAssertEqual(WatchGlance.line(unread(2, at: 1), .unread), "2 unread chats")
    XCTAssertEqual(WatchGlance.caption(unread(2, at: 1), .unread), "unread chats")
    XCTAssertEqual(WatchGlance.caption(glance(1, at: 1), .decisions), "decision waiting")
  }

  func testEachCountKeepsItsOwnTimeSoAFreshOneNeverAgesTheOther() throws {
    let suite = "WatchGlanceTests-\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    XCTAssertTrue(WatchGlance.keep(glance(3, at: 10), in: defaults))
    XCTAssertTrue(WatchGlance.keep(unread(2, at: 50), in: defaults))
    XCTAssertTrue(WatchGlance.keep(glance(1, at: 20), in: defaults), "a newer unread count doesn't block decisions")
    XCTAssertFalse(WatchGlance.keep(unread(9, at: 40), in: defaults))
    XCTAssertEqual(WatchGlance.read(.decisions, from: defaults), glance(1, at: 20))
    XCTAssertEqual(WatchGlance.read(.unread, from: defaults), unread(2, at: 50))
  }

  func testOnePushCarriesBothCounts() throws {
    let info = try WatchGlance.userInfo([glance(3, at: 10), unread(2, at: 11)])
    XCTAssertEqual(WatchGlance.glances(from: info), [glance(3, at: 10), unread(2, at: 11)])
    XCTAssertEqual(WatchGlance.glances(from: try WatchGlance.userInfo([unread(2, at: 11)])), [unread(2, at: 11)])
  }

  func testACountKeptBeforeTheUnreadCountStillReads() throws {
    let suite = "WatchGlanceTests-\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    // The shape #1614 kept and pushed: the decisions count, with no kind.
    defaults.set(Data(#"{"decisions":4,"countedAt":100}"#.utf8), forKey: "watch_glance")
    XCTAssertEqual(WatchGlance.read(.decisions, from: defaults), glance(4, at: 100))
    XCTAssertNil(WatchGlance.read(.unread, from: defaults))
    XCTAssertEqual(
      WatchGlance.glances(from: ["glance": Data(#"{"decisions":4,"countedAt":100}"#.utf8)]), [glance(4, at: 100)])
  }

  func testATypedCountCannotReadTheLegacyDecisionsField() {
    let hybrid = Data(#"{"kind":"unread","decisions":4,"countedAt":100}"#.utf8)
    XCTAssertTrue(WatchGlance.glances(from: ["glance_unread": hybrid]).isEmpty)
  }

  func testEachComplicationsLinkLandsOnItsScreen() {
    XCTAssertEqual(WatchLink.chats.url.absoluteString, "grabberwatch://chats")
    XCTAssertEqual(WatchLink.decisions.url.absoluteString, "grabberwatch://decisions")
    XCTAssertEqual(WatchLink.newChat.url.absoluteString, "grabberwatch://new-chat")
    for link in WatchLink.allCases { XCTAssertEqual(WatchLink(link.url), link) }
    XCTAssertNil(WatchLink(URL(string: "grabberwatch://elsewhere")!))
    XCTAssertNil(WatchLink(URL(string: "grabber://decisions")!))
  }
}
