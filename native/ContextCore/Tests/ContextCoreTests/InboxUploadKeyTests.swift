import XCTest

@testable import ContextCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Stories 2034–2036 (context-grabber-vdhu, PR 2): an upload's Idempotency-Key, the Cockpit's "still running" 409, and
/// a refused picture kept with Send again.
final class InboxUploadKeyTests: XCTestCase {
  private var dir: URL!
  private var store: InboxStore { InboxStore(directory: dir.appendingPathComponent("inbox")) }
  private let cockpit = "https://cockpit.test"
  private let pdf = Data("%PDF-1.7 a small document".utf8)
  private let ref = #"{"ok": true, "ref": "2026-12-04/0123456789abcdef.pdf"}"#
  private let thread = #"{"ok": true, "thread": "igor2-88g.9"}"#
  private let stillRunning =
    #"{"ok": false, "error": "a request with this Idempotency-Key is still running", "code": "in_flight"}"#

  override func setUpWithError() throws {
    dir = FileManager.default.temporaryDirectory.appendingPathComponent("upload-key-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  }

  override func tearDown() { try? FileManager.default.removeItem(at: dir) }

  private func file(id: String = "f-1") throws -> InboxItem {
    let source = dir.appendingPathComponent("report.pdf")
    try pdf.write(to: source)
    return try store.add(InboxItem(id: id, kind: .file, sharedAt: 1, fileName: "report.pdf"), copying: source)
  }

  private func picture(id: String = "p-1") throws -> InboxItem {
    try store.add(InboxItem(id: id, kind: .image, sharedAt: 2), image: TestImages.png, imageExtension: "png")
  }

  private func sender(_ answer: @escaping @Sendable (URLRequest) -> (Int, String)) -> (InboxSender, Seen) {
    let seen = Seen()
    let sender = InboxSender(store: store, cockpit: cockpit, readyImage: TestImages.asTheyAre) { request in
      await seen.add(request)
      let (status, body) = answer(request)
      return ChatTests.answer(request, status, body)
    }
    return (sender, seen)
  }

  private static func isUpload(_ request: URLRequest) -> Bool { request.url?.path == "/attachments" }

  // MARK: Story 2034: the key

  func testEachUploadCarriesItsItemsKeyAndAMessageCarriesNone() async throws {
    let doc = try file()
    let pic = try picture()
    let (sender, seen) = sender { Self.isUpload($0) ? (200, self.ref) : (200, self.thread) }
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(Set(report.sent), [doc.id, pic.id])
    let requests = await seen.all
    let keys = requests.filter(Self.isUpload).map { $0.value(forHTTPHeaderField: "Idempotency-Key") }
    XCTAssertEqual(Set(keys.compactMap { $0 }), ["upload-f-1-0", "upload-p-1-0"])
    XCTAssertTrue(
      requests.filter { !Self.isUpload($0) }.allSatisfy { $0.value(forHTTPHeaderField: "Idempotency-Key") == nil },
      "a message keeps its own id in the body and no header")
  }

  func testARetryAfterALostAnswerCarriesTheSameKeyAndAReplayIsSentAndLogged() async throws {
    _ = try file()
    let lost = sender { _ in (503, "{}") }
    _ = await lost.0.sendWaiting { _, _ in }
    let lines = Lines()
    let replay = Seen()
    let back = InboxSender(store: store, cockpit: cockpit) { request in
      await replay.add(request)
      guard Self.isUpload(request) else { return ChatTests.answer(request, 200, self.thread) }
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Idempotent-Replay": "true"])!
      return (Data(self.ref.utf8), response)
    }
    let report = await back.sendWaiting { _, fields in lines.add(fields) }
    XCTAssertEqual(report.sent, ["f-1"])
    let first = await lost.1.all.first { Self.isUpload($0) }?.value(forHTTPHeaderField: "Idempotency-Key")
    let second = await replay.all.first { Self.isUpload($0) }?.value(forHTTPHeaderField: "Idempotency-Key")
    XCTAssertEqual(first, "upload-f-1-0")
    XCTAssertEqual(second, first, "one try, one key")
    XCTAssertEqual(lines.all.last?["replay"] as? Bool, true)
    XCTAssertFalse(lines.all.contains { $0.values.contains { "\($0)".contains("upload-f-1") } }, "no key in the log")
  }

  func testSendAgainStartsAFreshKeyThatSurvivesAReread() throws {
    let item = try file()
    try store.markRefused(item.id, reason: "not taken")
    try store.sendAgain(item.id)
    XCTAssertEqual(try XCTUnwrap(store.item(item.id)).uploadKey, "upload-f-1-1")
    try store.markRefused(item.id, reason: "not taken")
    try store.sendAgain(item.id)
    XCTAssertEqual(InboxStore(directory: store.directory).item(item.id)?.uploadKey, "upload-f-1-2")
  }

  func testSendAgainOnAnItemNotRefusedChangesNothing() throws {
    let item = try file()
    try store.sendAgain(item.id)
    XCTAssertEqual(try XCTUnwrap(store.item(item.id)).uploadKey, "upload-f-1-0")
  }

  func testAnItemFromBeforeTheKeyReadsAsItsFirstTry() throws {
    let json = #"{"id": "old-1", "kind": "file", "shared_at": 1, "file_name": "a.pdf", "attached_file": "old-1.file"}"#
    let item = try JSONDecoder().decode(InboxItem.self, from: Data(json.utf8))
    XCTAssertNil(item.uploadTry)
    XCTAssertEqual(item.uploadKey, "upload-old-1-0")
  }

  // MARK: Story 2035: still running

  func testStillRunningWaitsAndHoldsTheItemsBehindIt() async throws {
    _ = try file(id: "f-1")
    _ = try picture(id: "p-2")
    let (sender, seen) = sender { Self.isUpload($0) ? (409, self.stillRunning) : (200, self.thread) }
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(report.refused, [])
    XCTAssertEqual(report.sent, [])
    XCTAssertTrue(report.retry?.contains("still taking this upload") == true, report.retry ?? "no retry")
    XCTAssertEqual(store.item("f-1")?.status, .waiting)
    XCTAssertEqual(store.item("p-2")?.status, .waiting)
    let sent = await seen.all
    XCTAssertEqual(sent.count, 1, "the pass stops at the first: nothing behind it goes")
  }

  func testAnyOtherConflictIsARefusalThatKeepsTheFile() async throws {
    let item = try file()
    let (sender, _) = sender { _ in (409, #"{"ok": false, "error": "taken differently"}"#) }
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(report.refused, [item.id])
    let kept = try XCTUnwrap(store.item(item.id))
    XCTAssertEqual(kept.refused, "taken differently")
    XCTAssertTrue(kept.canSendAgain)
    XCTAssertNotNil(store.fileURL(of: kept), "the file is still on the phone")
  }

  func testStillRunningIsOnlyTheCockpitsMarkedConflict() {
    XCTAssertEqual(
      ChatSend.upload(status: 409, body: Data(stillRunning.utf8)),
      .retry(reason: "the Cockpit is still taking this upload from an earlier try"))
    guard case .refused(409, _) = ChatSend.upload(status: 409, body: Data(#"{"code": "other"}"#.utf8)) else {
      return XCTFail("a 409 with another code is a refusal")
    }
    guard case .refused(409, _) = ChatSend.upload(status: 409, body: nil) else {
      return XCTFail("an unmarked 409 is a refusal")
    }
  }

  // MARK: Story 2036: a refused picture is kept

  func testARefusedPictureKeepsItsBytesAndGoesAgainAsTheSameMessage() async throws {
    let item = try picture()
    let refuse = sender { _ in (409, #"{"ok": false, "error": "no room"}"#) }
    _ = await refuse.0.sendWaiting { _, _ in }
    let refused = try XCTUnwrap(store.item(item.id))
    XCTAssertEqual(refused.status, .refused)
    XCTAssertTrue(refused.canSendAgain)
    XCTAssertEqual(store.image(of: refused), TestImages.png, "the picture is not lost")
    XCTAssertEqual(
      ChatSend.refusal(of: refused),
      "Larry refused this picture: no room. It is still on this phone: Send again tries it once more.")
    XCTAssertEqual(
      ChatSend.afterRefusal(of: refused),
      "Your picture stays under Not sent yet in the chat list. A new message here starts a separate chat without it.")

    try store.sendAgain(item.id)
    let (taking, seen) = sender { Self.isUpload($0) ? (200, self.ref) : (200, self.thread) }
    let report = await taking.sendWaiting { _, _ in }
    XCTAssertEqual(report.sent, [item.id])
    let requests = await seen.all
    XCTAssertEqual(requests.first { Self.isUpload($0) }?.value(forHTTPHeaderField: "Idempotency-Key"), "upload-p-1-1")
    let message = try XCTUnwrap(requests.last?.httpBody)
    let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: message) as? [String: Any])
    XCTAssertEqual(body["id"] as? String, item.id, "the same message")
  }

  func testAPictureThePhoneCantReadHasNoSendAgain() throws {
    let item = try picture()
    try store.markRefused(item.id, reason: InboxItem.imageUnreadable)
    let refused = try XCTUnwrap(store.item(item.id))
    XCTAssertFalse(refused.canSendAgain)
    XCTAssertEqual(ChatSend.refusal(of: refused), "Larry refused it: \(InboxItem.imageUnreadable)")
  }

  // MARK: Story 2037: an empty file says so (context-grabber-ue7e)

  func testAnEmptyFileIsRefusedInItsOwnWordsWithNoRequestAndNoSendAgain() async throws {
    let source = dir.appendingPathComponent("empty.txt")
    try Data().write(to: source)
    let empty = try store.add(InboxItem(id: "e-1", kind: .file, sharedAt: 1, fileName: "empty.txt"), copying: source)
    let next = try picture(id: "p-2")
    let (sender, seen) = sender { Self.isUpload($0) ? (200, self.ref) : (200, self.thread) }
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(report.refused, [empty.id])
    XCTAssertEqual(report.sent, [next.id], "the items behind it still go")
    let requests = await seen.all
    XCTAssertFalse(
      requests.contains { $0.value(forHTTPHeaderField: "X-Attachment-Name") == "empty.txt" }, "nothing uploaded")
    let refused = try XCTUnwrap(store.item(empty.id))
    XCTAssertEqual(refused.refused, "the file is empty, so there is nothing to send")
    XCTAssertFalse(refused.canSendAgain)
    XCTAssertEqual(
      ChatSend.refusal(of: refused),
      "empty.txt is empty, so there is nothing to send. Share it again once it has something in it.")
  }

  private actor Seen {
    var all: [URLRequest] = []
    func add(_ request: URLRequest) { all.append(request) }
  }

  private final class Lines: @unchecked Sendable {
    var all: [[String: Any]] = []
    func add(_ fields: [String: Any]) { all.append(fields) }
  }
}
