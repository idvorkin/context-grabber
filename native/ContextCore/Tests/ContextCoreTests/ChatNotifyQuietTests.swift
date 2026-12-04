import XCTest

@testable import ContextCore

/// Story 2038 (context-grabber-jqfr): a thread a Mac has posted in never notifies, Larry's replies in it included.
/// Real rows captured from the live Cockpit on 2026-12-04 (texts and titles redacted): the Mac builder thread
/// igor2-88g.2035 cut at its newest Larry reply, and igor2-88g.2044, which Igor started and Larry answered.
final class ChatNotifyQuietTests: XCTestCase {
  private struct Captured: Decodable {
    let threads: [String: Thread]
    struct Thread: Decodable {
      let summary: ChatSummary
      let messages: [ChatMessage]
    }
  }

  private func captured(_ key: String) throws -> Captured.Thread {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("Fixtures/chat-notify-threads.json")
    let all = try JSONDecoder().decode(Captured.self, from: Data(contentsOf: url))
    return try XCTUnwrap(all.threads[key])
  }

  /// What the background check decides for one thread: due by the list, then judged with its rows.
  private func notifies(_ thread: Captured.Thread) -> (due: Bool, verdict: ChatNotify.Verdict) {
    let earlier = ["other": "2026-11-01T09:00:00-07:00"]
    let due = !ChatNotify.due([thread.summary], notified: earlier).isEmpty
    return (due, ChatNotify.verdict(thread.summary, rows: thread.messages))
  }

  func testLarrysReplyInTheMacBuilderThreadDoesNotNotify() throws {
    let builder = try captured("igor2-88g.2035")
    XCTAssertEqual(builder.messages.last?.who, "larry", "the newest row is Larry's reply")
    XCTAssertEqual(builder.summary.lastWho, "larry")
    let (due, verdict) = notifies(builder)
    XCTAssertTrue(due, "by the list alone it would notify: an unread reply from Larry")
    XCTAssertEqual(verdict, .quiet(why: "mac_thread"))
  }

  func testLarrysReplyInAThreadIgorStartedNotifies() throws {
    let igors = try captured("igor2-88g.2044")
    XCTAssertEqual(igors.messages.first?.who, "igor")
    XCTAssertEqual(igors.messages.last?.who, "larry")
    let (due, verdict) = notifies(igors)
    XCTAssertTrue(due)
    XCTAssertEqual(verdict, .notify(why: "larry_replied"))
  }

  func testAThreadThatCantBeReadStillNotifies() throws {
    let builder = try captured("igor2-88g.2035")
    XCTAssertEqual(ChatNotify.verdict(builder.summary, rows: nil), .notify(why: "thread_unread"))
  }

  func testTheLogLineNamesTheThreadSpeakerAndWhyAndNeverTheText() throws {
    let builder = try captured("igor2-88g.2035")
    let fields = ChatNotify.logFields(builder.summary, .quiet(why: "mac_thread"))
    XCTAssertEqual(fields["action"] as? String, "notify_quiet")
    XCTAssertEqual(fields["thread"] as? String, "igor2-88g.2035")
    XCTAssertEqual(fields["who"] as? String, "larry")
    XCTAssertEqual(fields["speaker"] as? String, "Larry")
    XCTAssertEqual(fields["why"] as? String, "mac_thread")
    XCTAssertFalse(
      fields.values.contains { "\($0)".contains(builder.summary.lastText) && !builder.summary.lastText.isEmpty })
  }
}
