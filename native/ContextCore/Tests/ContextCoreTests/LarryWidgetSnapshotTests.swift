// Stories 1781–1787: what the Larry widget shows. The oracle is the spec's *What Igor sees* and *Never a made-up 0*.

import ContextCore
import XCTest

final class LarryWidgetSnapshotTests: XCTestCase {
  private func at(_ t: TimeInterval) -> Date { Date(timeIntervalSince1970: t) }

  private func asks(_ rows: [(String, String, String)]) throws -> [ChatAsk] {
    let list = rows.map { id, title, updated in
      [
        "id": id, "title": title, "context": "", "options": [], "recommendation_key": "", "default": "",
        "status": "open", "updated_at": updated, "expired": false,
      ] as [String: Any]
    }
    let data = try JSONSerialization.data(withJSONObject: ["ok": true, "asks": list])
    return try XCTUnwrap(ChatDecisions.asks(data))
  }

  private func thread(_ key: String, unread: Int = 0, done: Bool = false, pinned: Bool = false, count: Int = 1)
    -> ChatSummary
  {
    ChatSummary(
      key: key, title: "Title \(key)", count: count, lastTs: "2026-12-03T10:00:00-08:00", lastWho: "larry",
      lastText: "hi", unread: unread, done: done, pinned: pinned)
  }

  func testBeforeAnyReadTheCountIsADash() {
    XCTAssertEqual(LarryWidgetSnapshot().countText(now: at(0)), "–")
    XCTAssertNil(LarryWidgetSnapshot().chats)
    XCTAssertNil(LarryWidgetSnapshot().readAt)
  }

  func testTheNewestDecisionIsTheOneChangedMostRecently() throws {
    var s = LarryWidgetSnapshot()
    let rows = try asks([
      ("a", "Old", "2026-12-01T10:00:00Z"), ("b", "New", "2026-12-03T02:00:00-08:00"),
      ("c", "Middle", "2026-12-03T09:00:00Z"),
    ])
    XCTAssertEqual(s.take(.init(asks: rows, readAt: at(100))), true)
    XCTAssertEqual(s.countText(now: at(110)), "3")
    XCTAssertEqual(s.newest?.id, "b")
    XCTAssertEqual(s.newest?.title, "New")
  }

  func testAFresh0ShowsAndAnOld0IsADash() throws {
    var s = LarryWidgetSnapshot()
    _ = s.take(.init(asks: [], readAt: at(100)))
    XCTAssertEqual(s.countText(now: at(3700)), "0")
    XCTAssertEqual(s.countText(now: at(3701)), "–")
    XCTAssertNil(s.newest)
    XCTAssertTrue(s.isOld(now: at(3701)))
    XCTAssertEqual(s.turnsStale(after: at(200)), [at(3701)])
    XCTAssertEqual(s.turnsStale(after: at(4000)), [])
  }

  func testInMediumAnyOldCountIsADash() throws {
    var s = LarryWidgetSnapshot()
    _ = s.take(.init(asks: try asks([("a", "One", "2026-12-01T10:00:00Z")]), readAt: at(100)))
    XCTAssertEqual(s.countText(now: at(3700), large: false), "1")
    XCTAssertEqual(s.countText(now: at(3701), large: false), "–")
  }

  func testAnOldCountAboveZeroStays() throws {
    var s = LarryWidgetSnapshot()
    _ = s.take(.init(asks: try asks([("a", "One", "2026-12-01T10:00:00Z")]), readAt: at(100)))
    XCTAssertEqual(s.countText(now: at(99_999)), "1")
  }

  func testAnOlderReadNeverReplacesANewerOne() throws {
    var s = LarryWidgetSnapshot()
    _ = s.take(.init(asks: try asks([("a", "One", "2026-12-01T10:00:00Z")]), readAt: at(100)))
    XCTAssertEqual(s.take(.init(asks: [], readAt: at(90))), false)
    XCTAssertEqual(s.countText(now: at(110)), "1")
    _ = s.take(.init(threads: [thread("t")], readAt: at(100)))
    XCTAssertEqual(s.take(.init(threads: [], readAt: at(90))), false)
    XCTAssertEqual(s.chats?.rows.map(\.key), ["t"])
  }

  func testTheChatsAreLiveOnlyAtMostFourInTheListsOrder() {
    let rows = [
      thread("p", pinned: true), thread("a"), thread("done", done: true), thread("b", unread: 2), thread("c"),
      thread("d"),
    ]
    let chats = LarryWidgetSnapshot.Chats(threads: rows, readAt: at(1))
    XCTAssertEqual(chats.rows.map(\.key), ["p", "a", "b", "c"])
    XCTAssertEqual(chats.rows.map(\.unread), [false, false, true, false])
    XCTAssertEqual(chats.rows[0].speaker, "Larry")
    XCTAssertNil(LarryWidgetSnapshot.Chats(threads: [thread("e", count: 0)], readAt: at(1)).rows[0].lastAt)
  }

  func testARowsLinkOpensThatChat() {
    let row = LarryWidgetSnapshot.Chats(threads: [thread("igor2-88g.9/odd&key")], readAt: at(1)).rows[0]
    XCTAssertEqual(AppLink.parse(row.link).route, .larryWidget(.chat(thread: "igor2-88g.9/odd&key")))
  }

  func testReadsEveryTenMinutesKeepAnUnchanged0Current() {
    var s = LarryWidgetSnapshot()
    for minute in stride(from: 0, through: 120, by: 10) {
      let now = at(Double(minute) * 60)
      XCTAssertTrue(s.take(.init(asks: [], readAt: now)), "each read draws the widget again")
      XCTAssertEqual(s.countText(now: now.addingTimeInterval(60)), "0")
      XCTAssertEqual(s.readAt, now)
    }
  }

  func testTheSameReadingAgainDrawsNothing() {
    var s = LarryWidgetSnapshot()
    XCTAssertTrue(s.take(.init(threads: [thread("a")], readAt: at(0))))
    XCTAssertFalse(s.take(.init(threads: [thread("a")], readAt: at(0))))
    XCTAssertTrue(s.take(.init(threads: [thread("a", unread: 1)], readAt: at(0))), "a change made here")
  }

  func testTheAgeIsTheOlderRead() {
    var s = LarryWidgetSnapshot()
    _ = s.take(.init(asks: [], readAt: at(50)))
    _ = s.take(.init(threads: [], readAt: at(100)))
    XCTAssertEqual(s.readAt, at(50))
  }

  func testItIsKeptAndReadBack() throws {
    var s = LarryWidgetSnapshot()
    _ = s.take(.init(asks: try asks([("a", "One", "2026-12-01T10:00:00Z")]), readAt: at(100)))
    _ = s.take(.init(threads: [thread("a")], readAt: at(100)))
    XCTAssertEqual(LarryWidgetSnapshot.decode(s.encoded()), s)
    XCTAssertNil(LarryWidgetSnapshot.decode(Data("junk".utf8)))
  }
}
