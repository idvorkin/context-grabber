import XCTest

@testable import ContextCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Story 2050 (context-grabber-gwnt): the phone marks a chat read through the newest message it showed, by its id.
/// Rows are igor2-88g.2044's, captured from the live Cockpit (story 2038's fixture, texts redacted).
final class ChatSeenTests: XCTestCase {
  private let cockpit = "https://cockpit.test"

  private func shown() throws -> [ChatMessage] {
    struct Captured: Decodable {
      let threads: [String: Thread]
      struct Thread: Decodable { let messages: [ChatMessage] }
    }
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("Fixtures/chat-notify-threads.json")
    let all = try JSONDecoder().decode(Captured.self, from: Data(contentsOf: url))
    return try XCTUnwrap(all.threads["igor2-88g.2044"]?.messages)
  }

  private func body(_ request: URLRequest) throws -> [String: String] {
    try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: String])
  }

  func testTheMarkGoesThroughTheNewestMessageShownAndNoFurther() throws {
    let rows = try shown()
    let newest = try XCTUnwrap(rows.last)
    XCTAssertEqual(newest.who, "larry")
    let request = try ChatSeen.request("igor2-88g.2044", shown: rows, cockpit: cockpit)
    XCTAssertEqual(request.url?.path, "/chat-seen")
    XCTAssertEqual(try body(request), ["thread": "igor2-88g.2044", "up_to_id": newest.id])
    // A reply the read didn't show is not in `shown`, so the mark stops at the one before it.
    let earlier = try ChatSeen.request("igor2-88g.2044", shown: Array(rows.dropLast()), cockpit: cockpit)
    XCTAssertEqual(try body(earlier)["up_to_id"], rows[rows.count - 2].id)
  }

  func testNothingShownMarksTheThreadAsBefore() throws {
    let request = try ChatSeen.request("igor2-88g.2044", shown: [], cockpit: cockpit)
    XCTAssertEqual(try body(request), ["thread": "igor2-88g.2044"])
  }

  func testTheCockpitsAnswers() {
    XCTAssertEqual(ChatSeen.answer(status: 200, body: Data(#"{"ok": true}"#.utf8)), .marked)
    let sameSecond = #"{"ok": false, "error": "a later reply has the same second", "code": "same_second"}"#
    XCTAssertEqual(ChatSeen.answer(status: 409, body: Data(sameSecond.utf8)), .sameSecond)
    XCTAssertEqual(
      ChatSeen.answer(status: 400, body: Data(#"{"ok": false, "error": "unknown up_to_id"}"#.utf8)),
      .failed("HTTP 400: unknown up_to_id"))
    XCTAssertEqual(ChatSeen.answer(status: 409, body: Data()), .failed("HTTP 409"))
    XCTAssertEqual(ChatSeen.answer(status: nil, body: Data()), .failed("no answer"))
  }
}
