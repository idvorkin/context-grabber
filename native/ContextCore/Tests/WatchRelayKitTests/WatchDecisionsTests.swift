// #1599, stories 1720, 1722, 1729–1734, 1736, 1741: decisions on the wrist. The oracle is the spec's *Decisions* (the
// recommended option first and marked, a different default marked in place) and the plan's answer rule (start where
// the last read came from, fall back only when not sent, unconfirmed rather than resent).

import ChatWireKit
import WatchRelayKit
import XCTest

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

final class WatchDecisionsTests: XCTestCase {
  private func ask(_ json: String) throws -> ChatAsk {
    try JSONDecoder().decode(ChatAsk.self, from: Data(json.utf8))
  }

  func testTheRecommendedOptionComesFirstAndADifferentDefaultIsMarkedInPlace() throws {
    let read = try ask(
      """
      {"id":"igor2-1","title":"Ship it?","context":"Why","updated_at":"v1","recommendation_key":"c","default":"b",
       "options":[{"key":"a","label":"Wait"},{"key":"b","label":"Later"},{"key":"c","label":"Ship"}]}
      """)
    let shown = WatchAsk(read)
    XCTAssertEqual(shown.options.map(\.key), ["c", "a", "b"])
    XCTAssertEqual(shown.options.map(\.mark), ["Recommended", nil, "Default"])
    XCTAssertEqual(shown.updatedAt, "v1")
  }

  func testWithNoRecommendationTheOrderIsLarrysAndTheDefaultIsMarked() throws {
    let shown = WatchAsk(
      try ask(
        #"{"id":"x","default":"b","options":[{"key":"a","label":"A"},{"key":"b","label":"B"}]}"#))
    XCTAssertEqual(shown.options.map(\.key), ["a", "b"])
    XCTAssertEqual(shown.options.map(\.mark), [nil, "Default"])
  }

  func testAnOwnWordsOptionIsLeftToTheIPhone() throws {
    let shown = WatchAsk(
      try ask(#"{"id":"x","options":[{"key":"a","label":"Yes"},{"key":"other","label":"Something else"}]}"#))
    XCTAssertEqual(shown.options.map(\.key), ["a"])
    XCTAssertTrue(shown.hasOwnAnswer)
  }

  func testLongContextIsShortened() throws {
    let long = String(repeating: "word ", count: 200)
    let shown = WatchAsk(try ask(#"{"id":"x","context":"\#(long)","options":[]}"#))
    XCTAssertLessThanOrEqual(shown.context.count, WatchAsk.contextLimit + 1)
    XCTAssertTrue(shown.context.hasSuffix("…"))
  }

  func testAnAlertsAskIdIsReadAndAnOddOneRefused() {
    XCTAssertEqual(WatchAskLink.askID(from: ["ask_id": " igor2-88g.1988 "]), "igor2-88g.1988")
    XCTAssertNil(WatchAskLink.askID(from: ["ask_id": "../etc"]))
    XCTAssertNil(WatchAskLink.askID(from: ["thread": "t"]))
  }

  func testTheDecisionRequestsAndRepliesRoundTrip() throws {
    let shown = WatchAsk(id: "x", title: "T", context: "", options: [WatchOption(key: "a", label: "A", mark: nil)])
    for request in [WatchRequest.asks, .ask(id: "x"), .answer(ask: "x", option: "a", updatedAt: "v1")] {
      XCTAssertEqual(try WatchRelay.request(from: WatchRelay.message(request)), request)
    }
    for reply in [
      WatchReply.asks([shown]), .ask(id: "x", .open(shown)), .ask(id: "x", .finished(recorded: "A")),
      .answered(ask: "x", .done), .answered(ask: "x", .changed(shown)), .answered(ask: "x", .refused("no")),
    ] {
      XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(reply)), reply)
    }
  }

  // MARK: the answer rule

  private let answer = WatchRequest.answer(ask: "x", option: "a", updatedAt: "v1")
  private let done = WatchReply.answered(ask: "x", .done)

  func testAnAnswerStartsWhereTheLastReadCameFrom() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: done, calls: calls), direct: Fake(path: .direct, reply: done, calls: calls))
    let viaRelay = await route.answer(answer, lastRead: .relay)
    XCTAssertEqual(viaRelay.path, .relay)
    let viaDirect = await route.answer(answer, lastRead: nil)
    XCTAssertEqual(viaDirect.path, .direct, "direct before any read has landed")
  }

  func testAnAnswerNotSentTriesTheOtherWay() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: done, calls: calls),
      direct: Fake(path: .direct, reply: .unavailable(.notSent), calls: calls))
    let routed = await route.answer(answer, lastRead: .direct)
    XCTAssertEqual(routed.reply, done)
    XCTAssertEqual(routed.tried, [.direct, .relay])
  }

  func testAnAnswerWithNoCertainReplyIsUnconfirmedAndNeverResent() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: done, calls: calls),
      direct: Fake(path: .direct, reply: .unavailable(.noReply), calls: calls))
    let routed = await route.answer(answer, lastRead: .direct)
    XCTAssertEqual(routed.reply, .answered(ask: "x", .unconfirmed))
    let made = await calls.log
    XCTAssertEqual(made, [.direct])
  }

  func testAnIPhoneOffTheCockpitDoesNotSendTheAnswerAnotherWay() async {
    let calls = Calls()
    let off = WatchReply.unavailable(.phoneOffCockpit)
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: off, calls: calls), direct: Fake(path: .direct, reply: done, calls: calls))
    let routed = await route.answer(answer, lastRead: .relay)
    XCTAssertEqual(routed.reply, off)
    XCTAssertEqual(routed.line, "Can't reach the Cockpit")
    let made = await calls.log
    XCTAssertEqual(made, [.relay])
  }

  func testWithNoWayTheAnswerSaysItCouldntSend() async {
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: .unavailable(.notSent), calls: Calls()), direct: nil)
    let routed = await route.answer(answer, lastRead: .relay)
    XCTAssertEqual(routed.line, "Can't reach your iPhone")
  }
}
