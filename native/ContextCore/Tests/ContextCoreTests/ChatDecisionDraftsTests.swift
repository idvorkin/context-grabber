import XCTest

@testable import ContextCore

/// Stories 2015-2018: words typed for one decision are never another's.
final class ChatDecisionDraftsTests: XCTestCase {
  private func typed(_ ask: String, _ words: String) -> ChatDecisionDraft {
    var draft = ChatDecisionDraft(ask: ask)
    draft.otherOpen = true
    draft.otherWords = words
    return draft
  }

  func testAnotherDecisionStartsEmpty() {
    var drafts = ChatDecisionDrafts()
    drafts.keep(typed("a", "Thai, at noon"))
    XCTAssertEqual(drafts.draft(for: "b").otherWords, "")
    XCTAssertFalse(drafts.draft(for: "b").otherOpen)
  }

  func testTheWordsAreThereOnTheWayBack() {
    var drafts = ChatDecisionDrafts()
    drafts.keep(typed("a", "Thai, at noon"))
    drafts.keep(typed("b", "No"))
    XCTAssertEqual(drafts.draft(for: "a").otherWords, "Thai, at noon")
    XCTAssertEqual(drafts.draft(for: "b").otherWords, "No")
  }

  func testWordsBelongOnlyToTheDecisionTheyWereTypedOn() {
    let draft = typed("a", "Thai, at noon")
    XCTAssertTrue(draft.belongs(to: "a"))
    XCTAssertFalse(draft.belongs(to: "b"))
    XCTAssertFalse(ChatDecisionDraft().belongs(to: "a"))
  }

  func testACloseReasonStaysWithItsDecision() {
    var drafts = ChatDecisionDrafts()
    var draft = drafts.draft(for: "a")
    draft.closeReason = "Booked it"
    drafts.keep(draft)
    XCTAssertEqual(drafts.draft(for: "b").closeReason, "")
    XCTAssertEqual(drafts.draft(for: "a").closeReason, "Booked it")
  }

  func testAnAnsweredDecisionKeepsNoWordsAndLeavesTheOthers() {
    var drafts = ChatDecisionDrafts()
    drafts.keep(typed("a", "Thai, at noon"))
    drafts.keep(typed("b", "No"))
    drafts.left("a", snoozed: false)
    drafts.keep(typed("a", "Thai, at noon, late from a card going away"))
    XCTAssertEqual(drafts.draft(for: "a").otherWords, "")
    XCTAssertEqual(drafts.draft(for: "b").otherWords, "No")
  }

  func testADecisionAnsweredElsewhereKeepsNoWords() {
    var drafts = ChatDecisionDrafts()
    drafts.keep(typed("a", "Thai, at noon"))
    drafts.read(open: ["b"])
    XCTAssertEqual(drafts.draft(for: "a").otherWords, "")
  }

  func testASnoozedDecisionsWordsWaitForIt() {
    var drafts = ChatDecisionDrafts()
    drafts.keep(typed("a", "Thai, at noon"))
    drafts.left("a", snoozed: true)
    drafts.read(open: ["b"])
    drafts.read(open: ["a", "b"])
    XCTAssertEqual(drafts.draft(for: "a").otherWords, "Thai, at noon")
  }

  func testADecisionOpenAgainTakesNewWords() {
    var drafts = ChatDecisionDrafts()
    drafts.left("a", snoozed: false)
    drafts.read(open: ["a"])
    drafts.keep(typed("a", "New"))
    XCTAssertEqual(drafts.draft(for: "a").otherWords, "New")
  }
}
