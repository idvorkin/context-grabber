// Server-driven pieces, slice 1 (#1564 option A; stories 1707–1709). The expectations come from the plan
// (2026-11-30-server-driven-pieces-plan.md) and the Cockpit's contract (its story 362, docs/chat-parity.md "Thread
// actions"): `chips` (at most 3 drawn, the single `chip` still read, `chips` wins), `actions` (open, copy, post; ids
// open_pr, archive, unarchive; an unknown kind or a bad entry is dropped and the rest kept), and a `post` that waits on
// the phone until the Cockpit takes it, once per id, with no expiry, sending the newest message its row showed as
// `seen`. Its answers: 200 done; 200 changed:false quiet, or a note for "newer message"; 400, 404 and 409 refusals with
// the Cockpit's reason; no answer or a 5xx stops the pass; any other status keeps that action waiting alone.

import XCTest

@testable import ContextCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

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
      #"{"key": "p", "actions": [{"id": "archive", "label": "Archive", "kind": "post", "icon": "archivebox", "destructive": true}, {"id": "open_pr", "label": "Open PR #1567", "kind": "open", "url": "https://github.com/idvorkin/context-grabber/pull/1567"}, {"id": "copy", "label": "Copy PR link", "kind": "copy", "url": "https://github.com/idvorkin/context-grabber/pull/1567"}]}"#
    )
    XCTAssertEqual(r.actions.map(\.id), ["archive", "open_pr", "copy"])
    XCTAssertEqual(r.actions.map(\.kind), [.post, .open, .copy])
    XCTAssertTrue(r.actions[0].destructive)
    XCTAssertEqual(r.actions[0].icon, "archivebox")
    XCTAssertEqual(r.actions[1].url?.host(), "github.com")
  }

  func testAnUnknownKindOrABadEntryIsDroppedAndTheRestKept() throws {
    let r = try row(
      #"{"key": "p", "actions": [{"id": "x", "label": "Teleport", "kind": "teleport"}, {"id": "o", "label": "Open", "kind": "open"}, {"id": "j", "label": "Script", "kind": "open", "url": "javascript:alert(1)"}, {"id": "", "label": "No id", "kind": "post"}, {"id": "archive", "label": "Archive", "kind": "post"}]}"#
    )
    XCTAssertEqual(r.actions.map(\.id), ["archive"], "open needs a web url; every other bad entry is left out alone")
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

  func testTheActionRequestSaysWhatTheRowSaw() throws {
    let request = try ChatWire.actionRequest(
      "igor2-88g.1924", action: "archive", seen: "a1b2c3", cockpit: "https://cockpit.example/")
    XCTAssertEqual(request.httpMethod, "POST")
    XCTAssertEqual(request.url?.absoluteString, "https://cockpit.example/chat/igor2-88g.1924/action")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
    let body = try XCTUnwrap(request.httpBody)
    XCTAssertEqual(
      try JSONSerialization.jsonObject(with: body) as? [String: String], ["id": "archive", "seen": "a1b2c3"])
    let blind = try ChatWire.actionRequest("t", action: "archive", cockpit: "https://cockpit.example")
    XCTAssertEqual(
      try JSONSerialization.jsonObject(with: blind.httpBody ?? Data()) as? [String: String], ["id": "archive"],
      "a row that knew no message sends no seen")
  }

  func testARowCarriesItsNewestMessagesId() throws {
    XCTAssertEqual(try row(#"{"key": "p", "last_id": "a1b2c3"}"#).lastId, "a1b2c3")
    XCTAssertNil(try row(#"{"key": "p", "last_id": ""}"#).lastId)
    XCTAssertNil(try row(#"{"key": "p"}"#).lastId)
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
  private let unarchive = ChatThreadAction(id: "unarchive", label: "Unarchive", kind: .post)

  /// A Cockpit whose answers are scripted per call: a status and its body, or nil for no answer at all.
  private final class FakeCockpit {
    var answers: [(Int, String)?] = []
    var posted: [String] = []
    var seen: [String?] = []

    func transport(_ request: URLRequest) async throws -> (Data, Int?) {
      let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: String]
      posted.append((request.url?.pathComponents.dropLast().last ?? "") + ":" + (body?["id"] ?? ""))
      seen.append(body?["seen"])
      let answer = answers.isEmpty ? (200, #"{"ok": true, "changed": true}"#) : answers.removeFirst()
      guard let answer else { throw URLError(.notConnectedToInternet) }
      return (Data(answer.1.utf8), answer.0)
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
    q.add(unarchive, thread: "u", nowMs: 2)
    cockpit.answers = [nil]
    let away = await q.send(why: "tap")
    XCTAssertEqual(away.waiting, 2)
    XCTAssertTrue(away.sent.isEmpty)
    XCTAssertEqual(q.pending.count, 2, "no expiry: it waits until it is sent")

    let back = await q.send(why: "network_back")
    XCTAssertEqual(back.sent.map(\.id), ["archive", "unarchive"])
    XCTAssertEqual(back.waiting, 0)
    XCTAssertTrue(q.pending.isEmpty)
    XCTAssertEqual(cockpit.posted, ["t:archive", "t:archive", "u:unarchive"], "the first try, then each once")
  }

  func testAServerErrorWaitsAndARefusalIsDropped() async {
    let cockpit = FakeCockpit()
    let q = queue(cockpit)
    q.add(archive, thread: "t", nowMs: 1)
    q.add(unarchive, thread: "u", nowMs: 2)
    cockpit.answers = [(404, #"{"ok": false, "error": "unknown action", "id": "archive"}"#), (503, "")]
    let report = await q.send(why: "tap")
    XCTAssertEqual(report.refused.map(\.action.id), ["archive"], "a 404 says the action is wrong: never again")
    XCTAssertEqual(report.refused.first?.reason, "unknown action", "with the Cockpit's own words for the error")
    XCTAssertEqual(report.refused.first?.status, 404)
    XCTAssertEqual(report.waiting, 1, "a 503 is the Cockpit's trouble: it waits")
    XCTAssertEqual(q.pending.map(\.id), ["unarchive"])
  }

  func testA409CarriesItsReason() async {
    let cockpit = FakeCockpit()
    let q = queue(cockpit)
    q.add(archive, thread: "pinned", nowMs: 1)
    cockpit.answers = [(409, #"{"ok": false, "id": "archive", "reason": "the pinned thread can't be archived"}"#)]
    let report = await q.send(why: "tap")
    XCTAssertEqual(report.refused.first?.reason, "the pinned thread can't be archived")
    XCTAssertEqual(report.refused.first?.status, 409)
    XCTAssertTrue(q.pending.isEmpty)
  }

  func testAStalePostIsQuietAndANewerMessageIsANote() async {
    let cockpit = FakeCockpit()
    let q = queue(cockpit)
    q.add(archive, thread: "t", seen: "m1", nowMs: 1)
    q.add(unarchive, thread: "u", seen: "m9", nowMs: 2)
    cockpit.answers = [
      (200, #"{"ok": true, "changed": false, "reason": "newer message"}"#),
      (200, #"{"ok": true, "changed": false}"#),
    ]
    let report = await q.send(why: "network_back")
    XCTAssertEqual(cockpit.seen, ["m1", "m9"], "each action says the newest message its row showed")
    XCTAssertEqual(report.notDone.map(\.action.id), ["archive"], "a newer reply kept the thread out of Done: a note")
    XCTAssertEqual(report.notDone.first?.reason, "newer message")
    XCTAssertEqual(report.notDone.first?.note, "Not archived: a newer message came", "story 1709's words on the row")
    XCTAssertEqual(report.sent.map(\.id), ["unarchive"], "already done: quiet")
    XCTAssertTrue(report.refused.isEmpty, "neither is an error")
    XCTAssertTrue(q.pending.isEmpty)
  }

  func testEachAnswerHasItsOutcome() {
    XCTAssertEqual(ChatActionQueue.outcome(status: 408), .held("HTTP 408"))
    XCTAssertEqual(ChatActionQueue.outcome(status: 429), .held("HTTP 429"))
    XCTAssertEqual(ChatActionQueue.outcome(status: 204), .taken)
    XCTAssertEqual(ChatActionQueue.outcome(status: 404), .refused(404, "HTTP 404"), "no reason given: the status")
    XCTAssertEqual(
      ChatActionQueue.outcome(status: 400, body: Data(#"{"ok": false, "error": "missing id"}"#.utf8)),
      .refused(400, "missing id"), "a 400 never succeeds: a refusal with the Cockpit's reason")
    for status in [401, 403, 415] {
      XCTAssertEqual(ChatActionQueue.outcome(status: status), .held("HTTP \(status)"), "it waits alone")
    }
    XCTAssertEqual(ChatActionQueue.outcome(status: nil), .later("no HTTP answer"))
    XCTAssertEqual(ChatActionQueue.outcome(status: 502), .later("HTTP 502"))
    XCTAssertEqual(
      ChatActionQueue.outcome(status: 200, body: Data(#"{"changed": false, "reason": "something else"}"#.utf8)), .taken,
      "changed:false for any other reason is quiet")
  }

  func testA400IsRefusedWithItsReason() async {
    let cockpit = FakeCockpit()
    let q = queue(cockpit)
    q.add(archive, thread: "t", nowMs: 1)
    q.add(unarchive, thread: "u", nowMs: 2)
    cockpit.answers = [(400, #"{"ok": false, "error": "bad thread key"}"#)]
    let report = await q.send(why: "tap")
    XCTAssertEqual(report.refused.map(\.action.id), ["archive"])
    XCTAssertEqual(report.refused.first?.reason, "bad thread key")
    XCTAssertEqual(report.refused.first?.status, 400)
    XCTAssertEqual(report.sent.map(\.id), ["unarchive"], "the queue behind it still goes")
    XCTAssertTrue(q.pending.isEmpty, "a 400 is never sent again")
  }

  func testAnAnswerThatIsNoOutcomeKeepsThatActionAndSendsTheNext() async {
    let cockpit = FakeCockpit()
    var saved: [[ChatPendingAction]] = []
    let q = queue(cockpit) { saved.append($0) }
    q.add(archive, thread: "t", nowMs: 1)
    q.add(unarchive, thread: "u", nowMs: 2)
    cockpit.answers = [(401, ""), (200, #"{"ok": true, "changed": true}"#)]
    let report = await q.send(why: "tap")
    XCTAssertEqual(cockpit.posted, ["t:archive", "u:unarchive"])
    XCTAssertEqual(report.sent.map(\.id), ["unarchive"], "a 401 at the head doesn't hold up the rest")
    XCTAssertTrue(report.refused.isEmpty, "a 401 is not a refusal")
    XCTAssertEqual(report.waiting, 1)
    XCTAssertEqual(q.pending.map(\.id), ["archive"], "it waits, still first")
    XCTAssertEqual(saved.last?.map(\.id), ["archive"])
  }

  func testTheCockpitDownOrUnreachableStopsThePass() async {
    for answer: (Int, String)? in [(503, ""), nil] {
      let cockpit = FakeCockpit()
      let q = queue(cockpit)
      q.add(archive, thread: "t", nowMs: 1)
      q.add(unarchive, thread: "u", nowMs: 2)
      cockpit.answers = [answer]
      let report = await q.send(why: "tap")
      XCTAssertEqual(cockpit.posted, ["t:archive"], "nothing more is tried while it is away")
      XCTAssertEqual(report.waiting, 2)
      XCTAssertEqual(q.pending.map(\.id), ["archive", "unarchive"])
    }
  }

  func testWhatWasSavedComesBackAfterALaunch() {
    let kept = [ChatPendingAction(thread: "t", id: "archive", label: "Archive", queuedAt: 5, seen: "m1")]
    let data = try? JSONEncoder().encode(kept)
    let back = data.flatMap { try? JSONDecoder().decode([ChatPendingAction].self, from: $0) }
    XCTAssertEqual(back, kept)
  }
}
