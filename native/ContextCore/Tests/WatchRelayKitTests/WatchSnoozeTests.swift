// Bead context-grabber-utv3, stories 2041–2043: a decision snoozed from the wrist. The oracle is the spec's *Snoozing a
// decision*: the phone's own three snoozes in its words, the phone's own snooze call, the phone's line for when it
// wakes; out of reach "not sent" and nothing queued; a snooze that may have gone read again, never resent.

import ChatWireKit
import XCTest

@testable import WatchRelayKit

private actor Calls {
  var log: [WatchPath] = []
  func add(_ p: WatchPath) { log.append(p) }
}

private struct Fake: WatchTransport {
  let path: WatchPath
  let reply: WatchReply
  let calls: Calls
  func send(_ request: WatchRequest) async -> WatchReply {
    await calls.add(path)
    return reply
  }
}

final class WatchSnoozeTests: XCTestCase {
  private let option = WatchOption(key: "a", label: "Ship it", mark: nil)
  private var ask: WatchAsk { WatchAsk(id: "x", title: "Ship?", context: "", options: [option], updatedAt: "v1") }
  private let utc = TimeZone(identifier: "UTC")!

  private func routed(_ reply: WatchReply) -> WatchRouted {
    var misses: [WatchPath: WatchUnavailable] = [:]
    if case .unavailable(let why) = reply { misses[.relay] = why }
    return WatchRouted(reply: reply, path: .relay, tried: [.relay], misses: misses)
  }

  private func opened() -> WatchAskBook {
    var book = WatchAskBook()
    book.landList(book.startList(), routed(.asks([ask])))
    book.visit("x")
    return book
  }

  // MARK: Story 2041: the phone's three snoozes

  func testTheWristOffersThePhonesSnoozesInItsOrderAndWords() {
    XCTAssertEqual(WatchSnooze.choices.map(\.key), ChatDecisions.Snooze.allCases.map(\.rawValue))
    XCTAssertEqual(WatchSnooze.choices.map(\.label), ["Later today", "Tomorrow morning", "Next week"])
  }

  func testTheSnoozeTheWatchSendsCarriesTheAskAndThePhonesPreset() throws {
    let request = WatchRequest.snooze(ask: "igor2-88g.2001", preset: "next_week")
    let sent = try WatchRelay.request(from: try WatchRelay.message(request))
    XCTAssertEqual(sent, request)
    XCTAssertEqual(sent.kind, "snooze")
    XCTAssertEqual(sent.tappedAsk, "igor2-88g.2001")
    XCTAssertNotNil(ChatDecisions.Snooze(rawValue: "next_week"), "the phone knows every preset the wrist sends")
  }

  func testTheSnoozeLinesTheWatchSaysItsOwnWords() throws {
    let reply = WatchReply.answered(ask: "x", .snoozed("Snoozed until Mon 9:00 AM"))
    XCTAssertEqual(try WatchRelay.reply(from: try WatchRelay.message(reply)), reply)
  }

  func testATakenSnoozeSaysWhenItWakesAsThePhoneDoes() {
    let reply = WatchSnooze.reply(
      ask: "x", preset: .tomorrow, outcome: .done(snoozedUntil: "2026-12-07T09:00:00Z"), post: .settled, timeZone: utc)
    XCTAssertEqual(reply, .answered(ask: "x", .snoozed("Snoozed until Mon 9:00 AM")))
    XCTAssertEqual(
      WatchSnooze.reply(ask: "x", preset: .later, outcome: .done(snoozedUntil: nil), post: .settled),
      .answered(ask: "x", .snoozed("Snoozed")))
  }

  func testASnoozedAskLeavesTheListAndItsScreenSaysUntilWhen() {
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    XCTAssertFalse(book.landSnooze("x", routed(.answered(ask: "x", .snoozed("Snoozed until Mon 9:00 AM")))))
    XCTAssertTrue(book.screen("x").finished)
    XCTAssertEqual(book.screen("x").snoozed, "Snoozed until Mon 9:00 AM")
    XCTAssertNil(book.screen("x").problem)
    XCTAssertEqual(book.asks, [])
  }

  func testASnoozeAndAnAnswerNeverGoTogether() {
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    XCTAssertFalse(book.startAnswer("x"), "the snooze on its way holds the options")
  }

  func testAnAskReadOpenAgainForgetsItsSnoozeLine() {
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    _ = book.landSnooze("x", routed(.answered(ask: "x", .snoozed("Snoozed until Mon 9:00 AM"))))
    book.landRead("x", book.startRead("x"), routed(.ask(id: "x", .open(ask))))
    XCTAssertFalse(book.screen("x").finished)
    XCTAssertNil(book.screen("x").snoozed)
  }

  // MARK: Story 2042: out of reach, not sent

  func testWithTheIPhoneAwayTheSnoozeSaysNotSentAndTheAskStays() {
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    XCTAssertFalse(book.landSnooze("x", routed(.unavailable(.notSent))))
    XCTAssertEqual(book.screen("x").problem, "Can't reach your iPhone — not sent")
    XCTAssertFalse(book.screen("x").finished)
    XCTAssertEqual(book.asks, [ask])
    XCTAssertTrue(book.startAnswer("x"), "Igor can tap again")
  }

  func testAnIPhoneOffTheCockpitSaysSoAndNotSent() {
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    _ = book.landSnooze("x", routed(.unavailable(.phoneOffCockpit)))
    XCTAssertEqual(book.screen("x").problem, "Can't reach the Cockpit — not sent")
  }

  func testAPostThatNeverLeftThePhoneIsThePhoneOffTheCockpit() {
    XCTAssertEqual(
      WatchSnooze.reply(ask: "x", preset: .later, outcome: .refused("offline"), post: .notSent),
      .unavailable(.phoneOffCockpit))
  }

  func testARefusedSnoozeSaysWhyAndTheAskStays() {
    XCTAssertEqual(
      WatchSnooze.reply(ask: "x", preset: .later, outcome: .refused("HTTP 400"), post: .settled),
      .answered(ask: "x", .refused("HTTP 400")))
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    _ = book.landSnooze("x", routed(.answered(ask: "x", .refused("HTTP 400"))))
    XCTAssertEqual(book.screen("x").problem, "HTTP 400")
    XCTAssertEqual(book.asks, [ask])
  }

  func testASnoozeOnAnAskAlreadyGoneSaysSoAndItLeaves() {
    XCTAssertEqual(
      WatchSnooze.reply(ask: "x", preset: .later, outcome: .alreadyAnswered, post: .settled),
      .answered(ask: "x", .alreadyAnswered))
    var book = opened()
    XCTAssertTrue(book.startAnswer("x"))
    _ = book.landSnooze("x", routed(.answered(ask: "x", .alreadyAnswered)))
    XCTAssertEqual(book.screen("x").note, WatchAnswer.alreadyAnsweredLine)
    XCTAssertEqual(book.asks, [])
  }

  // MARK: Story 2043: unconfirmed, read again, never resent

  func testAPostThatMayHaveLandedIsUnconfirmed() {
    XCTAssertEqual(
      WatchSnooze.reply(ask: "x", preset: .later, outcome: .refused("timed out"), post: .unsettled),
      .answered(ask: "x", .unconfirmed))
  }

  func testAnUnconfirmedSnoozeIsReadAgainAndNeverSaysNotSent() {
    for reply in [WatchReply.answered(ask: "x", .unconfirmed), .unavailable(.noReply)] {
      var book = opened()
      XCTAssertTrue(book.startAnswer("x"))
      XCTAssertTrue(book.landSnooze("x", routed(reply)), "read again")
      XCTAssertEqual(book.screen("x").note, WatchSnooze.unconfirmedLine)
      XCTAssertNil(book.screen("x").problem)
    }
  }

  func testASnoozeWithNoCertainReplyIsUnconfirmedAndNeverGoesTheOtherWay() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: .answered(ask: "x", .snoozed("Snoozed")), calls: calls),
      direct: Fake(path: .direct, reply: .unavailable(.noReply), calls: calls))
    let routed = await route.answer(.snooze(ask: "x", preset: "later"), lastRead: .direct)
    XCTAssertEqual(routed.reply, .answered(ask: "x", .unconfirmed))
    let made = await calls.log
    XCTAssertEqual(made, [.direct])
  }

  func testReadsAndRepliesAreNoTap() {
    XCTAssertNil(WatchRequest.asks.tappedAsk)
    XCTAssertNil(WatchRequest.reply(thread: "t", id: "1", text: "hi").tappedAsk)
    XCTAssertEqual(WatchRequest.answer(ask: "x", option: "a", updatedAt: "v1").tappedAsk, "x")
  }
}
