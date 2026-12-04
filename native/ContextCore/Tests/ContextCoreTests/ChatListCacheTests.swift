import ContextCore
import Foundation
import XCTest

/// Bead context-grabber-zzri (chat spec, *A late chat list changes nothing*).
final class ChatListCacheTests: XCTestCase {
  private let m1 = [ChatListCacheTests.row("2026-12-03T09:00:00-08:00")]
  private let m2 = [ChatListCacheTests.row("2026-12-03T10:00:00-08:00")]

  private static func row(_ stamp: String) -> ChatSummary {
    ChatSummary(key: "a", title: "A", lastTs: stamp, lastWho: "larry", lastText: "hi", unread: 1)
  }

  func testALateBackgroundReadNeverNotifiesASeenReplyAgain() throws {
    var cache = ChatListCache()
    let background = cache.start()
    let foreground = cache.start()
    var notified = ["a": "2026-12-03T08:00:00-08:00"]
    let seen = try XCTUnwrap(cache.answered(foreground, status: 200, etag: "e2", decoded: m2))
    notified = ChatNotify.record(seen.rows, into: notified)

    let late = try XCTUnwrap(cache.answered(background, status: 200, etag: "e1", decoded: m1))
    XCTAssertEqual(late.newest, m2)
    XCTAssertTrue(ChatNotify.due(late.newest, notified: notified).isEmpty)
    notified = ChatNotify.record(late.newest, into: notified)
    XCTAssertTrue(ChatNotify.due(m2, notified: notified).isEmpty, "the next check has nothing new")
  }

  func testALateBackgroundReadStillNotifiesWhatANewerUnseenReadFound() throws {
    var cache = ChatListCache()
    let background = cache.start()
    let behindHome = cache.start()
    _ = cache.answered(behindHome, status: 200, etag: "e2", decoded: m2)
    let late = try XCTUnwrap(cache.answered(background, status: 200, etag: "e1", decoded: m1))
    XCTAssertEqual(ChatNotify.due(late.newest, notified: ["a": "2026-12-03T08:00:00-08:00"]), m2)
  }

  func testTheWatermarkNeverMovesBack() {
    let after = ChatNotify.record(m1, into: ChatNotify.record(m2, into: [:]))
    XCTAssertEqual(after["a"], "2026-12-03T10:00:00-08:00")
    XCTAssertEqual(ChatNotify.record(m2, into: ["a": "2026-12-03T09:00:00-08:00"])["a"], "2026-12-03T10:00:00-08:00")
    let utc = ChatNotify.record("a", "2026-12-03T18:30:00+00:00", into: ["a": "2026-12-03T10:00:00-08:00"])
    XCTAssertEqual(utc["a"], "2026-12-03T18:30:00+00:00", "by time, not by its letters")
    XCTAssertEqual(ChatNotify.record("a", "", into: ["a": "x"])["a"], "x")
    XCTAssertEqual(
      ChatNotify.record("a", "2026-12-03T09:00:00-08:00", into: ["a": "x"])["a"], "2026-12-03T09:00:00-08:00")
  }

  func testALateAnswerNeverReplacesTheNewerEtag() throws {
    var cache = ChatListCache()
    let older = cache.start()
    let newer = cache.start()
    _ = cache.answered(newer, status: 200, etag: "e2", decoded: m2)
    XCTAssertEqual(cache.answered(older, status: 200, etag: "e1", decoded: m1)?.rows, m1)
    let next = cache.start()
    XCTAssertEqual(next.poll.etag, "e2")
    XCTAssertEqual(cache.answered(next, status: 304, etag: nil, decoded: nil)?.rows, m2)
  }

  func testALateFailureNeverClearsTheNewerEtag() {
    var cache = ChatListCache()
    let older = cache.start()
    let newer = cache.start()
    _ = cache.answered(newer, status: 200, etag: "e2", decoded: m2)
    XCTAssertNil(cache.answered(older, status: 502, etag: nil, decoded: nil))
    XCTAssertEqual(cache.start().poll.etag, "e2")
  }

  func testALate304IsTheRowsItsOwnEtagNamed() throws {
    var cache = ChatListCache()
    let first = cache.start()
    _ = cache.answered(first, status: 200, etag: "e1", decoded: m1)
    let older = cache.start()
    let newer = cache.start()
    _ = cache.answered(newer, status: 200, etag: "e2", decoded: m2)
    let late = try XCTUnwrap(cache.answered(older, status: 304, etag: "e1", decoded: nil))
    XCTAssertEqual(late.rows, m1)
    XCTAssertEqual(late.newest, m2)
    XCTAssertEqual(cache.start().poll.etag, "e2")
  }

  func testAFailureInOrderMakesTheNextReadWhole() throws {
    var cache = ChatListCache()
    let first = cache.start()
    _ = cache.answered(first, status: 200, etag: "e1", decoded: m1)
    let older = cache.start()
    let failed = cache.start()
    XCTAssertNil(cache.answered(failed, status: 500, etag: nil, decoded: nil))
    let late = try XCTUnwrap(cache.answered(older, status: 200, etag: "e2", decoded: m2))
    XCTAssertEqual(late.newest, m2, "older than a failure, yet the newest that got through")
    XCTAssertNil(cache.start().poll.etag)
  }

  func testAListOlderThanAFailureStillBeatsAnOlderOne() throws {
    var cache = ChatListCache()
    let oldest = cache.start()
    let middle = cache.start()
    let failed = cache.start()
    XCTAssertNil(cache.answered(failed, status: 500, etag: nil, decoded: nil))
    XCTAssertEqual(cache.answered(middle, status: 200, etag: "e2", decoded: m2)?.newest, m2)
    let late = try XCTUnwrap(cache.answered(oldest, status: 200, etag: "e1", decoded: m1))
    XCTAssertEqual(late.rows, m1)
    XCTAssertEqual(late.newest, m2)
    XCTAssertNil(cache.start().poll.etag)
  }

  func testA304WithNothingHeldIsAFailure() {
    var cache = ChatListCache()
    let read = cache.start()
    XCTAssertNil(cache.answered(read, status: 304, etag: "e", decoded: nil))
    XCTAssertNil(cache.start().poll.etag)
  }

  func testA200WithoutAnEtagSendsNone() {
    var cache = ChatListCache()
    let first = cache.start()
    _ = cache.answered(first, status: 200, etag: "e1", decoded: m1)
    let second = cache.start()
    _ = cache.answered(second, status: 200, etag: nil, decoded: m2)
    XCTAssertNil(cache.start().poll.etag)
  }
}
