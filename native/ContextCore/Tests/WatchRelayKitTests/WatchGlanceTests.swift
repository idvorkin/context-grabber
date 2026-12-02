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
    XCTAssertEqual(glance(-2, at: 1).decisions, 0)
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
    XCTAssertEqual(WatchGlance.from(userInfo: try sent.userInfo()), sent)
    XCTAssertNil(WatchGlance.from(userInfo: ["other": 1]))
  }

  func testEachComplicationsLinkLandsOnItsScreen() {
    XCTAssertEqual(WatchLink.decisions.url.absoluteString, "grabberwatch://decisions")
    XCTAssertEqual(WatchLink.newChat.url.absoluteString, "grabberwatch://new-chat")
    for link in WatchLink.allCases { XCTAssertEqual(WatchLink(link.url), link) }
    XCTAssertNil(WatchLink(URL(string: "grabberwatch://elsewhere")!))
    XCTAssertNil(WatchLink(URL(string: "grabber://decisions")!))
  }
}
