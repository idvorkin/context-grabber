// #1599, stories 1717 and 1721: the watch's requests and the phone's answers survive the WatchConnectivity trip, and
// the Chats list is the phone's own list, with rows a wrist can show.

import ChatWireKit
import Foundation
import WatchRelayKit
import XCTest

final class WatchRelayTests: XCTestCase {
  private func summary(
    _ key: String, count: Int = 1, done: Bool = false, archived: Bool = false, unread: Int = 0, who: String = "larry"
  )
    -> ChatSummary
  {
    ChatSummary(
      key: key, title: "T \(key)", count: count, lastTs: "2026-12-02T10:00:00Z", lastWho: who,
      lastText: "Private message", unread: unread, done: done, archived: archived)
  }

  func testTheListKeepsAllPhoneThreadsInOrderIncludingDone() {
    let live = (1...35).map { summary("live-\($0)") }
    let rows = WatchRelay.threads(
      [summary("done", done: true)] + live + [summary("archived", done: true, archived: true)])
    XCTAssertEqual(rows.map(\.key), ["done"] + (1...35).map { "live-\($0)" } + ["archived"])
    XCTAssertEqual(rows.filter(\.done).map(\.key), ["done", "archived"])
  }

  func testARowSaysWhoSpokeLastAndWhetherItIsUnread() {
    let larry = WatchThread(summary("a", unread: 2, who: "larry"))
    XCTAssertEqual(larry.speaker, "Larry")
    XCTAssertTrue(larry.unread)
    XCTAssertEqual(WatchThread(summary("b", who: "igor")).speaker, "You")
    XCTAssertFalse(WatchThread(summary("b", who: "igor")).unread)
    XCTAssertEqual(larry.lastAt, ISO8601DateFormatter().date(from: "2026-12-02T10:00:00Z"))
  }

  func testAnEmptyThreadShowsNoLastSpeakerOrTime() {
    let row = WatchThread(summary("empty", count: 0, who: ""))
    XCTAssertEqual(row.title, "T empty")
    XCTAssertNil(row.speaker)
    XCTAssertNil(row.lastAt)
  }

  func testThreadsRequestUsesTheWatchConnectivityBody() throws {
    let json = #"{"threads":{}}"#
    XCTAssertEqual(try WatchRelay.request(from: ["body": Data(json.utf8)]), .threads)
    try assertBody(WatchRelay.message(WatchRequest.threads), equals: json)
  }

  func testThreadsReplyCarriesOnlyRowMetadataAndUsesUnixSeconds() throws {
    let json = """
      {"threads":{"_0":[{"key":"a","title":"T a","speaker":"Larry","lastAt":1796205600,"unread":true,"done":false}]}}
      """
    let row = WatchThread(
      key: "a", title: "T a", speaker: "Larry", lastAt: Date(timeIntervalSince1970: 1_796_205_600), unread: true,
      done: false)
    XCTAssertEqual(try WatchRelay.reply(from: ["body": Data(json.utf8)]), .threads([row]))
    let projected = WatchThread(summary("a", unread: 1))
    try assertBody(WatchRelay.message(.threads([projected])), equals: json)
  }

  func testFailureRepliesUseTheWireReasons() throws {
    let cases: [(WatchReply, String)] = [
      (.failed(reason: "Already answered"), #"{"failed":{"reason":"Already answered"}}"#),
      (.unavailable(.notSent), #"{"unavailable":{"_0":"notSent"}}"#),
      (.unavailable(.noReply), #"{"unavailable":{"_0":"noReply"}}"#),
      (.unavailable(.phoneOffCockpit), #"{"unavailable":{"_0":"phoneOffCockpit"}}"#),
    ]
    for (reply, json) in cases {
      XCTAssertEqual(try WatchRelay.reply(from: ["body": Data(json.utf8)]), reply)
      try assertBody(WatchRelay.message(reply), equals: json)
    }
  }

  private func assertBody(
    _ message: [String: Any], equals json: String, file: StaticString = #filePath, line: UInt = #line
  ) throws {
    XCTAssertEqual(Array(message.keys), ["body"], file: file, line: line)
    let data = try XCTUnwrap(message["body"] as? Data, file: file, line: line)
    let actual = try JSONSerialization.jsonObject(with: data) as? NSDictionary
    let expected = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary)
    XCTAssertEqual(actual, expected, file: file, line: line)
  }

  func testAMessageWithoutABodyIsAnError() {
    XCTAssertThrowsError(try WatchRelay.request(from: ["other": 1])) {
      XCTAssertEqual($0 as? WatchRelay.MissingBody, WatchRelay.MissingBody())
    }
  }
}
