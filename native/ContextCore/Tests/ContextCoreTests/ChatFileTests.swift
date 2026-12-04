import XCTest

@testable import ContextCore

#if canImport(UniformTypeIdentifiers)
  import UniformTypeIdentifiers
#endif

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// #633, stories 480–494: a document on a chat message, against the Cockpit as it is today (pictures only) and as it
/// would be once it takes files.
final class ChatFileTests: XCTestCase {
  private var dir: URL!
  private var store: InboxStore { InboxStore(directory: dir.appendingPathComponent("inbox")) }
  private let cockpit = "https://cockpit.test"
  private let pdf = Data("%PDF-1.7 a small document".utf8)
  /// What the real Cockpit answers a PDF with today (attachments.py).
  private let picturesOnly = #"{"ok": false, "error": "not an image Cockpit accepts (png, jpeg, gif or webp)"}"#

  override func setUpWithError() throws {
    dir = FileManager.default.temporaryDirectory.appendingPathComponent("chat-file-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  }

  override func tearDown() { try? FileManager.default.removeItem(at: dir) }

  private func file(_ name: String, _ data: Data) throws -> URL {
    let url = dir.appendingPathComponent(name)
    try data.write(to: url)
    return url
  }

  private func saved(note: String = "", thread: String? = nil, name: String = "report.pdf") throws -> InboxItem {
    var draft = InboxDraft()
    draft.text = note
    draft.file = ChatFile(name: name, data: pdf)
    return try draft.save(to: store, at: 1, thread: thread)
  }

  // MARK: The pick (stories 480, 483, 493, 494)

  #if canImport(UniformTypeIdentifiers)
    func testAPDFIsADocumentAndAPictureGoesAsAPicture() throws {
      XCTAssertEqual(
        try ChatFile.read(file("report.pdf", pdf)), .file(ChatFile(name: "report.pdf", data: pdf)))
      let png = try InboxTests.image(.png, side: 8)
      XCTAssertEqual(try ChatFile.read(file("shot.png", png)), .image(png))
      // Named like a picture but not one: it stays a document rather than failing later.
      let notPicture = Data("hello".utf8)
      XCTAssertEqual(
        try ChatFile.read(file("fake.png", notPicture)), .file(ChatFile(name: "fake.png", data: notPicture)))
    }
  #endif

  func testTooBigEmptyAndUnreadableEachSaySoNamingTheFile() throws {
    XCTAssertThrowsError(try ChatFile.read(file("big.pdf", Data(count: 11)), maxBytes: 10)) {
      XCTAssertEqual($0 as? ChatFile.Problem, .tooBig(name: "big.pdf", bytes: 11, limit: 10))
    }
    XCTAssertThrowsError(try ChatFile.read(file("empty.pdf", Data()))) {
      XCTAssertEqual($0 as? ChatFile.Problem, .empty(name: "empty.pdf"))
      XCTAssertTrue($0.localizedDescription.contains("empty.pdf"))
    }
    XCTAssertThrowsError(try ChatFile.read(dir.appendingPathComponent("gone.pdf"))) {
      guard case .unreadable(let name, _)? = $0 as? ChatFile.Problem else { return XCTFail("\($0)") }
      XCTAssertEqual(name, "gone.pdf")
    }
    let big = ChatFile.Problem.tooBig(name: "big.pdf", bytes: 12_000_000, limit: ChatFile.maxBytes)
    XCTAssertTrue(try XCTUnwrap(big.errorDescription).contains("big.pdf"))
  }

  /// The same answers on Apple, from UTType, and on Linux, from ChatFile's table.
  func testTheUploadNamesItsTypeAsApplesTypesDo() {
    let expected = [
      "report.pdf": "application/pdf", "shot.PNG": "image/png", "a.jpg": "image/jpeg", "notes.txt": "text/plain",
      "data.json": "application/json", "logs.zip": "application/zip", "odd.qqqzz": "application/octet-stream",
    ]
    for (name, mime) in expected { XCTAssertEqual(ChatFile.mime(name: name), mime, name) }
  }

  /// Story 493's limit is 100 MB, the Cockpit's since 2026-11-24 (#1426): the cap is 100 MiB, so a decimal size would
  /// call it 104.9 MB.
  func testTheTooBigProblemStatesTheCapAsOneHundredMB() {
    XCTAssertEqual(ChatFile.maxBytes, 100 * 1024 * 1024)
    let over = ChatFile.Problem.tooBig(name: "over.pdf", bytes: 120 * 1024 * 1024, limit: ChatFile.maxBytes)
    XCTAssertEqual(over.errorDescription, "over.pdf is 120 MB, over the 100 MB the Cockpit takes, so it can't go.")
  }

  /// #1426: a file over the old 10 MB cap but under the Cockpit's 100 MB is picked, not refused; one byte over 100 MB
  /// is refused before it is read (the size comes from the file system, so the test writes no 100 MB file to refuse).
  func testAFileBetweenTenAndOneHundredMBIsPickedAndOneByteOverIsRefused() throws {
    let twelve = Data(count: 12 * 1024 * 1024)
    XCTAssertEqual(try ChatFile.read(try file("scan.pdf", twelve)), .file(ChatFile(name: "scan.pdf", data: twelve)))
    let over = try file("huge.pdf", Data())
    let handle = try FileHandle(forWritingTo: over)
    try handle.truncate(atOffset: UInt64(ChatFile.maxBytes + 1))
    try handle.close()
    XCTAssertThrowsError(try ChatFile.read(over)) {
      XCTAssertEqual(
        $0 as? ChatFile.Problem, .tooBig(name: "huge.pdf", bytes: ChatFile.maxBytes + 1, limit: ChatFile.maxBytes))
    }
  }

  func testAProblemLogsItsCaseAndTypeNeverTheName() throws {
    let tooBig = ChatFile.Problem.tooBig(name: "private-scan.PDF", bytes: 11, limit: 10).logFields
    XCTAssertEqual(tooBig["problem"] as? String, "too_big")
    XCTAssertEqual(tooBig["file_type"] as? String, "pdf")
    XCTAssertEqual(tooBig["bytes"] as? Int, 11)
    XCTAssertEqual(tooBig["limit"] as? Int, 10)
    XCTAssertEqual(ChatFile.Problem.empty(name: "private-scan.pdf").logFields["problem"] as? String, "empty")
    let unreadable = ChatFile.Problem.unreadable(name: "private-scan.pdf", reason: "private-scan.pdf is locked")
    XCTAssertEqual(unreadable.logFields["problem"] as? String, "unreadable")
    for problem in [ChatFile.Problem.empty(name: "private-scan.pdf"), unreadable] {
      XCTAssertFalse("\(problem.logFields)".contains("private-scan"))
    }
    let line = SessionLogLine.encode(type: "chat", t: 0, fields: ["action": "file_picked", "file_type": "pdf"])
    let decoded = try XCTUnwrap(JSONSerialization.jsonObject(with: line) as? [String: Any])
    XCTAssertEqual(decoded["file_type"] as? String, "pdf", "a field the log's own type would not overwrite")
  }

  // MARK: The draft and the store (stories 480, 485, 486, 490)

  func testAFileAloneIsAMessageItsNameThenTheWordsAndTheTitle() throws {
    var draft = InboxDraft()
    draft.file = ChatFile(name: "report.pdf", data: pdf)
    XCTAssertTrue(draft.canAdd)
    XCTAssertEqual(draft.byteCount, pdf.count)
    let alone = try draft.save(to: store, at: 1)
    XCTAssertEqual(draft, InboxDraft())
    XCTAssertEqual(alone.kind, .file)
    XCTAssertEqual(store.file(of: alone), pdf)
    XCTAssertEqual(store.imageBytes(of: alone), pdf.count)
    XCTAssertEqual(ChatSend.text(for: alone), "report.pdf")
    XCTAssertEqual(ChatSend.title(for: alone), "report.pdf")
    let noted = try saved(note: "  page 3 please ")
    XCTAssertEqual(ChatSend.text(for: noted), "report.pdf\n\npage 3 please")
    XCTAssertEqual(ChatSend.title(for: noted), "page 3 please")
  }

  func testAPickedJSONIsNotReadAsAnInboxItem() throws {
    let item = try saved(name: "data.json")
    XCTAssertEqual(item.attachedFile, "\(item.id).file")
    let read = store.items()
    XCTAssertEqual(read.items.map(\.id), [item.id])
    XCTAssertEqual(read.unreadable, [])
  }

  func testDeleteTakesTheFileToo() throws {
    let item = try saved()
    try store.delete(item)
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: store.directory.path), [])
  }

  // MARK: The Cockpit as it is: pictures only (stories 484, 487, 491, 492)

  func testARefusedFileSaysWhyStaysAndNoMessageGoesWithoutIt() async throws {
    let item = try saved(note: "look")
    let seen = Paths()
    let sender = InboxSender(store: store, cockpit: cockpit) { request in
      await seen.add(request)
      return ChatTests.answer(request, 400, self.picturesOnly)
    }
    let lines = Lines()
    let report = await sender.sendWaiting { _, fields in lines.add(fields) }
    XCTAssertEqual(report.refused, [item.id])
    let requests = await seen.all
    XCTAssertEqual(requests.map { $0.url?.path }, ["/attachments"])
    XCTAssertEqual(requests[0].httpBody, pdf)
    XCTAssertEqual(requests[0].value(forHTTPHeaderField: "Content-Type"), "application/pdf")

    let kept = try XCTUnwrap(store.item(item.id))
    XCTAssertEqual(kept.status, .refused)
    XCTAssertEqual(store.file(of: kept), pdf, "the file is not lost")
    XCTAssertTrue(kept.canSendAgain)
    let problem = ChatSend.refusal(of: kept)
    XCTAssertTrue(problem.contains("report.pdf"))
    XCTAssertTrue(problem.contains("not an image Cockpit accepts"))
    XCTAssertTrue(problem.contains("Send again"))

    let line = try XCTUnwrap(lines.all.first)
    XCTAssertEqual(line["file_type"] as? String, "pdf")
    XCTAssertFalse("\(line)".contains("report"), "the log holds the type, never the name")
  }

  func testARefusedPictureOrTextStaysWrongForGood() throws {
    var text = try store.add(InboxItem(id: "t", kind: .text, sharedAt: 1, text: "x"))
    try store.markRefused(text.id, reason: "no")
    text = try XCTUnwrap(store.item("t"))
    XCTAssertFalse(text.canSendAgain)
    XCTAssertEqual(ChatSend.refusal(of: text), "Larry refused it: no")
    XCTAssertEqual(ChatSend.refusal(of: text, answeredBy: "idvorkin"), "idvorkin refused it: no")
  }

  func testAFileThePhoneCantReadSaysSoAndLetsTheNextItemGo() async throws {
    let item = try saved()
    let bytes = store.directory.appendingPathComponent(try XCTUnwrap(item.attachedFile))
    try FileManager.default.removeItem(at: bytes)
    let next = try store.add(InboxItem(kind: .text, sharedAt: 2, text: "still going"))
    let sender = InboxSender(
      store: store, cockpit: cockpit,
      upload: { request, _ in
        XCTFail("a missing file must make no upload request")
        return ChatTests.answer(request, 500, "{}")
      },
      transport: { request in
        let message = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        XCTAssertEqual(message?["id"] as? String, next.id)
        return ChatTests.answer(request, 200, #"{"ok": true, "thread": "igor2-88g.9"}"#)
      })
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(report.sent, [next.id])
    XCTAssertEqual(report.refused, [item.id])
    XCTAssertNil(report.retry)
    let gone = try XCTUnwrap(store.item(item.id))
    XCTAssertFalse(gone.canSendAgain)
    let problem = ChatSend.refusal(of: gone)
    XCTAssertTrue(problem.contains("report.pdf"))
    XCTAssertTrue(problem.contains("could not be read from this phone"))
    XCTAssertFalse(problem.contains("Send again"))
    XCTAssertFalse(problem.contains("Cockpit"), "no request reached it")
  }

  func testANewChatsBarSaysWhereARefusedFileStays() async throws {
    let item = try saved()
    let sender = InboxSender(store: store, cockpit: cockpit) { request in
      ChatTests.answer(request, 400, self.picturesOnly)
    }
    _ = await sender.sendWaiting { _, _ in }
    let line = ChatSend.afterRefusal(of: store.item(item.id))
    XCTAssertTrue(line.contains("Not sent yet"))
    XCTAssertTrue(line.contains("separate chat"))
    var text = try store.add(InboxItem(id: "t", kind: .text, sharedAt: 1, text: "x"))
    try store.markRefused(text.id, reason: "no")
    text = try XCTUnwrap(store.item("t"))
    XCTAssertEqual(
      ChatSend.afterRefusal(of: text), "Larry refused your first message, so the next one starts the chat again.")
  }

  func testSendingAgainTooSoonIsRefusedAgainAndStaysKept() async throws {
    let item = try saved(note: "look", thread: "igor2-88g.9")
    let seen = Paths()
    let sender = InboxSender(store: store, cockpit: cockpit) { request in
      await seen.add(request)
      return ChatTests.answer(request, 400, self.picturesOnly)
    }
    _ = await sender.sendWaiting { _, _ in }
    let first = ChatSend.refusal(of: try XCTUnwrap(store.item(item.id)))
    try store.sendAgain(item.id)
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(report.refused, [item.id])
    let kept = try XCTUnwrap(store.item(item.id))
    XCTAssertEqual(ChatSend.refusal(of: kept), first)
    XCTAssertTrue(kept.canSendAgain)
    XCTAssertEqual(store.file(of: kept), pdf)
    let requests = await seen.all
    XCTAssertEqual(requests.map { $0.url?.path }, ["/attachments", "/attachments"], "no message goes without it")
  }

  func testAnUnreachableCockpitKeepsItWaiting() async throws {
    let item = try saved()
    let sender = InboxSender(store: store, cockpit: cockpit) { _ in throw URLError(.timedOut) }
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertTrue(report.unreachable)
    XCTAssertEqual(store.item(item.id)?.status, .waiting)
    XCTAssertEqual(report.retry?.hasPrefix("file upload:"), true)
  }

  // MARK: The Cockpit once it takes files (stories 486, 488)

  func testSendAgainGoesOnceTheCockpitTakesFilesAsTheSameMessage() async throws {
    let item = try saved(note: "look", thread: "igor2-88g.9")
    let refuse = InboxSender(store: store, cockpit: cockpit) { request in
      ChatTests.answer(request, 400, self.picturesOnly)
    }
    _ = await refuse.sendWaiting { _, _ in }

    try store.sendAgain(item.id)
    XCTAssertEqual(store.item(item.id)?.status, .waiting)
    let seen = Paths()
    let sender = InboxSender(store: store, cockpit: cockpit) { request in
      await seen.add(request)
      if request.url?.path == "/attachments" {
        return ChatTests.answer(request, 200, #"{"ok": true, "ref": "2026-11-03/0123456789abcdef.pdf"}"#)
      }
      return ChatTests.answer(request, 200, #"{"ok": true, "thread": "igor2-88g.9"}"#)
    }
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(report.sent, [item.id])
    let requests = await seen.all
    XCTAssertEqual(requests.map { $0.url?.path }, ["/attachments", "/chat/igor2-88g.9"])
    let body = try XCTUnwrap(
      JSONSerialization.jsonObject(with: XCTUnwrap(requests[1].httpBody)) as? [String: Any])
    XCTAssertEqual(body["id"] as? String, item.id)
    XCTAssertEqual(body["text"] as? String, "report.pdf\n\nlook")
    XCTAssertEqual(body["attachments"] as? [String], ["2026-11-03/0123456789abcdef.pdf"])
  }

  // MARK: - #1605, stories 1745–1746: a shared file of any type

  func testASharedFileIsCopiedInUnderItsOwnNameAndSentAsAFile() async throws {
    let audio = try file("Voice memo #3.m4a", Data(repeating: 7, count: 4096))
    XCTAssertEqual(try ChatFile.checkSize(audio), 4096)
    let item = InboxItem(kind: .file, sharedAt: 1, note: "listen", fileName: audio.lastPathComponent)
    let kept = try store.add(item, copying: audio)
    XCTAssertEqual(kept.attachedFile, "\(item.id).file")
    XCTAssertEqual(store.file(of: kept), Data(repeating: 7, count: 4096))
    XCTAssertEqual(store.items().items.map(\.id), [item.id])

    let seen = Paths()
    let sender = InboxSender(store: store, cockpit: cockpit) { request in
      await seen.add(request)
      if request.url?.path == "/attachments" {
        return ChatTests.answer(request, 200, #"{"ok": true, "ref": "2026-12-02/0123456789abcdef.m4a"}"#)
      }
      return ChatTests.answer(request, 200, #"{"ok": true, "thread": "igor2-88g.9"}"#)
    }
    let report = await sender.sendWaiting { _, _ in }
    XCTAssertEqual(report.sent, [item.id])
    let requests = await seen.all
    let upload = try XCTUnwrap(requests.first)
    XCTAssertEqual(upload.value(forHTTPHeaderField: "X-Attachment-Name"), "Voice%20memo%20%233.m4a")
    XCTAssertEqual(upload.httpBody?.count, 4096)
  }

  func testTheNameHeaderEncodesAnyNameAndKeepsUnreservedCharacters() {
    XCTAssertEqual(ChatSend.attachmentName("a-b_c.d~e.zip"), "a-b_c.d~e.zip")
    XCTAssertEqual(ChatSend.attachmentName("Résumé 2026/1.pdf"), "R%C3%A9sum%C3%A9%202026%2F1.pdf")
    XCTAssertEqual(ChatSend.attachmentName("x\r\nEvil: 1"), "x%0D%0AEvil%3A%201")
  }

  func testASharedFileTooBigOrEmptyIsRefusedBeforeItIsRead() throws {
    let big = try file("big.zip", Data(repeating: 1, count: 11))
    XCTAssertThrowsError(try ChatFile.checkSize(big, maxBytes: 10)) {
      XCTAssertEqual($0 as? ChatFile.Problem, .tooBig(name: "big.zip", bytes: 11, limit: 10))
    }
    let empty = try file("empty.csv", Data())
    XCTAssertThrowsError(try ChatFile.checkSize(empty)) {
      XCTAssertEqual($0 as? ChatFile.Problem, .empty(name: "empty.csv"))
    }
    XCTAssertThrowsError(try ChatFile.checkSize(dir.appendingPathComponent("gone.bin"))) {
      guard case .unreadable(let name, _)? = $0 as? ChatFile.Problem else { return XCTFail("\($0)") }
      XCTAssertEqual(name, "gone.bin")
    }
  }

  func testACopyThatFailsLeavesNoItem() {
    let item = InboxItem(kind: .file, sharedAt: 1, fileName: "gone.bin")
    XCTAssertThrowsError(try store.add(item, copying: dir.appendingPathComponent("gone.bin")))
    XCTAssertTrue(store.items().items.isEmpty)
  }

  // MARK: - context-grabber-vdhu, stories 1772–1773: from disk, and never sent elsewhere

  private actor Uploads {
    var all: [(URLRequest, InboxSender.UploadBody)] = []
    func add(_ request: URLRequest, _ body: InboxSender.UploadBody) { all.append((request, body)) }
  }

  func testAFileGoesFromDiskAndIsNeverReadIntoTheRequest() async throws {
    let item = try saved(note: "look")
    let uploads = Uploads()
    let lines = Lines()
    let sender = InboxSender(
      store: store, cockpit: cockpit,
      upload: { request, body in
        await uploads.add(request, body)
        return ChatTests.answer(request, 200, #"{"ok": true, "ref": "2026-12-03/0123456789abcdef.pdf"}"#)
      },
      transport: { request in
        XCTAssertNotEqual(request.url?.path, "/attachments", "an upload never goes through the plain transport")
        return ChatTests.answer(request, 200, #"{"ok": true, "thread": "igor2-88g.9"}"#)
      })
    let report = await sender.sendWaiting { _, fields in lines.add(fields) }
    XCTAssertEqual(report.sent, [item.id])
    let sent = await uploads.all
    XCTAssertEqual(sent.count, 1)
    let (request, body) = try XCTUnwrap(sent.first)
    XCTAssertNil(request.httpBody, "the bytes are not in the request")
    XCTAssertEqual(request.url?.path, "/attachments")
    XCTAssertEqual(request.value(forHTTPHeaderField: "X-Attachment-Name"), "report.pdf")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/pdf")
    guard case .file(let url) = body else { return XCTFail("the upload must come from disk") }
    XCTAssertEqual(try Data(contentsOf: url), pdf)
    XCTAssertEqual(lines.all.last?["bytes"] as? Int, pdf.count, "the size comes from the disk")
  }

  func testAVanishedFileIsRefusedRegardlessOfTheUploadAnswer() async throws {
    for status in [nil, 200, 400] {
      let item = try saved()
      let report = await sendAfterRemovingFile(item, status: status, deleteItem: false) { _, _ in }
      XCTAssertEqual(report.sent, [])
      XCTAssertEqual(report.refused, [item.id])
      XCTAssertNil(report.retry)
      let refused = try XCTUnwrap(store.item(item.id))
      XCTAssertEqual(refused.refused, "the file could not be read from the phone")
      XCTAssertFalse(refused.canSendAgain)
    }
  }

  func testADeletedFileItemHasNoOutcomeRegardlessOfTheUploadAnswer() async throws {
    for status in [nil, 200, 400] {
      let item = try saved()
      let report = await sendAfterRemovingFile(item, status: status, deleteItem: true) { _, _ in
        XCTFail("a deleted item must have no send record")
      }
      XCTAssertEqual(report, InboxSender.Report())
      XCTAssertNil(store.item(item.id))
    }
  }

  func testAnItemDeletedAfterItsUploadIsAnsweredGetsNoOutcomeAndStaysDeleted() async throws {
    for status in [nil, 200, 400, 503] {
      let item = try saved()
      let store = self.store
      let sender = InboxSender(
        store: store, cockpit: cockpit,
        upload: { request, _ in
          ChatTests.answer(request, 200, #"{"ok":true,"ref":"2026-12-03/0123456789abcdef.pdf"}"#)
        },
        transport: { request in
          try store.delete(item)
          guard let status else { throw URLError(.networkConnectionLost) }
          let answer = status == 200 ? #"{"ok":true,"thread":"igor2-88g.900"}"# : #"{"error":"no"}"#
          return ChatTests.answer(request, status, answer)
        })
      let report = await sender.sendWaiting { _, _ in XCTFail("a deleted item must have no send record") }
      XCTAssertEqual(report, InboxSender.Report())
      XCTAssertNil(store.item(item.id), "a late answer must not bring the item back")
      XCTAssertEqual(store.items().items, [])
    }
  }

  func testAnAnswerRecordedAfterADeleteNeverBringsTheItemBack() throws {
    for _ in 0..<50 {
      let item = try saved()
      let store = self.store
      DispatchQueue.concurrentPerform(iterations: 2) { lane in
        if lane == 0 {
          try? store.delete(item)
        } else {
          _ = try? store.markRefused(item.id, reason: "late")
        }
      }
      XCTAssertNil(store.item(item.id))
      XCTAssertFalse(try store.markSent(item.id, at: 2))
      XCTAssertFalse(try store.markRefused(item.id, reason: "late"))
      XCTAssertNil(store.item(item.id))
    }
  }

  private func sendAfterRemovingFile(
    _ item: InboxItem, status: Int?, deleteItem: Bool, log: (String, [String: Any]) -> Void
  ) async -> InboxSender.Report {
    let store = self.store
    let sender = InboxSender(
      store: store, cockpit: cockpit,
      upload: { request, body in
        guard case .file(let url) = body else {
          XCTFail("the upload must come from disk")
          return ChatTests.answer(request, 500, "{}")
        }
        if deleteItem {
          try store.delete(item)
        } else {
          try FileManager.default.removeItem(at: url)
        }
        guard let status else { throw URLError(.networkConnectionLost) }
        let answer = status == 200 ? #"{"ok":true,"ref":"2026-12-03/0123456789abcdef.pdf"}"# : #"{"error":"bad file"}"#
        return ChatTests.answer(request, status, answer)
      },
      transport: { request in
        XCTFail("no message goes without its file")
        return ChatTests.answer(request, 500, "{}")
      })
    return await sender.sendWaiting(log: log)
  }

  func testARedirectedUploadIsNotFollowedAndTheFileWaits() async throws {
    let item = try saved()
    let lines = Lines()
    let sender = InboxSender(
      store: store, cockpit: cockpit,
      upload: { request, _ in ChatTests.answer(request, 307, "") },
      transport: { request in
        XCTFail("no message goes when the upload was pointed elsewhere")
        return ChatTests.answer(request, 500, "{}")
      })
    let report = await sender.sendWaiting { _, fields in lines.add(fields) }
    XCTAssertEqual(report.sent, [])
    XCTAssertEqual(report.refused, [])
    XCTAssertEqual(
      report.retry, "file upload: the Cockpit's address pointed the upload elsewhere; not followed (HTTP 307)")
    XCTAssertEqual(store.item(item.id)?.status, .waiting)
    XCTAssertNotNil(store.fileURL(of: item), "nothing is lost")
    XCTAssertEqual(lines.all.last?["status"] as? Int, 307)
  }

  func testEveryRedirectStatusWaits() {
    for status in 300..<400 {
      guard case .retry(let reason) = ChatSend.upload(status: status, body: nil) else {
        return XCTFail("HTTP \(status) should wait")
      }
      XCTAssertEqual(reason, "the Cockpit's address pointed the upload elsewhere; not followed (HTTP \(status))")
    }
  }

  private actor Paths {
    var all: [URLRequest] = []
    func add(_ request: URLRequest) { all.append(request) }
  }

  private final class Lines: @unchecked Sendable {
    var all: [[String: Any]] = []
    func add(_ fields: [String: Any]) { all.append(fields) }
  }
}
