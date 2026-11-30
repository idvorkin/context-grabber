// Server-driven pieces, slice 1 (#1564 option A; stories 1707–1709). The expectations come from the plan
// (2026-11-30-server-driven-pieces-plan.md) and the fields Larry agreed on the thread: `chips` (at most 3 drawn, the
// single `chip` still read, `chips` wins), `actions` (open, copy, post; an unknown kind or a bad entry is dropped and the
// rest kept), and a `post` that waits on the phone until the Cockpit takes it, once per id, with no expiry.

import XCTest

@testable import ContextCore

final class ChatThreadPiecesTests: XCTestCase {
  private func row(_ thread: String) throws -> ChatSummary {
    let body = "{\"ok\": true, \"threads\": [" + thread + "]}"
    return try XCTUnwrap(ChatWire.summaries(Data(body.utf8))?.first)
  }

  // MARK: Chips (story 1707)

  func testSeveralChipsComeInTheCockpitsOrder() throws {
    let r = try row(
      #"{"key": "p", "chips": [{"label": "Page", "icon": "doc.richtext"}, {"label": "ig-mbp-home", "icon": "laptopcomputer", "tint": "purple"}]}"#
    )
    XCTAssertEqual(r.chips.map(\.label), ["Page", "ig-mbp-home"])
    XCTAssertEqual(r.chips.last?.tint, .purple)
    XCTAssertEqual(r.chip?.label, "Page", "the first chip stays what `chip` answers")
  }

  func testTheSingleChipOfAnOlderCockpitStillShows() throws {
    let r = try row(#"{"key": "p", "chip": {"label": "Page"}}"#)
    XCTAssertEqual(r.chips.map(\.label), ["Page"])
  }

  func testChipsWinOverChipWhenBothCome() throws {
    let r = try row(#"{"key": "p", "chip": {"label": "Old"}, "chips": [{"label": "New"}]}"#)
    XCTAssertEqual(r.chips.map(\.label), ["New"])
  }

  func testAtMostThreeChipsAndABadOneIsLeftOut() throws {
    let r = try row(
      #"{"key": "p", "chips": [{"label": "A"}, {"label": ""}, "nonsense", {"label": "B"}, {"label": "C"}, {"label": "D"}]}"#
    )
    XCTAssertEqual(r.chips.map(\.label), ["A", "B", "C"])
  }

  func testAChipsFieldThatIsNotAListChangesNothing() throws {
    let r = try row(#"{"key": "p", "title": "T", "chips": "Page"}"#)
    XCTAssertEqual(r.title, "T")
    XCTAssertTrue(r.chips.isEmpty)
  }

  // MARK: Actions (story 1708)

  func testTheThreeKindsOfAction() throws {
    let r = try row(
      #"{"key": "p", "actions": [{"id": "archive", "label": "Archive", "kind": "post", "icon": "archivebox", "destructive": true}, {"id": "pr", "label": "Open PR #1567", "kind": "open", "url": "https://github.com/idvorkin/context-grabber/pull/1567"}, {"id": "copy", "label": "Copy PR link", "kind": "copy", "url": "https://github.com/idvorkin/context-grabber/pull/1567"}]}"#
    )
    XCTAssertEqual(r.actions.map(\.id), ["archive", "pr", "copy"])
    XCTAssertEqual(r.actions.map(\.kind), [.post, .open, .copy])
    XCTAssertTrue(r.actions[0].destructive)
    XCTAssertEqual(r.actions[0].icon, "archivebox")
    XCTAssertEqual(r.actions[1].url?.host(), "github.com")
  }

  func testAnUnknownKindOrABadEntryIsDroppedAndTheRestKept() throws {
    let r = try row(
      #"{"key": "p", "actions": [{"id": "x", "label": "Teleport", "kind": "teleport"}, {"id": "o", "label": "Open", "kind": "open"}, {"id": "j", "label": "Script", "kind": "open", "url": "javascript:alert(1)"}, {"id": "", "label": "No id", "kind": "post"}, {"id": "done", "label": "Mark done", "kind": "post"}]}"#
    )
    XCTAssertEqual(r.actions.map(\.id), ["done"], "open needs a web url; every other bad entry is left out alone")
  }

  func testAThreadWithoutActionsHasNone() throws {
    XCTAssertTrue(try row(#"{"key": "p"}"#).actions.isEmpty)
  }

  func testArchivingARowKeepsItsChipsAndActions() throws {
    let r = try row(
      #"{"key": "p", "chips": [{"label": "A"}, {"label": "B"}], "actions": [{"id": "d", "label": "D", "kind": "post"}]}"#
    )
    let archived = r.archiving(true)
    XCTAssertEqual(archived.chips, r.chips)
    XCTAssertEqual(archived.actions, r.actions)
    XCTAssertEqual(r.read().chips, r.chips)
  }

  // MARK: The wire

  func testTheActionRequest() throws {
    let request = try ChatWire.actionRequest("igor2-88g.1924", action: "archive", cockpit: "https://cockpit.example/")
    XCTAssertEqual(request.httpMethod, "POST")
    XCTAssertEqual(request.url?.absoluteString, "https://cockpit.example/chat/igor2-88g.1924/action")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
    let body = try XCTUnwrap(request.httpBody)
    XCTAssertEqual(try JSONSerialization.jsonObject(with: body) as? [String: String], ["id": "archive"])
  }

  func testTheReadsSayWhichPiecesThisBuildDraws() throws {
    XCTAssertEqual(ChatWire.piecesValue(AppBuild(build: "4200", sha: "d64d6bfe")), "chips,actions;build=d64d6bfe")
    XCTAssertEqual(ChatWire.piecesValue(.none), "chips,actions")
    let list = try ChatListPoll().request(cockpit: "https://cockpit.example")
    XCTAssertNotNil(list.value(forHTTPHeaderField: "X-Grabber-Pieces"))
    XCTAssertTrue(list.value(forHTTPHeaderField: "X-Grabber-Pieces")?.hasPrefix("chips,actions") == true)
  }
}

// MARK: Waiting actions (story 1709)

@MainActor
final class ChatActionQueueTests: XCTestCase {
  private let archive = ChatThreadAction(id: "archive", label: "Archive", kind: .post)
  private let done = ChatThreadAction(id: "done", label: "Mark done", kind: .post)

  /// A Cockpit whose answers are scripted per call: a status, or nil for no answer at all.
  private final class FakeCockpit {
    var answers: [Int?] = []
    var posted: [String] = []

    func transport(_ request: URLRequest) async throws -> (Data, Int?) {
      let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: String]
      posted.append((request.url?.pathComponents.dropLast().last ?? "") + ":" + (body?["id"] ?? ""))
      let answer = answers.isEmpty ? 200 : answers.removeFirst()
      guard let answer else { throw URLError(.notConnectedToInternet) }
      return (Data(), answer)
    }
  }

  private func queue(_ cockpit: FakeCockpit, saved: @escaping ([ChatPendingAction]) -> Void = { _ in })
    -> ChatActionQueue
  {
    ChatActionQueue(
      pending: [], cockpit: "https://cockpit.example", transport: { try await cockpit.transport($0) },
      save: saved)
  }

  func testATapWaitsOnceAndIsSaved() {
    var saved: [[ChatPendingAction]] = []
    let q = queue(FakeCockpit()) { saved.append($0) }
    XCTAssertTrue(q.add(archive, thread: "t", nowMs: 1))
    XCTAssertFalse(q.add(archive, thread: "t", nowMs: 2), "a second tap while it waits adds nothing")
    XCTAssertTrue(q.add(archive, thread: "u", nowMs: 3), "the same action on another thread is its own")
    XCTAssertEqual(q.waiting(on: "t").map(\.label), ["Archive"])
    XCTAssertEqual(saved.last?.count, 2)
  }

  func testOpenAndCopyNeverWait() {
    let q = queue(FakeCockpit())
    let open = ChatThreadAction(id: "o", label: "Open", kind: .open, url: URL(string: "https://example.com"))
    XCTAssertFalse(q.add(open, thread: "t", nowMs: 1))
    XCTAssertTrue(q.pending.isEmpty)
  }

  func testOfflineItKeepsEverythingThenSendsInOrderOnce() async {
    let cockpit = FakeCockpit()
    let q = queue(cockpit)
    q.add(archive, thread: "t", nowMs: 1)
    q.add(done, thread: "u", nowMs: 2)
    cockpit.answers = [nil]
    let away = await q.send(why: "tap")
    XCTAssertEqual(away.waiting, 2)
    XCTAssertTrue(away.sent.isEmpty)
    XCTAssertEqual(q.pending.count, 2, "no expiry: it waits until it is sent")

    let back = await q.send(why: "network_back")
    XCTAssertEqual(back.sent.map(\.id), ["archive", "done"])
    XCTAssertEqual(back.waiting, 0)
    XCTAssertTrue(q.pending.isEmpty)
    XCTAssertEqual(cockpit.posted, ["t:archive", "t:archive", "u:done"], "the first try, then each once")
  }

  func testAServerErrorWaitsAndARefusalIsDropped() async {
    let cockpit = FakeCockpit()
    let q = queue(cockpit)
    q.add(archive, thread: "t", nowMs: 1)
    q.add(done, thread: "u", nowMs: 2)
    cockpit.answers = [404, 503]
    let report = await q.send(why: "tap")
    XCTAssertEqual(report.refused.map(\.id), ["archive"], "a 404 says the action is wrong: never again")
    XCTAssertEqual(report.waiting, 1, "a 503 is the Cockpit's trouble: it waits")
    XCTAssertEqual(q.pending.map(\.id), ["done"])
  }

  func testTimeoutAndTooManyWait() {
    XCTAssertEqual(ChatActionQueue.outcome(status: 408), .later("HTTP 408"))
    XCTAssertEqual(ChatActionQueue.outcome(status: 429), .later("HTTP 429"))
    XCTAssertEqual(ChatActionQueue.outcome(status: 204), .taken)
    XCTAssertEqual(ChatActionQueue.outcome(status: 400), .refused)
    XCTAssertEqual(ChatActionQueue.outcome(status: nil), .later("no HTTP answer"))
  }

  func testWhatWasSavedComesBackAfterALaunch() {
    let kept = [ChatPendingAction(thread: "t", id: "archive", label: "Archive", queuedAt: 5)]
    let data = try? JSONEncoder().encode(kept)
    let back = data.flatMap { try? JSONDecoder().decode([ChatPendingAction].self, from: $0) }
    XCTAssertEqual(back, kept)
  }
}
