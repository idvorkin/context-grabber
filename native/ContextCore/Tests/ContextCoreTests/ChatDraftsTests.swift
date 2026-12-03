import XCTest

@testable import ContextCore

/// Stories 1794–1797 (bead context-grabber-0gon): whose unsent words are whose.
final class ChatDraftsTests: XCTestCase {
  func testEachChatKeepsItsOwnWords() {
    var drafts = ChatDrafts()
    drafts.set("to a", at: .thread("a"))
    drafts.set("to someone new", at: .new)
    XCTAssertEqual(drafts.text(at: .thread("a")), "to a")
    XCTAssertEqual(drafts.text(at: .thread("b")), "")
    XCTAssertEqual(drafts.text(at: .new), "to someone new")
    XCTAssertEqual(drafts.text(at: .thread("new")), "", "a thread named like the new chat's place is another chat")
  }

  func testSentOrBlankWordsAreGone() {
    var drafts = ChatDrafts()
    drafts.set("hello", at: .thread("a"))
    drafts.set(" \n", at: .thread("a"))
    XCTAssertEqual(drafts, ChatDrafts())
  }

  func testTheyComeBackFromTheFile() throws {
    var drafts = ChatDrafts()
    drafts.set("two\nlines", at: .thread("a"))
    let back = try JSONDecoder().decode(ChatDrafts.self, from: JSONEncoder().encode(drafts))
    XCTAssertEqual(back.text(at: .thread("a")), "two\nlines")
  }

  func testWordsAfterAFirstMessageFollowItToItsThread() {
    var drafts = ChatDrafts()
    let waiting = ChatDrafts.place(fixedKey: nil, landed: nil, sent: "m1", target: .waiting)
    drafts.set("and then", at: waiting)
    XCTAssertEqual(drafts.text(at: .new), "", "the next new chat starts empty")
    XCTAssertEqual(drafts.moved(from: waiting, to: .thread("a"), words: "and then"), "and then")
    XCTAssertEqual(drafts.text(at: .thread("a")), "and then")
    XCTAssertEqual(drafts.text(at: waiting), "")
  }

  func testWordsLeftBeforeItLandedAreFoundInTheThread() {
    var drafts = ChatDrafts()
    drafts.set("and then", at: .following(first: "m1"))
    drafts.adopt(into: "a", firstMessages: ["m0", "m1"])
    XCTAssertEqual(drafts.text(at: .thread("a")), "and then")
    drafts.set("later words", at: .following(first: "m2"))
    drafts.adopt(into: "a", firstMessages: ["m2"])
    XCTAssertEqual(drafts.text(at: .thread("a")), "and then", "a thread's own words are never written over")
    XCTAssertEqual(drafts.text(at: .following(first: "m2")), "later words")
  }

  func testABarGoingToAnotherThreadTakesThatThreadsWords() {
    var drafts = ChatDrafts()
    drafts.set("b's", at: .thread("b"))
    XCTAssertEqual(drafts.moved(from: .thread("a"), to: .thread("b"), words: "a's"), "b's")
    XCTAssertEqual(drafts.text(at: .thread("a")), "a's")
  }

  func testARefusedFirstMessagesWordsStayWithTheNewChat() {
    let place = ChatDrafts.place(fixedKey: nil, landed: nil, sent: "m1", target: .refused(reason: "no"))
    XCTAssertEqual(place, .new)
  }

  func testTheOldestGoPastTheLimit() {
    var drafts = ChatDrafts()
    for i in 0...ChatDrafts.limit { drafts.set("words \(i)", at: .thread("\(i)")) }
    XCTAssertEqual(drafts.text(at: .thread("0")), "")
    XCTAssertEqual(drafts.text(at: .thread("1")), "words 1")
    XCTAssertEqual(drafts.text(at: .thread("\(ChatDrafts.limit)")), "words \(ChatDrafts.limit)")
  }
}
