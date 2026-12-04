import Observation
import XCTest

@testable import ContextCore

/// Stories 2015-2018: words typed for one decision are never another's.
final class ChatDecisionDraftsTests: XCTestCase {
  private var drafts = ChatDecisionDrafts()

  override func setUp() { drafts = ChatDecisionDrafts() }

  private func type(_ ask: String, _ words: String) {
    let draft = drafts.draft(for: ask)
    draft.otherOpen = true
    draft.otherWords = words
  }

  private func words(_ ask: String) -> String { drafts.draft(for: ask).otherWords }

  func testAnotherDecisionStartsEmpty() {
    type("a", "Thai, at noon")
    XCTAssertEqual(words("b"), "")
    XCTAssertFalse(drafts.draft(for: "b").otherOpen)
  }

  func testTheWordsAreThereOnTheWayBack() {
    type("a", "Thai, at noon")
    type("b", "No")
    XCTAssertEqual(words("a"), "Thai, at noon")
    XCTAssertEqual(words("b"), "No")
  }

  func testTwoCardsOfOneDecisionNeverOverwriteNewerWords() {
    let alertCard = drafts.draft(for: "a")
    let threadCard = drafts.draft(for: "a")
    threadCard.otherWords = "Thai, at noon"
    alertCard.otherWords += ", or ramen"
    XCTAssertEqual(words("a"), "Thai, at noon, or ramen")
    XCTAssertEqual(threadCard.otherWords, "Thai, at noon, or ramen")
  }

  func testTypingOnOneDecisionTellsOnlyItsOwnCards() {
    let a = drafts.draft(for: "a")
    let b = drafts.draft(for: "b")
    let redrawn = Redrawn()
    withObservationTracking({ _ = a.otherWords }, onChange: { redrawn.cards.append("a") })
    withObservationTracking({ _ = b.otherWords }, onChange: { redrawn.cards.append("b") })
    a.otherWords = "Thai"
    XCTAssertEqual(redrawn.cards, ["a"])
  }

  func testWordsBelongOnlyToTheDecisionTheyWereTypedOn() {
    type("a", "Thai, at noon")
    XCTAssertTrue(drafts.draft(for: "a").belongs(to: "a"))
    XCTAssertFalse(drafts.draft(for: "a").belongs(to: "b"))
  }

  func testACloseReasonStaysWithItsDecision() {
    drafts.draft(for: "a").closeReason = "Booked it"
    XCTAssertEqual(drafts.draft(for: "b").closeReason, "")
    XCTAssertEqual(drafts.draft(for: "a").closeReason, "Booked it")
  }

  func testAFinishedDecisionKeepsNoWordsAndLeavesTheOthers() {
    let verbs: [ChatDecisions.Verb] = [.ownWords("Thai"), .close(reason: "Booked it"), .abandon(reason: nil)]
    for (n, verb) in verbs.enumerated() {
      let ask = "a\(n)"
      type(ask, "Thai, at noon")
      type("b", "No")
      let onItsWayOut = drafts.draft(for: ask)
      drafts.ran(verb, on: ask, .done(snoozedUntil: nil))
      onItsWayOut.otherWords = "late from a card going away"
      type(ask, "late from a card drawn again")
      XCTAssertEqual(words(ask), "")
      XCTAssertEqual(words("b"), "No")
    }
  }

  func testAnAlreadyAnsweredReplyToAnyVerbClearsTheWords() {
    let verbs: [ChatDecisions.Verb] = [
      .ownWords("Thai"), .close(reason: "Booked it"), .abandon(reason: nil), .snooze(.later),
    ]
    for (n, verb) in verbs.enumerated() {
      let ask = "a\(n)"
      type(ask, "Thai, at noon")
      drafts.ran(verb, on: ask, .alreadyAnswered)
      XCTAssertEqual(words(ask), "")
    }
  }

  func testAVerbThatDidNotGoThroughKeepsTheWords() {
    type("a", "Thai, at noon")
    drafts.ran(.ownWords("Thai, at noon"), on: "a", .refused("HTTP 502"))
    drafts.ran(.ownWords("Thai, at noon"), on: "a", .changed(nil))
    XCTAssertEqual(words("a"), "Thai, at noon")
  }

  func testADecisionMissingFromTheOpenListKeepsItsWords() {
    type("a", "Thai, at noon")
    drafts.read(open: ["b"])
    drafts.read(open: ["a", "b"])
    XCTAssertEqual(words("a"), "Thai, at noon")
  }

  func testASnoozeClearsNothingWheneverItsReplyLands() {
    type("a", "Thai, at noon")
    drafts.read(open: ["b"])
    drafts.ran(.snooze(.later), on: "a", .done(snoozedUntil: "2026-12-04T09:00:00Z"))
    drafts.read(open: ["a", "b"])
    XCTAssertEqual(words("a"), "Thai, at noon")
  }

  func testADecisionOpenAgainTakesNewWords() {
    type("a", "Old")
    drafts.ran(.ownWords("Old"), on: "a", .done(snoozedUntil: nil))
    drafts.read(open: ["a"])
    XCTAssertEqual(words("a"), "")
    type("a", "New")
    XCTAssertEqual(words("a"), "New")
  }
}

private final class Redrawn: @unchecked Sendable {
  var cards: [String] = []
}

final class ChatDecisionTapGuardTests: XCTestCase {
  private let shown = ContinuousClock.now

  func testATapRightAfterTheDecisionAppearsIsIgnored() {
    XCTAssertFalse(ChatDecisionTapGuard.accepts(shownAt: shown, now: shown))
    XCTAssertFalse(ChatDecisionTapGuard.accepts(shownAt: shown, now: shown + .nanoseconds(599_999_999)))
  }

  func testATapAMomentLaterWorks() {
    XCTAssertTrue(ChatDecisionTapGuard.accepts(shownAt: shown, now: shown + .milliseconds(600)))
    XCTAssertTrue(ChatDecisionTapGuard.accepts(shownAt: shown, now: shown + .seconds(5)))
  }

  func testTheSimulatorCanStretchOrDisableTheWindow() throws {
    for invalid in [nil, "", "bad", "-1", "0.59", "nan", "inf"] {
      XCTAssertNil(ChatDecisionTapGuard.simulatorWindow(invalid))
    }
    XCTAssertEqual(ChatDecisionTapGuard.simulatorWindow("0.6"), 0.6)
    let off = try XCTUnwrap(ChatDecisionTapGuard.simulatorWindow("0"))
    XCTAssertTrue(ChatDecisionTapGuard.accepts(shownAt: shown, now: shown, window: off))
    let stretched = try XCTUnwrap(ChatDecisionTapGuard.simulatorWindow("3"))
    XCTAssertFalse(ChatDecisionTapGuard.accepts(shownAt: shown, now: shown + .seconds(2), window: stretched))
    XCTAssertTrue(ChatDecisionTapGuard.accepts(shownAt: shown, now: shown + .seconds(3), window: stretched))
  }

  func testTheSameDecisionAppearingAgainStartsNoWindow() {
    var places = ChatDecisionTapGuard.Places()
    places.appeared("a", in: "alert", at: shown)
    let back = shown + .seconds(5)
    places.appeared("a", in: "alert", at: back)
    XCTAssertTrue(places.accepts("a", in: "alert", at: back))
  }

  func testAnotherDecisionInThePlaceStartsAWindow() {
    var places = ChatDecisionTapGuard.Places()
    places.appeared("a", in: "alert", at: shown)
    let swap = shown + .seconds(5)
    places.appeared("b", in: "alert", at: swap)
    XCTAssertFalse(places.accepts("b", in: "alert", at: swap + .milliseconds(300)))
    XCTAssertTrue(places.accepts("b", in: "alert", at: swap + .milliseconds(600)))
    XCTAssertFalse(places.accepts("a", in: "alert", at: swap + .seconds(5)), "a tap for the decision that left")
  }

  func testANewPlaceStartsAWindowForADecisionShownElsewhere() {
    var places = ChatDecisionTapGuard.Places()
    places.appeared("a", in: "alert", at: shown)
    let opened = shown + .seconds(5)
    places.appeared("a", in: "thread", at: opened)
    XCTAssertFalse(places.accepts("a", in: "thread", at: opened + .milliseconds(300)))
    XCTAssertTrue(places.accepts("a", in: "alert", at: opened))
  }
}
