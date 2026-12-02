// #1599, story 1718: a thread's last messages on the wrist. The oracle is the spec's *A thread*: about ten, oldest at
// the top, each saying who wrote it, long ones wrapped.

import ChatWireKit
import WatchRelayKit
import XCTest

final class WatchMessagesTests: XCTestCase {
  private func message(_ n: Int, who: String = "larry", text: String? = nil, author: String? = nil) -> ChatMessage {
    ChatMessage(
      id: "m\(n)", ts: "2026-12-02T10:\(String(format: "%02d", n)):00Z", who: who, text: text ?? "m\(n)", author: author
    )
  }

  func testTheLastTenShowOldestFirst() {
    let rows = WatchRelay.lastMessages((1...14).map { message($0) })
    XCTAssertEqual(rows.map(\.id), (5...14).map { "m\($0)" })
  }

  func testEachSaysWhoWroteIt() {
    let rows = WatchRelay.lastMessages([
      message(1, who: "igor"), message(2), message(3, author: "tony"), message(4, author: "coach"),
    ])
    XCTAssertEqual(rows.map(\.speaker), ["You", "Larry", "Tony", "coach"])
    XCTAssertEqual(rows.map(\.fromIgor), [true, false, false, false])
    XCTAssertNotNil(rows[0].at)
  }

  func testSystemRowsAndOpenersAreLeftOut() {
    let rows = WatchRelay.lastMessages([
      ChatMessage(id: "page-opener-1", ts: "", who: "larry", text: "Hi"), message(2, who: "system"), message(3),
    ])
    XCTAssertEqual(rows.map(\.id), ["m3"])
  }

  func testALongMessageKeepsItsLinesAndIsCutAtAWord() {
    let long = "First line\n" + String(repeating: "word ", count: 200)
    let row = WatchMessage(message(1, text: long))
    XCTAssertTrue(row.text.hasPrefix("First line\nword"))
    XCTAssertTrue(row.text.hasSuffix("word…"))
    XCTAssertLessThanOrEqual(row.text.count, WatchMessage.textLimit + 1)
  }

  func testALongRunWithNoBreakNearTheLimitKeepsItsText() {
    let link = WatchMessage(message(1, text: "Look: " + String(repeating: "x", count: 700)))
    XCTAssertEqual(link.text, "Look: " + String(repeating: "x", count: 594) + "…")
    let unspaced = WatchMessage(message(2, text: "First\n" + String(repeating: "字", count: 700)))
    XCTAssertEqual(unspaced.text, "First\n" + String(repeating: "字", count: 594) + "…")
  }

  func testAPictureWithNoTextSaysSo() {
    let row = WatchMessage(ChatMessage(id: "p", ts: "", who: "igor", text: "", attachments: ["a.jpg"]))
    XCTAssertEqual(row.text, "📎 Attachment")
  }

  func testTheThreadRequestAndItsMessagesRoundTrip() throws {
    let request = WatchRequest.thread(key: "igor2-88g.1988")
    XCTAssertEqual(try WatchRelay.request(from: WatchRelay.message(request)), request)
    XCTAssertEqual(request.kind, "thread")
    let reply = WatchReply.messages(key: "k", WatchRelay.lastMessages([message(1)]))
    XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(reply)), reply)
  }
}
