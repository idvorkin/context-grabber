import XCTest

@testable import ContextCore

/// #1620, stories 499 and 1788–1790: the share card's words, tick and Send while the list of chats comes, or doesn't.
final class ShareCardStateTests: XCTestCase {
  private func row(_ key: String) -> ChatSummary {
    ChatSummary(
      key: key, title: key, lastTs: "2026-12-01T10:00:00+00:00", lastWho: "igor", lastText: "", done: false,
      archived: false, pinned: false)
  }

  func testALateListKeepsTheWordsAndNewChat() {
    var card = ShareCardState()
    card.message = "worth a read"
    card.showChats([row("a"), row("b")], recommended: "a")
    XCTAssertEqual(card.message, "worth a read")
    XCTAssertNil(card.thread, "the recommended chat is not ticked for him")
    XCTAssertEqual(card.button, "Start a chat")
  }

  func testAListReadAgainKeepsTheTickHeMade() {
    var card = ShareCardState()
    card.showChats([row("a"), row("b")], recommended: nil)
    card.pick("b")
    card.showChats([row("a")], recommended: "a")
    XCTAssertEqual(card.thread, "b")
    XCTAssertEqual(card.button, "Send")
  }

  func testSendNeverWaitsForTheList() {
    var card = ShareCardState()
    XCTAssertTrue(card.canSend(loaded: true, problem: false, added: false), "while the list is read")
    card.recordRead(.problem("New chat only: the Cockpit isn't answering."), ms: 6000)
    XCTAssertTrue(card.canSend(loaded: true, problem: false, added: false), "when it could not be read")
    XCTAssertNil(card.thread)
    XCTAssertFalse(card.canSend(loaded: false, problem: false, added: false), "the shared thing is not read yet")
    XCTAssertFalse(card.canSend(loaded: true, problem: true, added: false))
    XCTAssertFalse(card.canSend(loaded: true, problem: false, added: true), "sent once")
  }

  func testRetryReadsAgainOnceAndOnlyAfterAProblem() {
    var card = ShareCardState()
    card.message = "words"
    XCTAssertFalse(card.retry(), "a read is out")
    card.recordRead(.problem("no"), ms: 1)
    XCTAssertTrue(card.retry())
    XCTAssertNil(card.read, "the card says it is reading again")
    XCTAssertFalse(card.retry(), "a second tap starts no second read")
    card.showChats([row("a")], recommended: nil)
    XCTAssertFalse(card.retry(), "a list that came is not read again")
    XCTAssertEqual(card.message, "words")
  }

  func testTheLogSaysWhatTheListHeldAndHowLongItAndTheKeyboardTook() {
    var card = ShareCardState()
    XCTAssertEqual(card.offered(keyboardMs: nil), "reading; keyboard not up")
    card.recordRead(.threads([row("a")]), ms: 812)
    XCTAssertNil(card.read, "the shared item can still be loading")
    XCTAssertEqual(card.offered(keyboardMs: 340), "reading; list 812 ms; keyboard 340 ms")
    card.showChats([row("a")], recommended: nil)
    XCTAssertEqual(card.offered(keyboardMs: 340), "1 chats; list 812 ms; keyboard 340 ms")
  }

  func testFailureAppearsImmediatelyAndLogsOnceAcrossRetries() {
    var card = ShareCardState()
    let offline = ShareThreads.Read.problem("New chat only: the Cockpit isn't answering.")
    XCTAssertTrue(card.recordRead(offline, ms: 250))
    XCTAssertEqual(card.read, offline, "the card can show Copy and Retry even before the item is ready")
    XCTAssertTrue(card.retry())
    XCTAssertEqual(card.offered(keyboardMs: 340), "reading; list 250 ms; keyboard 340 ms")
    XCTAssertFalse(card.recordRead(offline, ms: 500), "a failed retry is part of the same spell")
    XCTAssertEqual(card.read, offline)
    XCTAssertEqual(card.readMs, 500)
    XCTAssertTrue(card.retry())
    XCTAssertEqual(card.offered(keyboardMs: 340), "reading; list 500 ms; keyboard 340 ms")
    XCTAssertFalse(card.recordRead(.threads([]), ms: 10))
    card.showChats([], recommended: nil)
    XCTAssertTrue(card.recordRead(offline, ms: 300), "a failure after a success starts a fresh spell")
  }
}
