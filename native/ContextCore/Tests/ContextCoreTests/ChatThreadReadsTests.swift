// A thread's read once it lands, an open thread's polls, a PR chip's state and a thread's links: rules the chat model
// used to hold ("Chats load slow", #736, #809, stories 553, 1135, 2050), here in milliseconds.

import ContextCore
import XCTest

final class ChatThreadReadsTests: XCTestCase {
  private func message(_ id: String, _ who: String, error: Bool = false) -> ChatMessage {
    ChatMessage(id: id, ts: "2026-12-14T10:00:00Z", who: who, text: id, isError: error)
  }

  private func sent(_ id: String, thread: String) -> InboxItem {
    var item = InboxItem(id: id, kind: .text, sharedAt: 0, text: id, thread: thread)
    item.delivery = .sent(at: 1, thread: thread)
    return item
  }

  // MARK: Landing

  func testTheOpensFirstReadMarksSeenAndANewReplyFromLarryDoesToo() {
    let rows = [message("m1", "igor"), message("m2", "larry")]
    XCTAssertTrue(ChatThreadLanding.landed("t", rows: rows, before: nil, opening: true, items: []).marksSeen)
    XCTAssertFalse(
      ChatThreadLanding.landed("t", rows: rows, before: nil, opening: false, items: []).marksSeen,
      "a first read that isn't the open's marks nothing")
    XCTAssertTrue(ChatThreadLanding.landed("t", rows: rows, before: "m1", opening: false, items: []).marksSeen)
    XCTAssertFalse(
      ChatThreadLanding.landed("t", rows: rows, before: "m2", opening: false, items: []).marksSeen,
      "nothing new")
    let mine = rows + [message("m3", "igor")]
    XCTAssertFalse(ChatThreadLanding.landed("t", rows: mine, before: "m2", opening: false, items: []).marksSeen)
    let moved = rows + [message("m3", "system")]
    XCTAssertFalse(ChatThreadLanding.landed("t", rows: moved, before: "m2", opening: false, items: []).marksSeen)
  }

  func testOnlySentItemsTheThreadNowHoldsLeaveTheOutbox() {
    let rows = [message("a", "igor"), message("b", "larry")]
    let held = sent("a", thread: "t")
    let elsewhere = sent("a", thread: "u")
    let notYet = sent("c", thread: "t")
    let waiting = InboxItem(id: "a", kind: .text, sharedAt: 0, text: "a", thread: "t")
    let landed = ChatThreadLanding.landed(
      "t", rows: rows, before: nil, opening: false, items: [held, elsewhere, notYet, waiting])
    XCTAssertEqual(landed.delivered.map(\.id), ["a"])
    XCTAssertEqual(landed.delivered.first?.chatThread, "t")
  }

  func testANewErrorAtTheEndIsAFailedReplyOnce() {
    let rows = [message("m1", "igor"), message("e1", "larry", error: true)]
    XCTAssertEqual(
      ChatThreadLanding.landed("t", rows: rows, before: "m1", opening: false, items: []).failedReply?.id, "e1")
    XCTAssertNil(ChatThreadLanding.landed("t", rows: rows, before: "e1", opening: false, items: []).failedReply)
    XCTAssertNil(ChatThreadLanding.landed("t", rows: [], before: nil, opening: false, items: []).failedReply)
  }

  // MARK: Polls

  func testUnchangedPollsAreCountedAndLoggedOnlyWhenThereWereAny() {
    var tally = ChatPollTally()
    tally.read("t", .whole(count: 3), bytes: 900)
    tally.read("t", .unchanged, bytes: 0)
    tally.read("t", .unchanged, bytes: 0)
    tally.read("t", .changed(new: 1, changed: 0), bytes: 100)
    tally.read("t", .failed("HTTP 500"), bytes: 50)
    XCTAssertEqual(tally.closed("t"), ChatPollTally.Tally(unchanged: 2, bytes: 1000))
    XCTAssertNil(tally.closed("t"), "forgotten once closed")
    tally.read("u", .whole(count: 1), bytes: 10)
    XCTAssertNil(tally.closed("u"), "no unchanged poll: nothing to log")
    tally.read("u", .unchanged, bytes: 0)
    XCTAssertEqual(tally.closed("u"), ChatPollTally.Tally(unchanged: 1, bytes: 0), "the closed tally started over")
  }

  // MARK: PR chips

  func testAPRsStateChangesOnlyWhenTheAnswerDiffersAndAFailureLogsOnce() throws {
    var watch = ChatPRWatch()
    let open = try XCTUnwrap(ChatPRStates.parse(Data(#"{"ok": true, "states": {"r#1": {"state": "open"}}}"#.utf8)))
    XCTAssertTrue(watch.answered(["r#1"], open))
    XCTAssertEqual(watch.states["r#1"], .open)
    XCTAssertFalse(watch.answered(["r#1"], open), "the same answer changes nothing")
    XCTAssertTrue(watch.failed())
    XCTAssertFalse(watch.failed(), "a Cockpit that stays down is logged once")
    _ = watch.answered(["r#1"], open)
    XCTAssertTrue(watch.failed(), "a check that succeeded starts the count over")
    let none = try XCTUnwrap(ChatPRStates.parse(Data(#"{"ok": true, "states": {}}"#.utf8)))
    XCTAssertTrue(watch.answered(["r#1"], none))
    XCTAssertNil(watch.states["r#1"], "a ref left out goes back to its number alone")
  }

  // MARK: Links

  func testFoldsAreRememberedSorted() {
    var links = ChatThreadLinks(saved: nil)
    XCTAssertTrue(links.folded.isEmpty)
    links.setFolded("b", true)
    links.setFolded("a", true)
    XCTAssertEqual(links.saved, #"["a","b"]"#)
    links.setFolded("b", false)
    XCTAssertEqual(ChatThreadLinks(saved: links.saved).folded, ["a"])
    XCTAssertTrue(ChatThreadLinks(saved: "not json").folded.isEmpty)
  }

  func testARowReadsItsLinksOncePerActivity() {
    var links = ChatThreadLinks(saved: nil)
    let row = ChatSummary(key: "t", title: "T", lastTs: "1", lastWho: "larry", lastText: "")
    XCTAssertTrue(links.rowNeedsRead(row))
    let rows = [ChatMessage(id: "m", ts: "1", who: "larry", text: "see https://example.com/a")]
    links.rowRead(row, rows)
    XCTAssertFalse(links.rowNeedsRead(row))
    XCTAssertEqual(links.links["t"]?.count, 1)
    let newer = ChatSummary(key: "t", title: "T", lastTs: "2", lastWho: "larry", lastText: "")
    XCTAssertTrue(links.rowNeedsRead(newer))
    links.rowFailed(newer)
    XCTAssertFalse(links.rowNeedsRead(newer), "a failure waits for the next activity")
    let empty = ChatSummary(key: "e", title: "E", count: 0, lastTs: "1", lastWho: "larry", lastText: "")
    XCTAssertFalse(links.rowNeedsRead(empty), "a thread with no messages has no links to read")
    links.threadRead("t", [])
    XCTAssertEqual(links.links["t"], [])
  }
}
