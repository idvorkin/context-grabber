//  Stories 2007–2010: the Smart Stack card's reading, its age, its push and its link.

import XCTest

@testable import WatchRelayKit

final class WatchDecisionCardTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_800_000_000)

  private func ask(_ id: String = "igor2-88g.1", title: String = "Ship it?", recommended: String? = "Ship") -> WatchAsk
  {
    WatchAsk(
      id: id, title: title, context: "long",
      options: [
        WatchOption(key: "w", label: "Wait", mark: "Default"),
        WatchOption(key: "s", label: recommended ?? "Ship", mark: recommended == nil ? nil : "Recommended"),
      ])
  }

  private func glance(_ asks: [WatchAsk], minutesAgo: Double = 1) -> WatchGlance {
    WatchGlance(asks: asks, countedAt: now.addingTimeInterval(-60 * minutesAgo))
  }

  func testTheFirstDecisionAndItsRecommendedOption() {
    guard case .waiting(2, let top?) = WatchDecisionCard(glance([ask(), ask("b", title: "Other")]), at: now) else {
      return XCTFail("no decision")
    }
    XCTAssertEqual([top.id, top.title, top.recommended], ["igor2-88g.1", "Ship it?", "Ship"])
  }

  func testADefaultAloneIsNotARecommendation() {
    XCTAssertNil(glance([ask(recommended: nil)]).top?.recommended)
  }

  func testAnHourOldReadingIsOldAndCarriesNoRecommendation() {
    XCTAssertEqual(WatchDecisionCard(glance([ask()], minutesAgo: 60), at: now), .old(count: 1, title: "Ship it?"))
    XCTAssertEqual(WatchDecisionCard(glance([], minutesAgo: 90), at: now), .old(count: 0, title: nil))
    guard case .waiting = WatchDecisionCard(glance([ask()], minutesAgo: 59), at: now) else {
      return XCTFail("59 minutes is current")
    }
  }

  func testNoneAndUnknownAreDifferent() {
    XCTAssertEqual(WatchDecisionCard(glance([]), at: now), .none)
    XCTAssertEqual(WatchDecisionCard(nil, at: now), .unknown)
  }

  func testAnOlderIPhonesCountShowsTheNumberOnly() {
    XCTAssertEqual(
      WatchDecisionCard(WatchGlance(decisions: 3, countedAt: now), at: now), .waiting(count: 3, top: nil))
  }

  func testThePushCarriesTheDecisionAndStaysSmall() throws {
    let long = String(repeating: "word ", count: 400)
    let sent = glance([ask(title: long, recommended: long)])
    let info = try WatchGlance.userInfo([sent])
    XCTAssertEqual(WatchGlance.glances(from: info).first, sent)
    XCTAssertLessThan(try XCTUnwrap(info["glance"] as? Data).count, 1000)
  }

  func testAPushOfManyByteCharactersStaysSmall() throws {
    // A family emoji is one character but 25 bytes of UTF-8: a character limit alone let this push reach 4.6 KB.
    let family = String(repeating: "👨‍👩‍👧‍👦", count: 200)
    let info = try WatchGlance.userInfo([glance([ask(title: family, recommended: family)])])
    let sent = try XCTUnwrap(WatchGlance.glances(from: info).first?.top)
    XCTAssertTrue(sent.title.hasPrefix("👨‍👩‍👧‍👦"))
    XCTAssertLessThan(try XCTUnwrap(info["glance"] as? Data).count, 1000)
  }

  func testADifferentTopDecisionIsSentAtTheSameCount() {
    var feeds = WatchGlanceFeeds()
    XCTAssertTrue(feeds.offer(glance([ask()], minutesAgo: 3)))
    XCTAssertFalse(feeds.offer(glance([ask()], minutesAgo: 2)), "nothing it shows changed")
    XCTAssertTrue(feeds.offer(glance([ask("b", title: "Other")], minutesAgo: 1)))
    XCTAssertEqual(feeds.current(.decisions)?.top?.id, "b")
  }

  func testALateOlderReadingNeverReplacesTheDecision() {
    let newer = glance([ask("b")], minutesAgo: 1)
    XCTAssertEqual(WatchGlance.newest(newer, glance([ask()], minutesAgo: 5)), newer)
  }

  func testATapOpensThatDecision() {
    XCTAssertEqual(WatchAskLink.askID(from: WatchDecisionCard.url(glance([ask()]))), "igor2-88g.1")
    XCTAssertEqual(WatchDecisionCard.url(glance([])), WatchLink.decisions.url)
    XCTAssertEqual(WatchDecisionCard.url(nil), WatchLink.decisions.url)
    XCTAssertNil(WatchLink(WatchDecisionCard.url(glance([ask()]))), "not another complication's link")
  }

  func testOnlyADecisionsOwnLinkIsRead() {
    XCTAssertNil(WatchAskLink.url("a/b"))
    for bad in ["grabberwatch://ask", "grabberwatch://ask/a/b", "https://ask/a", "grabberwatch://ask/a%20b"] {
      XCTAssertNil(URL(string: bad).flatMap(WatchAskLink.askID(from:)), bad)
    }
  }
}
