import XCTest

@testable import ContextCore

#if canImport(CoreGraphics)
  import CoreGraphics
#endif

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Story 1112 (bead context-grabber-tadl): a board's *Send to Larry* goes through the outbox, and its message still ends
/// its events with one `post` event. The oracle is the spec's *What the board says about its own sending*: when the
/// message left, the draw and encode times from when the picture was taken, the strokes and upload times, its size and
/// the build; a send tried again says its own, once. Before the fix the outbox's message carried no `post` event.
final class InboxPostTimingTests: XCTestCase {
  private var dir: URL!
  private var store: InboxStore { InboxStore(directory: dir.appendingPathComponent("inbox")) }
  private let cockpit = "https://cockpit.test"
  private let thread = #"{"ok": true, "thread": "igor2-88g.9"}"#

  override func setUpWithError() throws {
    dir = FileManager.default.temporaryDirectory.appendingPathComponent("post-timing-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  }

  override func tearDown() { try? FileManager.default.removeItem(at: dir) }

  /// The board's Send as the app queues it: the picture, its strokes and the send's half begun.
  private func queueSend() throws -> InboxItem {
    var draft = InboxDraft()
    draft.image = TestImages.png
    draft.text = "Your turn"
    draft.whiteboard = WhiteboardPicture(
      board: "b1", title: "Plan", rect: CGRect(x: 0, y: 0, width: 100, height: 50), scale: 2, pictureID: "p1",
      report: BoardTurnReport(rev: 3, events: [.pen(down: true, idleMs: 0, t: 900)]))
    draft.strokes = try WhiteboardStrokes.file(strokes: [], folds: [])
    draft.post = BoardPostTiming(
      t: 0, build: "abc1234 main", from: "button", renderMs: 40, encodeMs: 25, bytes: TestImages.png.count)
    return try draft.save(to: store, at: 1000, id: "p1", thread: "igor2-88g.9")
  }

  private func messages(_ seen: [URLRequest]) throws -> [[String: Any]] {
    try seen.filter { $0.url?.path.hasPrefix("/chat") == true }.map {
      try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap($0.httpBody)) as? [String: Any])
    }
  }

  private func sender(status: Int) -> (InboxSender, Seen) {
    let seen = Seen()
    let sender = InboxSender(store: store, cockpit: cockpit, readyImage: TestImages.asTheyAre) { request in
      await seen.add(request)
      if request.url?.path == "/attachments" {
        return ChatTests.answer(request, 200, #"{"ok": true, "ref": "2026-12-08/p1.png"}"#)
      }
      if request.url?.path.hasPrefix("/chat") == true { return ChatTests.answer(request, status, self.thread) }
      return ChatTests.answer(request, 200, "{}")
    }
    return (sender, seen)
  }

  func testTheOutboxsMessageEndsItsEventsWithTheSendsOwnPost() async throws {
    _ = try queueSend()
    let (sender, seen) = sender(status: 200)
    let report = await sender.sendWaiting(now: { Date(timeIntervalSince1970: 7) }, log: { _, _ in })
    XCTAssertEqual(report.sent, ["p1"])
    let requests = await seen.all
    let body = try XCTUnwrap(try messages(requests).first)
    XCTAssertEqual(body["build"] as? String, "abc1234 main", "the message names the build")
    let events = try XCTUnwrap(body["events"] as? [[String: Any]])
    XCTAssertEqual(events.map { $0["type"] as? String }, ["pen", "post"])
    let post = events[1]
    XCTAssertEqual(post["t"] as? Int, 7000, "when the outbox sent it, not when it was queued")
    XCTAssertEqual(post["render_ms"] as? Int, 40)
    XCTAssertEqual(post["encode_ms"] as? Int, 25)
    XCTAssertEqual(post["bytes"] as? Int, TestImages.png.count)
    XCTAssertEqual(post["build"] as? String, "abc1234 main")
    XCTAssertEqual(post["from"] as? String, "button")
    XCTAssertNotNil(post["upload_ms"] as? Int, "how long the image took to go up")
    XCTAssertNotNil(post["strokes_ms"] as? Int, "how long the strokes took to go up")
  }

  func testATryAgainSaysItsOwnSendOnce() async throws {
    _ = try queueSend()
    let first = sender(status: 503)
    _ = await first.0.sendWaiting(now: { Date(timeIntervalSince1970: 7) }, log: { _, _ in })
    let kept = try XCTUnwrap(store.item("p1"))
    XCTAssertEqual(kept.whiteboard?.report?.events.count, 1, "the queued picture never keeps a try's post")
    XCTAssertEqual(kept.post?.t, 0)
    let again = sender(status: 200)
    _ = await again.0.sendWaiting(now: { Date(timeIntervalSince1970: 9) }, log: { _, _ in })
    let requests = await again.1.all
    let body = try XCTUnwrap(try messages(requests).first)
    let posts = try XCTUnwrap(body["events"] as? [[String: Any]]).filter { $0["type"] as? String == "post" }
    XCTAssertEqual(posts.map { $0["t"] as? Int }, [9000], "its own, once: the first try's never comes back")
  }

  func testAQueuedSendKeepsItsBegunHalfAndAnOlderOneStillReads() throws {
    let queued = try queueSend()
    XCTAssertEqual(store.item(queued.id)?.post?.renderMs, 40, "the outbox keeps it across launches")
    let old = try JSONDecoder().decode(
      InboxItem.self, from: Data(#"{"id":"x","kind":"text","shared_at":1,"text":"hi"}"#.utf8))
    XCTAssertNil(old.post)
  }

  func testAnythingButABoardsPictureGoesAsItIs() {
    let item = InboxItem(id: "t", kind: .text, sharedAt: 1, text: "hi")
    XCTAssertEqual(item.sending(InboxPostTook(), at: 5), item)
  }

  private actor Seen {
    var all: [URLRequest] = []
    func add(_ request: URLRequest) { all.append(request) }
  }
}
