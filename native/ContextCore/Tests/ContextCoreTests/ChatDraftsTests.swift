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
    let waiting = ChatDrafts.place(sent: "m1", target: .waiting)
    drafts.set("and then", at: waiting)
    XCTAssertEqual(drafts.text(at: .new), "", "the next new chat starts empty")
    XCTAssertEqual(drafts.moved(from: waiting, to: .thread("a"), words: "and then"), "and then")
    XCTAssertEqual(drafts.text(at: .thread("a")), "and then")
    XCTAssertEqual(drafts.text(at: waiting), "")
  }

  func testWordsLeftBeforeItLandedAreFoundInTheThread() {
    var drafts = ChatDrafts()
    drafts.set("and then", at: .following(first: "m1"))
    XCTAssertEqual(drafts.take(["m0", "m1"], at: .thread("a")), "and then")
    drafts.set("later words", at: .following(first: "m2"))
    XCTAssertEqual(drafts.take(["m2"], at: .thread("a")), "and then\nlater words", "both are kept")
    XCTAssertEqual(drafts.text(at: .following(first: "m2")), "")
  }

  func testABarGoingToAnotherThreadTakesThatThreadsWords() {
    var drafts = ChatDrafts()
    drafts.set("b's", at: .thread("b"))
    XCTAssertEqual(drafts.moved(from: .thread("a"), to: .thread("b"), words: "a's"), "b's")
    XCTAssertEqual(drafts.text(at: .thread("a")), "a's")
  }

  func testARefusedFirstMessagesWordsStayWithTheNewChat() {
    let place = ChatDrafts.place(sent: "m1", target: .refused(reason: "no"))
    XCTAssertEqual(place, .new)
  }

  private let newAndReturned = "a new thought\nand then"

  func testARefusedFirstMessagesWordsComeBackAfterTheNewChatsOwn() {
    var drafts = ChatDrafts()
    drafts.set("and then", at: .following(first: "m1"))
    drafts.set("a new thought", at: .new)
    XCTAssertEqual(drafts.take([], at: .new, refused: []), "a new thought", "m1 may still land")
    XCTAssertEqual(drafts.take([], at: .new, refused: ["m1"]), newAndReturned)
    XCTAssertEqual(drafts.take([], at: .new, refused: ["m1"]), newAndReturned, "only once")
    XCTAssertEqual(drafts.take(["m1"], at: .thread("a"), refused: ["m1"]), "", "and in no thread")
  }

  func testADeletedFirstMessagesWordsSurviveTypingInANewChatAlreadyUp() {
    var drafts = ChatDrafts()
    drafts.set("and then", at: .following(first: "m1"))
    drafts.giveBack(first: "m1")
    drafts.set("a new thought", at: .new)
    XCTAssertEqual(drafts.take([], at: .new, refused: []), newAndReturned)
  }

  func testReturnedWordsAloneFillTheNewChat() {
    var drafts = ChatDrafts()
    drafts.set("and then", at: .following(first: "m1"))
    drafts.giveBack(first: "m1")
    XCTAssertEqual(drafts.take([], at: .new, refused: []), "and then")
  }

  func testARefusalOnScreenKeepsTheNewChatsOwnWordsToo() {
    var drafts = ChatDrafts()
    drafts.set("a new thought", at: .new)
    drafts.set("and then", at: .following(first: "m1"))
    XCTAssertEqual(drafts.moved(from: .following(first: "m1"), to: .new, words: "and then"), newAndReturned)
    var deleted = ChatDrafts()
    deleted.set("and then", at: .following(first: "m1"))
    deleted.giveBack(first: "m1")
    XCTAssertEqual(deleted.moved(from: .following(first: "m1"), to: .new, words: "and then"), "and then", "not twice")
  }

  func testALandedChatKeepsItsThreadsOwnWordsToo() {
    var drafts = ChatDrafts()
    drafts.set("the thread's", at: .thread("a"))
    drafts.set("and then", at: .following(first: "m1"))
    XCTAssertEqual(
      drafts.moved(from: .following(first: "m1"), to: .thread("a"), words: "and then"), "the thread's\nand then")
  }

  // MARK: Stories 2023, 2024: a recording writes the bar

  func testWordsThatWouldBeAdoptedDuringARecordingComeAfterIt() {
    var drafts = ChatDrafts()
    drafts.set("and then", at: .following(first: "m1"))
    XCTAssertNil(drafts.take(["m1"], at: .thread("a"), recording: true))
    drafts.set("spoken", at: .thread("a"))
    XCTAssertEqual(drafts.take(["m1"], at: .thread("a")), "spoken\nand then")
  }

  func testTheNewChatsOwnWordsAreHeldWhileARecordingMovesThere() {
    for deleted in [false, true] {
      var drafts = ChatDrafts()
      drafts.set("a new thought", at: .new)
      drafts.set("spoken", at: .following(first: "m1"))
      if deleted { drafts.giveBack(first: "m1") }
      XCTAssertEqual(
        drafts.moved(from: .following(first: "m1"), to: .new, words: "spoken", recording: true), "spoken")
      drafts.set("spoken more", at: .new)
      XCTAssertNil(drafts.take([], at: .new, recording: true))
      XCTAssertEqual(drafts.take([], at: .new), "spoken more\na new thought", "deleted: \(deleted)")
    }
  }

  func testReturnedWordsWaitForANewChatsRecordingToEnd() {
    var drafts = ChatDrafts()
    drafts.set("refused one's", at: .following(first: "m1"))
    drafts.set("deleted one's", at: .following(first: "m2"))
    drafts.giveBack(first: "m2")
    XCTAssertNil(drafts.take([], at: .new, refused: ["m1"], recording: true))
    drafts.set("spoken", at: .new)
    XCTAssertEqual(
      drafts.take([], at: .new, refused: ["m1"]), "spoken\nrefused one's\ndeleted one's")
  }

  func testAThreadsOwnWordsAreHeldWhenARecordingLandsThere() throws {
    var drafts = ChatDrafts()
    drafts.set("the thread's", at: .thread("a"))
    drafts.set("spoken", at: .following(first: "m1"))
    _ = drafts.moved(from: .following(first: "m1"), to: .thread("a"), words: "spoken", recording: true)
    drafts.set("spoken more", at: .thread("a"))
    var back = try JSONDecoder().decode(ChatDrafts.self, from: JSONEncoder().encode(drafts))
    XCTAssertEqual(back.take([], at: .thread("b")), "", "no other chat gets them")
    XCTAssertEqual(back.take([], at: .thread("a")), "spoken more\nthe thread's", "after a relaunch too")
  }

  func testABarThatReappearsWhileRecordingTakesNothingYet() {
    var drafts = ChatDrafts()
    drafts.set("spoken", at: .thread("a"))
    drafts.set("and then", at: .following(first: "m1"))
    let before = drafts
    XCTAssertNil(drafts.take(["m1"], at: .thread("a"), recording: true))
    XCTAssertEqual(drafts, before)
  }

  func testARecordingStartsFromTheWordsNotYetShown() {
    var drafts = ChatDrafts()
    drafts.set("in the bar", at: .thread("a"))
    drafts.set("and then", at: .following(first: "m1"))
    XCTAssertEqual(drafts.take(["m1"], at: .thread("a")), "in the bar\nand then")
    XCTAssertEqual(drafts.text(at: .following(first: "m1")), "")
  }
}

extension ChatDrafts {
  fileprivate mutating func take(
    _ firstMessages: Set<String>, at place: Place, refused: Set<String> = [], recording: Bool = false
  ) -> String? {
    take(at: place, firstMessages: firstMessages, refused: refused, recording: recording)
  }

  fileprivate mutating func moved(from old: Place, to new: Place, words: String) -> String {
    moved(from: old, to: new, words: words, recording: false)
  }
}
