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

  func testAReadOnItsWayDuringAChangeShowsNothingAndTheNextDoes() {
    var clock = ChatReadClock()
    let before = clock.start(at: at(10))
    clock.changed()
    XCTAssertFalse(clock.mayShow(before))
    XCTAssertFalse(clock.hasNewer(than: before))
    let next = clock.start(at: at(20))
    XCTAssertTrue(clock.mayShow(next))
    clock.landed(next)
    XCTAssertTrue(clock.hasNewer(than: before))
  }

  func testAnOlderReadUsesTheNewerListThatLanded() {
    var clock = ChatReadClock()
    let older = clock.start(at: at(10))
    let newer = clock.start(at: at(20))
    XCTAssertTrue(clock.mayShow(newer))
    clock.landed(newer)
    XCTAssertFalse(clock.mayShow(older))
    XCTAssertTrue(clock.hasNewer(than: older))
    clock.changed()
    XCTAssertFalse(clock.hasNewer(than: older))
  }

  func testAnOlderReadHasNoListWhenTheNewerOneFailedOrWasForgotten() {
    var clock = ChatReadClock()
    let older = clock.start(at: at(10))
    let newer = clock.start(at: at(20))
    XCTAssertTrue(clock.mayShow(newer))
    XCTAssertFalse(clock.mayShow(older))
    XCTAssertFalse(clock.hasNewer(than: older))
    clock.landed(newer)
    clock.forget()
    XCTAssertFalse(clock.hasNewer(than: older))
  }

  func testMarkingAChatSeenLeavesAListReadOnItsWayToLand() {
    func row(_ key: String, unread: Int) -> ChatSummary {
      ChatSummary(key: key, title: key, lastTs: "", lastWho: "larry", lastText: "", unread: unread)
    }
    var clock = ChatReadClock()
    let first = clock.start(at: at(10))
    XCTAssertTrue(clock.mayShow(first))
    clock.landed(first)
    var rows = [row("a", unread: 2), row("b", unread: 1)]
    let held = clock.start(at: at(20))

    rows = clock.seen("a", in: rows)
    XCTAssertEqual(rows.map(\.unread), [0, 1])
    XCTAssertEqual(clock.readAt, at(10))

    XCTAssertTrue(clock.mayShow(held))
    clock.landed(held)
    rows = [row("new", unread: 1)] + rows
    XCTAssertEqual(rows.map(\.key), ["new", "a", "b"])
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

  // Story 2001: the watch's Chats read takes its turn among the phone's.
  func testAFinishedReadLandsUsesTheNewerListOrComesToNothing() {
    var clock = ChatReadClock()
    let older = clock.start(at: at(10))
    let newer = clock.start(at: at(20))
    XCTAssertEqual(clock.finish(newer), .lands)
    XCTAssertEqual(clock.finish(older), .useShown)
    XCTAssertEqual(clock.readAt, at(20))
    let overtaken = clock.start(at: at(30))
    let failed = clock.start(at: at(40))
    XCTAssertTrue(clock.mayShow(failed), "the newest read may show its problem")
    XCTAssertEqual(clock.finish(overtaken), .nothing)
    XCTAssertEqual(clock.readAt, at(20))
  }

  // Story 2001: a newer read that failed still overtakes an older one, so the watch never gets the older list.
  func testANewerFailedReadOvertakesAnOlderOne() {
    var clock = ChatReadClock()
    let first = clock.start(at: at(10))
    XCTAssertEqual(clock.finish(first), .lands)
    let older = clock.start(at: at(20))
    let newer = clock.start(at: at(30))
    clock.failed(newer)
    XCTAssertEqual(clock.finish(older), .nothing, "the older list never lands")
    XCTAssertEqual(clock.readAt, at(10), "the list's time stays as it was")
    let next = clock.start(at: at(40))
    XCTAssertEqual(clock.finish(next), .lands, "a read after the failure still lands")
  }
}
