// Stories 1791–1793: the oracle is the chat spec's *How old a list is*: full reads land in the order they began, and
// only a full read moves the time.

import ContextCore
import XCTest

final class ChatReadClockTests: XCTestCase {
  private func at(_ t: TimeInterval) -> Date { Date(timeIntervalSince1970: t) }

  func testALateOlderReadShowsNothingAndKeepsTheTime() {
    var clock = ChatReadClock()
    let older = clock.start(at: at(10))
    let newer = clock.start(at: at(20))
    XCTAssertTrue(clock.mayShow(newer))
    clock.landed(newer)
    XCTAssertFalse(clock.mayShow(older))
    XCTAssertEqual(clock.readAt, at(20))
  }

  func testAChangeHereKeepsTheTime() {
    var clock = ChatReadClock()
    let read = clock.start(at: at(10))
    XCTAssertTrue(clock.mayShow(read))
    clock.landed(read)
    clock.changed()
    XCTAssertEqual(clock.readAt, at(10))
  }

  func testAReadOnItsWayDuringAChangeIsOvertakenAndTheNextIsNot() {
    var clock = ChatReadClock()
    let before = clock.start(at: at(10))
    clock.changed()
    XCTAssertTrue(clock.isOvertaken(before))
    XCTAssertFalse(clock.isOvertaken(clock.start(at: at(20))))
  }

  func testMarkingAChatSeenLeavesAListReadOnItsWayToLand() {
    var clock = ChatReadClock()
    let shown = clock.start(at: at(10))
    XCTAssertTrue(clock.mayShow(shown))
    clock.landed(shown)
    let onItsWay = clock.start(at: at(20))
    // Marked seen here: the list changes, the clock isn't told.
    XCTAssertTrue(clock.mayShow(onItsWay))
    XCTAssertFalse(clock.isOvertaken(onItsWay))
    clock.landed(onItsWay)
    XCTAssertEqual(clock.readAt, at(20))
  }

  func testOfflineForgetsTheTimeUntilTheNextRead() {
    var clock = ChatReadClock()
    XCTAssertNil(clock.readAt)
    let read = clock.start(at: at(10))
    clock.landed(read)
    clock.forget()
    XCTAssertNil(clock.readAt)
    clock.landed(clock.start(at: at(30)))
    XCTAssertEqual(clock.readAt, at(30))
  }
}
