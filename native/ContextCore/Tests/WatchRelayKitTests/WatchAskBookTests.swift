// #1599, stories 1730–1734, 1741: an ask's screen while reads and an answer overlap. The oracle is the spec's
// *Decisions*: one tap answers once, its result stays until the next tap, and opening an ask reads it again.

import XCTest

@testable import WatchRelayKit

final class WatchAskBookTests: XCTestCase {
  private let option = WatchOption(key: "a", label: "Ship it", mark: nil)
  private var ask: WatchAsk { version("v1") }

  private func version(_ v: String) -> WatchAsk {
    WatchAsk(id: "x", title: v, context: "", options: [option], updatedAt: v)
  }

  private func routed(_ reply: WatchReply) -> WatchRouted {
    var misses: [WatchPath: WatchUnavailable] = [:]
    if case .unavailable(let why) = reply { misses[.relay] = why }
    return WatchRouted(reply: reply, path: .relay, tried: [.relay], misses: misses)
  }

  private func opened() -> WatchAskBook {
    var book = WatchAskBook()
    book.landList(book.startList(), routed(.asks([ask])))
    book.visit("x")
    return book
  }

  func testAReadDuringAnAnswerNeverLeavesItSending() {
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    let read = book.startRead("x")
    XCTAssertFalse(book.landAnswer("x", with: option, routed(.answered(ask: "x", .refused("no")))))
    book.landRead("x", read, routed(.ask(id: "x", .open(ask))))
    XCTAssertFalse(book.screen("x").sending)
    XCTAssertFalse(book.screen("x").loading)
    XCTAssertEqual(book.screen("x").problem, "no")
    XCTAssertTrue(book.startAnswer("x"))
  }

  func testAReadBegunBeforeATapNeverLetsASecondTapOut() {
    var book = opened()
    let read = book.startRead("x")
    XCTAssertTrue(book.startAnswer("x"))
    book.landRead("x", read, routed(.ask(id: "x", .open(ask))))
    XCTAssertTrue(book.screen("x").sending)
    XCTAssertFalse(book.startAnswer("x"))
  }

  func testReadsBegunBeforeAnAnswerLandsNeverBringTheAskBack() {
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    let read = book.startRead("x")
    let list = book.startList()
    _ = book.landAnswer("x", with: option, routed(.answered(ask: "x", .done)))
    book.landRead("x", read, routed(.ask(id: "x", .open(ask))))
    book.landList(list, routed(.asks([ask])))
    XCTAssertTrue(book.screen("x").finished)
    XCTAssertEqual(book.asks, [])
  }

  func testAnOlderListNeverReplacesANewerOne() {
    var book = WatchAskBook()
    let old = book.startList()
    book.landList(book.startList(), routed(.asks([])))
    book.landList(old, routed(.asks([ask])))
    XCTAssertEqual(book.asks, [])
  }

  func testAnUnconfirmedAnswerIsReadAgainAndItsLineStays() {
    var book = opened()
    _ = book.startAnswer("x")
    XCTAssertTrue(book.landAnswer("x", with: option, routed(.answered(ask: "x", .unconfirmed))))
    for _ in 1...2 { book.landRead("x", book.startRead("x"), routed(.ask(id: "x", .open(ask)))) }
    XCTAssertEqual(book.screen("x").note, WatchAnswer.unconfirmedLine)
    XCTAssertFalse(book.screen("x").finished)
  }

  func testAReadWithNoRecordedAnswerKeepsTheOneTapped() {
    var book = opened()
    _ = book.startAnswer("x")
    _ = book.landAnswer("x", with: option, routed(.answered(ask: "x", .done)))
    book.landRead("x", book.startRead("x"), routed(.ask(id: "x", .finished(recorded: nil))))
    XCTAssertEqual(book.screen("x").recorded, "Ship it")
  }

  func testAFailedReadOfAKnownAskSaysSoBesideItsOptions() {
    var book = opened()
    book.landRead("x", book.startRead("x"), routed(.unavailable(.notSent)))
    XCTAssertEqual(book.screen("x").readProblem, "Can't reach your iPhone")
    XCTAssertEqual(book.screen("x").ask, ask)
    book.landRead("x", book.startRead("x"), routed(.ask(id: "x", .open(ask))))
    XCTAssertNil(book.screen("x").readProblem)
  }

  func testAFreshVisitShowsAWokenAskAsListedWithoutOldLines() {
    var book = opened()
    _ = book.startAnswer("x")
    _ = book.landAnswer("x", with: option, routed(.answered(ask: "x", .alreadyAnswered)))
    book.landList(book.startList(), routed(.asks([version("v2")])))
    book.visit("x")
    XCTAssertEqual(book.screen("x"), WatchAskScreen(ask: version("v2")))
  }

  func testAWrongReplyToAnAnswerIsUnconfirmed() {
    var book = opened()
    _ = book.startAnswer("x")
    XCTAssertTrue(book.landAnswer("x", with: option, routed(.asks([]))))
    XCTAssertEqual(book.screen("x").note, WatchAnswer.unconfirmedLine)
  }
}
