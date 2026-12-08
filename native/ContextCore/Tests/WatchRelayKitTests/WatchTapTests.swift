// Bead context-grabber-85wi: an answer and a snooze share one outcome mapper and one landing. The oracle is the spec's
// *Decisions* and *Snoozing a decision* (stories 1741, 2042, 2043): a refusal after a post that may have landed is
// unconfirmed and read again, one that never left is not sent, a refusal the Cockpit settled is its reason; the two taps
// differ only in what a taken one shows and in the unconfirmed line's word.

import ChatWireKit
import XCTest

@testable import WatchRelayKit

final class WatchTapTests: XCTestCase {
  private let option = WatchOption(key: "a", label: "Ship it", mark: nil)
  private var ask: WatchAsk { WatchAsk(id: "x", title: "Ship?", context: "", options: [option], updatedAt: "v1") }

  private func routed(_ reply: WatchReply) -> WatchRouted {
    var misses: [WatchPath: WatchUnavailable] = [:]
    if case .unavailable(let why) = reply { misses[.relay] = why }
    return WatchRouted(reply: reply, path: .relay, tried: [.relay], misses: misses)
  }

  private func opened() -> WatchAskBook {
    var book = WatchAskBook()
    book.landList(book.startList(), routed(.asks([ask])))
    book.visit("x")
    XCTAssertTrue(book.startAnswer("x"))
    return book
  }

  func testARefusalSaysWhatThePostCameToForBothTaps() {
    let expected: [(WatchTapPost, WatchReply)] = [
      (.unsettled, .answered(ask: "x", .unconfirmed)),
      (.notSent, .unavailable(.phoneOffCockpit)),
      (.settled, .answered(ask: "x", .refused("HTTP 400"))),
      (.unused, .answered(ask: "x", .refused("HTTP 400"))),
    ]
    for (post, reply) in expected {
      XCTAssertEqual(
        WatchTap.reply(ask: "x", outcome: .refused("HTTP 400"), post: post) { _ in .done }, reply, "\(post)")
      XCTAssertEqual(
        WatchSnooze.reply(ask: "x", preset: .later, outcome: .refused("HTTP 400"), post: post), reply, "\(post)")
    }
  }

  func testAnAnswerAndASnoozeSayTheSameForEverythingButATakenTap() {
    let outcomes: [ChatDecisions.Outcome] = [.alreadyAnswered, .changed(nil), .refused("timed out")]
    for outcome in outcomes {
      for post in [WatchTapPost.unused, .notSent, .unsettled, .settled] {
        XCTAssertEqual(
          WatchTap.reply(ask: "x", outcome: outcome, post: post) { _ in .done },
          WatchSnooze.reply(ask: "x", preset: .tomorrow, outcome: outcome, post: post), "\(outcome) \(post)")
      }
    }
    XCTAssertEqual(
      WatchTap.reply(ask: "x", outcome: .done(snoozedUntil: nil), post: .settled) { _ in .done },
      .answered(ask: "x", .done))
  }

  func testBothTapsLandTheSameWayButForTheirOwnWords() {
    let replies: [WatchReply] = [
      .answered(ask: "x", .alreadyAnswered), .answered(ask: "x", .changed(nil)), .answered(ask: "x", .refused("no")),
      .answered(ask: "x", .unconfirmed), .failed(reason: "broke"), .unavailable(.phoneOffCockpit),
      .unavailable(.noReply),
    ]
    for reply in replies {
      var answered = opened()
      var snoozed = opened()
      let readAnswer = answered.landAnswer("x", with: option, routed(reply))
      let readSnooze = snoozed.landSnooze("x", routed(reply))
      XCTAssertEqual(readAnswer, readSnooze, "\(reply)")
      var answerScreen = answered.screen("x")
      var snoozeScreen = snoozed.screen("x")
      if answerScreen.note == WatchAnswer.unconfirmedLine {
        XCTAssertEqual(snoozeScreen.note, WatchSnooze.unconfirmedLine, "\(reply)")
        XCTAssertTrue(readAnswer, "nothing certain came back, so the ask is read again: \(reply)")
        answerScreen.note = nil
        snoozeScreen.note = nil
      }
      XCTAssertEqual(answerScreen, snoozeScreen, "\(reply)")
      XCTAssertEqual(answered.asks, snoozed.asks, "\(reply)")
    }
  }

  func testATakenTapShowsItsOwnLine() {
    var answered = opened()
    var snoozed = opened()
    XCTAssertFalse(answered.landAnswer("x", with: option, routed(.answered(ask: "x", .done))))
    XCTAssertFalse(snoozed.landSnooze("x", routed(.answered(ask: "x", .snoozed("Snoozed until Mon 9:00 AM")))))
    XCTAssertEqual(answered.screen("x").recorded, "Ship it")
    XCTAssertEqual(snoozed.screen("x").snoozed, "Snoozed until Mon 9:00 AM")
    XCTAssertTrue(answered.screen("x").finished && snoozed.screen("x").finished)
    XCTAssertTrue(answered.asks.isEmpty && snoozed.asks.isEmpty)
  }
}
