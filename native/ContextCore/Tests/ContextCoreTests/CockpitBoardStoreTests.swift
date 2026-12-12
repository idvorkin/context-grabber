//  The beta switch's talk with the Cockpit board store (spec 2026-11-22-boards-in-the-cockpit-design.md, Trying it
//  before the rollout; stories 1339-1341): the requests, the list rows, the copy on disk, and one sync pass that
//  pulls before it sends and sends one save at a time.

import XCTest

@testable import ContextCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// A Cockpit that answers like the fake's store routes, and records what it was asked.
private actor FakeStore {
  var rev = 5
  var batches: [BoardStoreJSON] = []
  var asked: [String] = []
  var posted: [BoardStoreJSON] = []
  var answers: [String: BoardStoreJSON] = [:]
  /// The next POST goes unanswered, as a kill or a lost network would leave it.
  var dropNextAnswer = false
  var refuseNext: [BoardStoreJSON] = []

  func setDrop(_ drop: Bool) { dropNextAnswer = drop }
  func setRefuse(_ refused: [BoardStoreJSON]) { refuseNext = refused }
  func addRemote(_ batch: BoardStoreJSON) {
    rev += 1
    var batch = batch
    batch["rev"] = .int(Int64(rev))
    batches.append(batch)
  }

  func handle(_ request: URLRequest) throws -> (Int, Data) {
    let url = request.url!
    let path = url.path
    asked.append((request.httpMethod ?? "GET") + " " + path + (url.query.map { "?" + $0 } ?? ""))
    if request.httpMethod == "POST" {
      let body = CockpitBoardStore.json(request.httpBody ?? Data())!
      posted.append(body)
      let id = body["batch_id"]!.string!
      if let seen = answers[id] { return (200, CockpitBoardStore.data(seen)) }
      if dropNextAnswer {
        dropNextAnswer = false
        record(body, id: id)
        throw URLError(.networkConnectionLost)
      }
      return (200, CockpitBoardStore.data(record(body, id: id)))
    }
    if path.hasSuffix("/ops") {
      let since = Int(url.query?.replacingOccurrences(of: "since=", with: "") ?? "0") ?? 0
      let after = batches.filter { ($0["rev"]?.int ?? 0) > since }
      return (200, CockpitBoardStore.data(["rev": .int(Int64(rev)), "batches": .array(after)]))
    }
    if path == "/boards" {
      return (
        200,
        CockpitBoardStore.data([
          "contract": 2,
          "boards": [
            ["id": "b-1", "name": "Store trial", "rev": .int(Int64(rev)), "last_drawn_on": "web"],
            ["id": "b-2", "name": "Gone", "rev": 2, "deleted": true],
          ],
        ])
      )
    }
    return (404, CockpitBoardStore.data(["ok": false, "error": "unknown board"]))
  }

  /// The landed form `ops?since` gives: the op with the ids it landed and their bodies after.
  private static func landed(_ op: BoardStoreJSON) -> BoardStoreJSON {
    let strokes = op["strokes"]?.array ?? []
    if !strokes.isEmpty {
      let ids = strokes.compactMap { $0["id"]?.string }
      var bodies: [String: BoardStoreJSON] = [:]
      for stroke in strokes { if let id = stroke["id"]?.string { bodies[id] = stroke } }
      return ["op": op["op"] ?? "", "ids": .array(ids.map { .string($0) }), "bodies": .object(bodies)]
    }
    return ["op": op["op"] ?? "", "ids": op["ids"] ?? [], "bodies": [:]]
  }

  @discardableResult
  private func record(_ body: BoardStoreJSON, id: String) -> BoardStoreJSON {
    let ops = body["ops"]?.array ?? []
    let refused = refuseNext
    refuseNext = []
    let refusedIndexes = Set(refused.compactMap { $0["op"]?.int })
    let applied = ops.indices.filter { !refusedIndexes.contains($0) }
    if !applied.isEmpty {
      rev += 1
      batches.append([
        "rev": .int(Int64(rev)), "batch_id": .string(id), "kind": "ops", "device": body["device"] ?? "",
        "by": "igor", "at": "t", "ops": .array(applied.map { Self.landed(ops[$0]) }),
      ])
    }
    let answer: BoardStoreJSON = [
      "ok": true, "rev": .int(Int64(rev)), "applied": .array(applied.map { .int(Int64($0)) }),
      "refused": .array(refused), "batch_id": .string(id),
    ]
    answers[id] = answer
    return answer
  }
}

final class CockpitBoardStoreTests: XCTestCase {
  private let cockpit = "https://cockpit.test"

  private func stroke(_ id: String) -> BoardStoreJSON { ["id": .string(id), "pts": [[0, 0, 1]]] }

  private func board() -> BoardStoreCache {
    BoardStoreCache(snapshot: [
      "id": "b-1", "rev": 5, "erased": [],
      "things": [
        [
          "id": "@board", "kind": "board", "body": ["name": "Store trial"], "rev": 1, "device": "web-3f9a",
          "by": "igor", "at": "t1",
        ]
      ],
    ])
  }

  private func sync(_ store: FakeStore, ids: [String] = ["batch-1", "batch-2", "batch-3"]) -> CockpitBoardSync {
    let next = IDs(ids)
    return CockpitBoardSync(
      cockpit: cockpit, device: "ipad-7c2e", by: "igor",
      send: { request in try await store.handle(request) },
      newBatchID: { next.take() }, now: { "2026-11-25T10:00:00Z" })
  }

  // The requests: the store's read and write routes, under the Cockpit's address.
  func testRequestsNameTheStoreRoutes() throws {
    XCTAssertEqual(try CockpitBoardStore.listRequest(cockpit: cockpit).url?.absoluteString, cockpit + "/boards")
    XCTAssertEqual(
      try CockpitBoardStore.snapshotRequest(board: "b 1", cockpit: cockpit).url?.absoluteString,
      cockpit + "/boards/b%201")
    XCTAssertEqual(
      try CockpitBoardStore.opsRequest(board: "b-1", since: 7, cockpit: cockpit).url?.absoluteString,
      cockpit + "/boards/b-1/ops?since=7")
    let post = try CockpitBoardStore.postRequest(board: "b-1", body: ["batch_id": "x"], cockpit: cockpit)
    XCTAssertEqual(post.httpMethod, "POST")
    XCTAssertEqual(post.url?.absoluteString, cockpit + "/boards/b-1/ops")
    XCTAssertEqual(CockpitBoardStore.json(post.httpBody ?? Data()), ["batch_id": "x"])
    XCTAssertThrowsError(try CockpitBoardStore.listRequest(cockpit: ""))
  }

  // Story 1340: the list shows the Cockpit's live boards, newest version first; a deleted board isn't listed.
  func testRowsListLiveBoards() async throws {
    let store = FakeStore()
    let (status, data) = try await store.handle(try CockpitBoardStore.listRequest(cockpit: cockpit))
    XCTAssertEqual(status, 200)
    let rows = try XCTUnwrap(CockpitBoardStore.rows(data))
    XCTAssertEqual(rows, [.init(id: "b-1", name: "Store trial", rev: 5, lastDrawnOn: "web")])
    XCTAssertEqual(CockpitBoardStore.rows(Data("{\"boards\": []}".utf8)), [])
    XCTAssertNil(CockpitBoardStore.rows(Data("<html>".utf8)))
  }

  // Story 1341: the copy on disk comes back whole, the frozen save in flight included.
  func testDiskKeepsTheCopyAndItsFrozenSave() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let disk = CockpitBoardDisk(folder: folder)
    var cache = board()
    cache.enqueue([["op": "add_strokes", "strokes": [stroke("s1")]]])
    _ = cache.freeze(batchID: "batch-1", deviceAt: "t")
    try disk.save(cache)
    XCTAssertEqual(disk.load(board: "b-1"), cache)
    XCTAssertNil(disk.load(board: "b-9"))
  }

  // Story 1341: a pass pulls before it sends, then sends one save at a time, each after the last one's answer.
  func testAPassPullsFirstThenSendsOneAtATime() async throws {
    let store = FakeStore()
    await store.addRemote([
      "batch_id": "w1", "kind": "ops", "device": "web-3f9a", "by": "igor", "at": "t",
      "ops": [["op": "add_strokes", "ids": ["w"], "bodies": ["w": stroke("w")]]],
    ])
    var cache = board()
    cache.enqueue([["op": "add_strokes", "strokes": [stroke("s1")]]])
    cache.enqueue([["op": "add_strokes", "strokes": [stroke("s2")]]])
    var saved = 0
    let report = await sync(store).run(&cache) { _ in saved += 1 }
    let asked = await store.asked
    XCTAssertEqual(asked, ["GET /boards/b-1/ops?since=5", "POST /boards/b-1/ops", "POST /boards/b-1/ops"])
    let posted = await store.posted
    XCTAssertEqual(posted.map { $0["base_rev"]?.int }, [6, 7])
    XCTAssertEqual(posted.map { $0["batch_id"]?.string }, ["batch-1", "batch-2"])
    XCTAssertEqual(cache.queue, [])
    XCTAssertEqual(cache.rev, 8)
    XCTAssertNotNil(cache.view["w"])
    XCTAssertNotNil(cache.view["s2"])
    XCTAssertEqual(report.sent, 2)
    XCTAssertNil(report.problem)
    XCTAssertGreaterThanOrEqual(saved, 3, "the copy is written before each save leaves and after each answer")
  }

  // Story 1341: a save whose answer was lost goes again as it was, and the Cockpit takes it once.
  func testALostAnswerSendsTheSameSaveAgain() async throws {
    let store = FakeStore()
    await store.setDrop(true)
    var cache = board()
    cache.enqueue([["op": "add_strokes", "strokes": [stroke("s1")]]])
    cache.enqueue([["op": "add_strokes", "strokes": [stroke("s2")]]])
    let first = await sync(store).run(&cache) { _ in }
    XCTAssertNotNil(first.problem)
    XCTAssertEqual(cache.queue.count, 2, "nothing leaves the queue without an answer")
    XCTAssertEqual(cache.queue.first?.batchID, "batch-1")
    // Relaunch: a new sync, the same copy from disk.
    let second = await sync(store, ids: ["batch-9", "batch-10"]).run(&cache) { _ in }
    XCTAssertNil(second.problem)
    let posted = await store.posted
    XCTAssertEqual(posted.map { $0["batch_id"]?.string }, ["batch-1", "batch-1", "batch-9"])
    XCTAssertEqual(posted[0], posted[1], "the same body goes again")
    let rev = await store.rev
    XCTAssertEqual(rev, 7, "the first save landed once, the second once")
    XCTAssertEqual(cache.queue, [])
  }

  // A refused change becomes a note, and the next save still goes.
  func testARefusalBecomesANote() async throws {
    let store = FakeStore()
    await store.setRefuse([["op": 0, "id": "s1", "reason": "changed", "rev": 4, "device": "web-3f9a", "by": "igor"]])
    var cache = board()
    cache.enqueue([["op": "erase", "ids": ["s1"]]])
    _ = await sync(store).run(&cache) { _ in }
    XCTAssertEqual(cache.notes.map(\.id), ["s1"])
    XCTAssertEqual(cache.queue, [])
  }

  @MainActor
  func testKeepTakesInkRefusedWhileCreateAndSaveAreInFlight() async throws {
    let (session, result, _) = await keepDuringSave(status: 200)
    let source = try XCTUnwrap(try result.get())
    let replacement = try XCTUnwrap(session.cache)

    XCTAssertEqual(replacement.boardID, "b-2")
    XCTAssertEqual(CockpitBoardEdit.strokes(replacement).map(\.id), ["s3", "s5"])
    XCTAssertEqual(source.boardID, "b-1")
    XCTAssertTrue(source.setAside.isEmpty)
    XCTAssertTrue(source.queue.isEmpty)
    XCTAssertTrue(CockpitBoardEdit.strokes(source).isEmpty)

    let store = FakeStore()
    await session.sync(sync(store), save: { _ in }, finished: { _, _ in })
    let asked = await store.asked
    let posted = await store.posted
    XCTAssertEqual(asked.last, "POST /boards/b-2/ops")
    XCTAssertEqual(posted.first?["ops"]?.array, [addStroke("s3"), addStroke("s5")])
  }

  @MainActor
  func testKeepWritesLargeRecoveryAsSendableSavesInOrder() async throws {
    let session = CockpitBoardSession()
    let ids = ["s3", "s5"]
    let point: BoardStoreJSON = [1000.25, -1000.25, 0.5, 1000, 0, 1, 2]
    let points = BoardStoreJSON.array(Array(repeating: point, count: 130_000))
    var initial = board()
    initial.setAside = ids.map { id in
      ["op": "add_strokes", "strokes": [["id": .string(id), "pts": points]]]
    }
    session.open(initial)

    var written: BoardStoreCache?
    let source = try await session.keepInk(
      newID: "b-2", device: "ipad-7c2e", syncSource: { XCTFail("The source queue is empty") },
      save: { if $0.boardID == "b-2" { written = $0 } }, load: { _ in nil }, createBoard: { _ in 200 })
    let replacement = try XCTUnwrap(written)

    XCTAssertEqual(source?.setAside, [])
    XCTAssertEqual(replacement.queue.count, 2)
    XCTAssertEqual(CockpitBoardEdit.strokes(replacement).map(\.id), ids)
    for (index, batch) in replacement.queue.enumerated() {
      var frozen = batch
      frozen.batchID = "batch-\(index)"
      frozen.baseRev = index
      frozen.deviceAt = "2026-11-25T10:00:00Z"
      let request = try CockpitBoardStore.postRequest(
        board: replacement.boardID, body: frozen.wire(device: "ipad-7c2e", by: "igor"), cockpit: cockpit)
      let body = try XCTUnwrap(request.httpBody)
      XCTAssertLessThan(body.count, 8_000_000)
    }
  }

  @MainActor
  func testKeepStaysOnSourceWhenASaveCannotSettle() async throws {
    let (session, result, problem) = await keepDuringSave(status: 503)
    XCTAssertThrowsError(try result.get()) { error in
      guard case CockpitBoardSession.KeepError.savesWaiting = error else {
        return XCTFail("Expected waiting saves, got \(error)")
      }
    }
    let source = try XCTUnwrap(session.cache)

    XCTAssertEqual(source.boardID, "b-1")
    XCTAssertEqual(source.setAside, [addStroke("s3")])
    XCTAssertEqual(source.queue.first?.ops, [addStroke("s5")])
    XCTAssertEqual(source.queue.first?.batchID, "batch-1")
    XCTAssertEqual(CockpitBoardEdit.strokes(source).map(\.id), ["s5"])
    XCTAssertEqual(source.keptInto, "b-2", "the board the Cockpit made is remembered (bead hzgg)")
    XCTAssertTrue(problem?.contains("POST /boards/b-1/ops") == true)

    let offline = CockpitBoardSync(
      cockpit: cockpit, device: "ipad-7c2e", by: "igor", send: { _ in (503, Data()) },
      newBatchID: { "unused" }, now: { "t" })
    do {
      _ = try await session.keepInk(
        newID: "b-3", device: "ipad-7c2e",
        syncSource: { await session.sync(offline, save: { _ in }, finished: { _, _ in }) },
        save: { XCTAssertEqual($0.boardID, "b-1", "No replacement should be written") }, load: { _ in nil },
        createBoard: { _ in
          XCTFail("The source is still waiting for a save")
          return 200
        })
      XCTFail("Expected waiting saves")
    } catch CockpitBoardSession.KeepError.savesWaiting {
      XCTAssertEqual(session.cache, source)
    }
  }

  @MainActor
  // Bead hzgg: a stroke drawn while the new board was being made held the handoff; the retry finishes that board.
  func testKeepRetriesTheFrozenSourceSaveThenFinishesTheSameBoard() async throws {
    let (session, _, _) = await keepDuringSave(status: 503)
    let recovered = FakeStore()
    await recovered.setRefuse([["op": 0, "id": "s5", "reason": "deleted", "rev": 5]])
    let pass = sync(recovered)
    let source = try await session.keepInk(
      newID: "b-3", device: "ipad-7c2e",
      syncSource: { await session.sync(pass, save: { _ in }, finished: { _, _ in }) },
      save: { _ in }, load: { _ in nil },
      createBoard: { body in
        XCTAssertEqual(body["id"]?.string, "b-2", "no second (kept ink) board")
        let asked = await recovered.asked
        let posted = await recovered.posted
        XCTAssertEqual(asked, ["GET /boards/b-1/ops?since=5", "POST /boards/b-1/ops"])
        XCTAssertEqual(posted.first?["batch_id"]?.string, "batch-1")
        return 200
      })
    XCTAssertEqual(source?.setAside, [])
    XCTAssertNil(source?.keptInto)
    let replacement = try XCTUnwrap(session.cache)
    XCTAssertEqual(replacement.boardID, "b-2")
    XCTAssertEqual(CockpitBoardEdit.strokes(replacement).map(\.id), ["s3", "s5"])
  }

  @MainActor
  func testKeepLeavesBothRefusedStrokesOnSourceWhenReplacementWriteFails() async {
    var written: [String: BoardStoreCache] = [:]
    let (session, result, _) = await keepDuringSave(status: 200) { copy in
      if copy.boardID == "b-2" {
        XCTAssertEqual(CockpitBoardEdit.strokes(copy).map(\.id), ["s3", "s5"])
        throw CocoaError(.fileWriteOutOfSpace)
      }
      written[copy.boardID] = copy
    }
    XCTAssertThrowsError(try result.get()) { error in
      guard case CockpitBoardSession.KeepError.replacementWriteFailed = error else {
        return XCTFail("Expected a replacement write failure, got \(error)")
      }
    }
    XCTAssertEqual(session.cache?.boardID, "b-1")
    XCTAssertEqual(session.cache?.setAside, [addStroke("s3"), addStroke("s5")])
    XCTAssertEqual(written["b-1"], session.cache)
    XCTAssertNil(written["b-2"])
  }

  // Bead qbv7: the new board's copy couldn't be written; the retry finishes the same board with each stroke once.
  @MainActor
  func testKeepRetryAfterAFailedReplacementWriteFinishesTheSameBoard() async throws {
    let disk = KeepDisk()
    disk.failing = "b-2"
    let (session, first, _) = await keepDuringSave(status: 200, saveCopy: disk.save, load: disk.load)
    XCTAssertThrowsError(try first.get())
    XCTAssertEqual(disk.copies["b-1"]?.keptInto, "b-2")
    XCTAssertNil(disk.copies["b-2"])

    disk.failing = nil
    var created: [String] = []
    let source = try await session.keepInk(
      newID: "b-3", device: "ipad-7c2e", syncSource: {}, save: disk.save, load: disk.load,
      createBoard: { body in
        created.append(body["id"]?.string ?? "")
        return 200
      })
    XCTAssertEqual(created, ["b-2"])
    XCTAssertEqual(session.cache?.boardID, "b-2")
    XCTAssertEqual(disk.copies["b-1"], source)
    XCTAssertEqual(disk.copies["b-1"]?.setAside, [])
    XCTAssertNil(disk.copies["b-1"]?.keptInto)
    XCTAssertEqual(CockpitBoardEdit.strokes(try XCTUnwrap(disk.copies["b-2"])).map(\.id), ["s3", "s5"])
  }

  // Bead qbv7: the source's cleared copy couldn't be written. The old canvas stays, offering its ink, and the retry
  // clears it without adding the ink to the new board twice.
  @MainActor
  func testKeepStaysOnSourceWhenItsClearFailsAndTheRetryAddsNothingTwice() async throws {
    let disk = KeepDisk()
    disk.failCleared = true
    let (session, first, _) = await keepDuringSave(status: 200, saveCopy: disk.save, load: disk.load)
    XCTAssertThrowsError(try first.get()) { error in
      guard case CockpitBoardSession.KeepError.sourceWriteFailed = error else {
        return XCTFail("Expected the source write to fail, got \(error)")
      }
    }
    XCTAssertEqual(session.cache?.boardID, "b-1", "the canvas stays on the old board")
    XCTAssertEqual(session.cache?.setAside, [addStroke("s3"), addStroke("s5")])
    XCTAssertEqual(disk.copies["b-1"]?.setAside, [addStroke("s3"), addStroke("s5")])
    let written = try XCTUnwrap(disk.copies["b-2"])
    XCTAssertEqual(CockpitBoardEdit.strokes(written).map(\.id), ["s3", "s5"])

    disk.failCleared = false
    var created: [String] = []
    _ = try await session.keepInk(
      newID: "b-3", device: "ipad-7c2e", syncSource: {}, save: disk.save, load: disk.load,
      createBoard: { body in
        created.append(body["id"]?.string ?? "")
        return 200
      })
    XCTAssertEqual(created, ["b-2"])
    let replacement = try XCTUnwrap(session.cache)
    XCTAssertEqual(replacement.boardID, "b-2")
    XCTAssertEqual(replacement.queue, written.queue, "nothing queued twice")
    XCTAssertEqual(disk.copies["b-1"]?.setAside, [])
  }

  // Beads qbv7, hzgg: the app closed after the Cockpit made the board, before the handoff; the copy on disk names the
  // board, so the next Keep after a relaunch finishes it.
  @MainActor
  func testKeepAfterARelaunchFinishesTheBoardTheCockpitAlreadyMade() async throws {
    let disk = KeepDisk()
    let session = recoverySession()
    do {
      _ = try await session.keepInk(
        newID: "b-2", device: "ipad-7c2e", syncSource: {}, save: disk.save, load: disk.load,
        createBoard: { _ in throw URLError(.networkConnectionLost) })
      XCTFail("Expected the create's answer to be lost")
    } catch {}
    let relaunched = CockpitBoardSession()
    relaunched.open(try XCTUnwrap(disk.copies["b-1"]))
    var created: [String] = []
    _ = try await relaunched.keepInk(
      newID: "b-9", device: "ipad-7c2e", syncSource: {}, save: disk.save, load: disk.load,
      createBoard: { body in
        created.append(body["id"]?.string ?? "")
        return 200
      })
    XCTAssertEqual(created, ["b-2"])
    XCTAssertEqual(relaunched.cache?.boardID, "b-2")
    XCTAssertEqual(CockpitBoardEdit.strokes(try XCTUnwrap(relaunched.cache)).map(\.id), ["s3"])
  }

  // A copy written before the handoff was remembered still loads, and letting the ink go forgets the new board.
  @MainActor
  func testOlderCopiesLoadAndLettingGoForgetsTheNewBoard() throws {
    let data = try JSONEncoder().encode(board())
    XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("keptInto"))
    XCTAssertEqual(try JSONDecoder().decode(BoardStoreCache.self, from: data), board())

    var cache = board()
    cache.setAside = [addStroke("s3")]
    cache.keptInto = "b-2"
    let session = CockpitBoardSession()
    session.open(cache)
    XCTAssertTrue(session.discardSetAside())
    XCTAssertNil(session.cache?.keptInto)
  }

  // Bead 70y5: the session alone owns "Keep is underway". A second Keep while one runs does nothing and leaves it on, so
  // the buttons stay disabled until the first one ends.
  @MainActor
  func testASecondKeepWhileOneRunsLeavesTheFirstInCharge() async throws {
    let session = recoverySession()
    var changes: [Bool] = []
    session.keepingChanged = { changes.append($0) }
    let createReply = HeldBoardReply<Int>("replacement requested")
    let first = Task {
      try await session.keepInk(
        newID: "b-2", device: "ipad-7c2e", syncSource: {}, save: { _ in }, load: { _ in nil },
        createBoard: { _ in await createReply.receive() })
    }
    await fulfillment(of: [createReply.requested], timeout: 5)
    XCTAssertTrue(session.keeping)

    let second = try await session.keepInk(
      newID: "b-3", device: "ipad-7c2e", syncSource: {}, save: { _ in XCTFail("The second Keep writes nothing") },
      load: { _ in nil },
      createBoard: { _ in
        XCTFail("The second Keep asks for no board")
        return 200
      })
    XCTAssertNil(second)
    XCTAssertTrue(session.keeping, "the first Keep is still underway")
    XCTAssertFalse(session.discardSetAside(), "Let it go waits too")

    createReply.send(200)
    _ = try await first.value
    XCTAssertFalse(session.keeping)
    XCTAssertEqual(changes, [true, false])
    XCTAssertEqual(session.cache?.boardID, "b-2")
  }

  @MainActor
  func testLetGoPreservesInkRefusedByTheReturningSave() async throws {
    let session = recoverySession()
    let saveReply = HeldBoardReply<(Int, Data)>("source save requested")
    let sync = recoverySync(saveReply)
    session.enqueue([addStroke("s5")])
    let save = Task { await session.sync(sync, save: { _ in }, finished: { _, _ in }) }
    await fulfillment(of: [saveReply.requested], timeout: 5)

    XCTAssertTrue(session.discardSetAside())
    XCTAssertEqual(session.cache?.setAside, [])
    saveReply.send((200, deletedSaveAnswer))
    await save.value

    XCTAssertEqual(session.cache?.boardID, "b-1")
    XCTAssertEqual(session.cache?.setAside, [addStroke("s5")])
    XCTAssertEqual(session.cache?.queue, [])
  }

  // Story 1374: a Let it go while a pass sets aside new ink forgets the remembered board, so the next Keep makes a
  // fresh one rather than finishing the board that held the ink let go.
  @MainActor
  func testLetGoDuringAPassThatSetsInkAsideForgetsTheRememberedBoard() async throws {
    let session = CockpitBoardSession()
    var cache = board()
    cache.setAside = [addStroke("s3")]
    cache.keptInto = "b-2"
    session.open(cache)
    let saveReply = HeldBoardReply<(Int, Data)>("source save requested")
    let sync = recoverySync(saveReply)
    session.enqueue([addStroke("s5")])
    let save = Task { await session.sync(sync, save: { _ in }, finished: { _, _ in }) }
    await fulfillment(of: [saveReply.requested], timeout: 5)

    XCTAssertTrue(session.discardSetAside())
    saveReply.send((200, deletedSaveAnswer))
    await save.value

    XCTAssertEqual(session.cache?.setAside, [addStroke("s5")])
    XCTAssertNil(session.cache?.keptInto)
    var created: [String] = []
    var loaded: [String] = []
    _ = try await session.keepInk(
      newID: "b-3", device: "ipad-7c2e", syncSource: {}, save: { _ in },
      load: { id in
        loaded.append(id)
        return nil
      },
      createBoard: { body in
        created.append(body["id"]?.string ?? "")
        return 200
      })
    XCTAssertEqual(created, ["b-3"])
    XCTAssertEqual(loaded, ["b-3"], "the stale copy of the board let go is never read")
    XCTAssertEqual(CockpitBoardEdit.strokes(try XCTUnwrap(session.cache)).map(\.id), ["s5"])
  }

  @MainActor
  func testHeldReplyDeliversAResponseSentBeforeTheRequest() async {
    let reply = HeldBoardReply<Int>("late request")
    let delivered = expectation(description: "early response delivered")
    reply.send(200)
    var value: Int?
    let request = Task {
      value = await reply.receive()
      delivered.fulfill()
    }

    await fulfillment(of: [reply.requested, delivered], timeout: 5)
    if value == nil { reply.send(500) }
    await request.value
    XCTAssertEqual(value, 200)
  }

  @MainActor
  private func keepDuringSave(
    status: Int, saveCopy: @escaping (BoardStoreCache) throws -> Void = { _ in },
    load: @escaping (String) -> BoardStoreCache? = { _ in nil }
  ) async -> (CockpitBoardSession, Result<BoardStoreCache?, Error>, String?) {
    let session = recoverySession()
    let createReply = HeldBoardReply<Int>("replacement requested")
    let createAnswered = expectation(description: "create response delivered")
    let keep = Task {
      try await session.keepInk(
        newID: "b-2", device: "ipad-7c2e", syncSource: { XCTFail("The source starts with no waiting saves") },
        save: saveCopy, load: load
      ) { body in
        XCTAssertEqual(body, ["id": "b-2", "name": "Store trial (kept ink)", "device": "ipad-7c2e"])
        let status = await createReply.receive()
        createAnswered.fulfill()
        return status
      }
    }
    await fulfillment(of: [createReply.requested], timeout: 5)
    XCTAssertFalse(session.discardSetAside())

    let saveReply = HeldBoardReply<(Int, Data)>("source save requested")
    let sync = recoverySync(saveReply)
    session.enqueue([addStroke("s5")])
    let save = Task {
      var problem: String?
      await session.sync(sync, save: saveCopy, finished: { report, _ in problem = report.problem })
      return problem
    }
    await fulfillment(of: [saveReply.requested], timeout: 5)
    createReply.send(200)
    await fulfillment(of: [createAnswered], timeout: 5)
    XCTAssertEqual(session.cache?.boardID, "b-1")
    saveReply.send((status, deletedSaveAnswer))

    let problem = await save.value
    return (session, await keep.result, problem)
  }

  @MainActor
  private func recoverySession() -> CockpitBoardSession {
    let session = CockpitBoardSession()
    var cache = board()
    cache.setAside = [addStroke("s3")]
    session.open(cache)
    return session
  }

  private func addStroke(_ id: String) -> BoardStoreJSON {
    ["op": "add_strokes", "strokes": [stroke(id)]]
  }

  private var deletedSaveAnswer: Data {
    CockpitBoardStore.data([
      "ok": true, "rev": 5, "applied": [],
      "refused": [["op": 0, "id": "s5", "reason": "deleted", "rev": 5, "device": "web-3f9a", "by": "igor", "at": "t"]],
    ])
  }

  private func recoverySync(_ saveReply: HeldBoardReply<(Int, Data)>) -> CockpitBoardSync {
    CockpitBoardSync(
      cockpit: cockpit, device: "ipad-7c2e", by: "igor",
      send: { request in
        if request.httpMethod == "POST" { return await saveReply.receive() }
        return (200, CockpitBoardStore.data(["rev": 5, "batches": []]))
      }, newBatchID: { "batch-1" }, now: { "t" })
  }

  // Not answering: a pass stops with a copyable problem naming the address and what failed.
  func testUnreachableIsACopyableProblem() async {
    var cache = board()
    let sync = CockpitBoardSync(
      cockpit: cockpit, device: "ipad-7c2e", by: "igor", send: { _ in throw URLError(.cannotFindHost) },
      newBatchID: { "x" }, now: { "t" })
    let report = await sync.run(&cache) { _ in }
    let problem = try? XCTUnwrap(report.problem)
    XCTAssertTrue(problem?.contains(cockpit) == true)
    XCTAssertTrue(problem?.contains("ops?since=5") == true)
  }

  // Story 1341: a save leaves only once its frozen copy is on disk; a copy that can't be written stops the pass first.
  func testAnUnwrittenCopySendsNothing() async {
    let store = FakeStore()
    var cache = board()
    cache.enqueue([["op": "add_strokes", "strokes": [stroke("s1")]]])
    var writes = 0
    let report = await sync(store).run(&cache) { _ in
      writes += 1
      if writes > 1 { throw CocoaError(.fileWriteOutOfSpace) }
    }
    let asked = await store.asked
    XCTAssertEqual(asked, ["GET /boards/b-1/ops?since=5"], "no POST without the frozen copy on disk")
    XCTAssertNotNil(report.problem)
    XCTAssertEqual(report.sent, 0)
  }

  // An ops answer with no rev is a problem, not a clean pass.
  func testAnAnswerWithoutRevIsAProblem() async {
    var cache = board()
    cache.enqueue([["op": "add_strokes", "strokes": [stroke("s1")]]])
    let sync = CockpitBoardSync(
      cockpit: cockpit, device: "ipad-7c2e", by: "igor",
      send: { _ in (200, CockpitBoardStore.data(["batches": []])) }, newBatchID: { "x" }, now: { "t" })
    let report = await sync.run(&cache) { _ in }
    XCTAssertTrue(report.problem?.contains("ops?since=5") == true)
    XCTAssertFalse(report.pulled)
    XCTAssertEqual(cache.queue.count, 1)
  }
}

@MainActor
private final class HeldBoardReply<Value: Sendable> {
  let requested: XCTestExpectation
  private var waiter: CheckedContinuation<Value, Never>?
  private var buffered: Value?

  init(_ description: String) {
    requested = XCTestExpectation(description: description)
  }

  func receive() async -> Value {
    await withCheckedContinuation { continuation in
      if let buffered {
        self.buffered = nil
        continuation.resume(returning: buffered)
      } else {
        waiter = continuation
      }
      requested.fulfill()
    }
  }

  func send(_ value: Value) {
    if let waiter {
      self.waiter = nil
      waiter.resume(returning: value)
    } else {
      buffered = value
    }
  }
}

private final class IDs: @unchecked Sendable {
  private var ids: [String]
  private let lock = NSLock()
  init(_ ids: [String]) { self.ids = ids }
  func take() -> String {
    lock.lock()
    defer { lock.unlock() }
    return ids.isEmpty ? UUID().uuidString : ids.removeFirst()
  }
}

/// The device's copies for the Keep tests, by board, with a write that can be made to fail.
@MainActor
private final class KeepDisk {
  var copies: [String: BoardStoreCache] = [:]
  /// Writes of this board fail.
  var failing: String?
  /// Writes of a copy whose set-aside ink was cleared by a handoff fail.
  var failCleared = false

  func save(_ copy: BoardStoreCache) throws {
    if copy.boardID == failing || (failCleared && copy.setAside.isEmpty && copy.boardID == "b-1") {
      throw CocoaError(.fileWriteOutOfSpace)
    }
    copies[copy.boardID] = copy
  }

  func load(_ board: String) -> BoardStoreCache? { copies[board] }
}
