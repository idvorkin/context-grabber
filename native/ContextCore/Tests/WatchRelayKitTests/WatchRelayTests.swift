// #1599, stories 1717 and 1721: the watch's requests and the phone's answers survive the WatchConnectivity trip, and
// the Chats list is the phone's own list, in its order, without archived threads, with rows a wrist can show.

import ChatWireKit
import WatchRelayKit
import XCTest

final class WatchRelayTests: XCTestCase {
  private func summary(
    _ key: String, archived: Bool = false, unread: Int = 0, text: String = "hi", who: String = "larry"
  )
    -> ChatSummary
  {
    ChatSummary(
      key: key, title: "T \(key)", lastTs: "2026-12-02T10:00:00Z", lastWho: who, lastText: text, unread: unread,
      archived: archived)
  }

  func testTheListKeepsThePhonesOrderAndLeavesOutArchivedThreads() {
    let rows = WatchRelay.threads([summary("b"), summary("x", archived: true), summary("a")])
    XCTAssertEqual(rows.map(\.key), ["b", "a"])
  }

  func testTheListIsCappedAtItsLimit() {
    XCTAssertEqual(WatchRelay.threads((0..<50).map { summary("k\($0)") }, limit: 30).count, 30)
  }

  func testARowSaysWhoSpokeLastAndWhetherItIsUnread() {
    let larry = WatchThread(summary("a", unread: 2, who: "larry"))
    XCTAssertEqual(larry.speaker, "Larry")
    XCTAssertTrue(larry.unread)
    XCTAssertEqual(WatchThread(summary("b", who: "igor")).speaker, "You")
    XCTAssertFalse(WatchThread(summary("b", who: "igor")).unread)
    XCTAssertEqual(larry.lastAt, ISO8601DateFormatter().date(from: "2026-12-02T10:00:00Z"))
  }

  func testALongLastMessageIsCutAtAWordOnOneLine() {
    let long = "first line\n" + String(repeating: "word ", count: 60)
    let row = WatchThread(summary("a", text: long))
    XCTAssertLessThanOrEqual(row.lastText.count, WatchThread.textLimit)
    XCTAssertTrue(row.lastText.hasSuffix("…"))
    XCTAssertFalse(row.lastText.contains("\n"))
    XCTAssertTrue(row.lastText.hasPrefix("first line word"))
    XCTAssertEqual(WatchRelay.trim("short", to: 10), "short")
  }

  func testARequestAndAReplyRoundTripThroughAWatchConnectivityMessage() throws {
    XCTAssertEqual(try WatchRelay.request(from: WatchRelay.message(.threads)), .threads)
    let reply = WatchReply.threads([WatchThread(summary("a"))])
    XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(reply)), reply)
    let failed = WatchReply.failed(reason: "The Cockpit didn't answer")
    XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(failed)), failed)
    let away = WatchReply.unavailable(WatchUnavailable(.phoneOffCockpit, "offline"))
    XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(away)), away)
  }

  func testAMessageWithoutABodyIsAnError() {
    XCTAssertThrowsError(try WatchRelay.request(from: ["other": 1])) {
      XCTAssertEqual($0 as? WatchRelay.MissingBody, WatchRelay.MissingBody())
    }
  }
}
