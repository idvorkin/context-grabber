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

  // Story 2001: a newer failure the phone shows overtakes an older read; one only the watch or the background heard
  // moves nothing, so the phone's older read still lands its list.
  func testOnlyAFailureThePhoneShowsOvertakesAnOlderRead() {
    var clock = ChatReadClock()
    let phone = clock.start(at: at(10))
    _ = clock.start(at: at(20))
    XCTAssertEqual(clock.finish(phone), .lands, "the phone's list lands, never left empty")
    XCTAssertEqual(clock.readAt, at(10))
    let older = clock.start(at: at(30))
    let newer = clock.start(at: at(40))
    XCTAssertTrue(clock.mayShow(newer), "the phone shows the newer read's problem")
    XCTAssertEqual(clock.finish(older), .nothing, "the older list never lands over a problem on screen")
    XCTAssertEqual(clock.readAt, at(10))
  }

  private static func list(_ stamp: String) -> [ChatSummary] {
    [ChatSummary(key: "a", title: "A", lastTs: stamp, lastWho: "larry", lastText: "hi", unread: 1)]
  }

  /// Story 2026: the oracle is the chat spec's *A late chat list changes nothing*: a watch read older than a failure
  /// gets nothing, never its own older list.
  func testAWatchReadOlderThanAFailureGetsNothing() {
    let m0 = Self.list("2026-12-03T08:00:00-08:00")
    let m1 = Self.list("2026-12-03T09:00:00-08:00")
    let m2 = Self.list("2026-12-03T10:00:00-08:00")
    var clock = ChatReadClock()
    var cache = ChatListCache()
    let watch = (clock.start(at: at(10)), cache.start())
    let middle = (clock.start(at: at(20)), cache.start())
    let failed = (clock.start(at: at(30)), cache.start())
    XCTAssertNil(cache.answered(failed.1, status: 500, etag: nil, decoded: nil))
    XCTAssertTrue(clock.mayShow(failed.0), "its problem shows")
    XCTAssertEqual(cache.answered(middle.1, status: 200, etag: "e2", decoded: m2)?.rows, m2)
    XCTAssertFalse(clock.mayShow(middle.0), "overtaken by the failure")
    let read = cache.answered(watch.1, status: 200, etag: "e1", decoded: m1)?.rows
    XCTAssertEqual(read, m1)
    var landed = false
    let got = ChatReadClock.watchList(clock.finish(watch.0), read: m1, shown: m0) {
      landed = true
      return $0
    }
    XCTAssertNil(got, "never m1, the oldest read's list")
    XCTAssertFalse(landed)
  }

  func testAWatchReadGetsANewerLandedListOrLandsItsOwn() {
    let m1 = Self.list("2026-12-03T09:00:00-08:00")
    let m2 = Self.list("2026-12-03T10:00:00-08:00")
    var clock = ChatReadClock()
    let watch = clock.start(at: at(10))
    let newer = clock.start(at: at(20))
    XCTAssertEqual(clock.finish(newer), .lands)
    XCTAssertEqual(
      ChatReadClock.watchList(clock.finish(watch), read: m1, shown: m2) { _ in
        XCTFail("lands nothing")
        return []
      }, m2)
    let next = clock.start(at: at(30))
    XCTAssertEqual(ChatReadClock.watchList(clock.finish(next), read: m1, shown: m2) { $0 }, m1)
    XCTAssertEqual(clock.readAt, at(30))
  }
}
