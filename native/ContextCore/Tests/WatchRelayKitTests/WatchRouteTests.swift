// #1599, stories 1721 and 1737: the watch picks a way to the Cockpit and falls back on its own. The oracle is the spec's
// *Falling back* rule for reads and the three reachability lines in story 1738.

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

final class WatchRouteTests: XCTestCase {
  private let list = WatchReply.threads([])

  func testWithNoDirectEndpointOnlyTheRelayIsUsed() async {
    let calls = Calls()
    let routed = await WatchRoute(relay: Fake(path: .relay, reply: list, calls: calls), direct: nil).send(.threads)
    XCTAssertEqual(routed.reply, list)
    XCTAssertEqual(routed.path, .relay)
    let made = await calls.log
    XCTAssertEqual(made, [.relay])
  }

  func testADirectEndpointThatAnswersIsUsedAndTheRelayIsNotAsked() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: list, calls: calls), direct: Fake(path: .direct, reply: list, calls: calls))
    let routed = await route.send(.threads)
    XCTAssertEqual(routed.path, .direct)
    let made = await calls.log
    XCTAssertEqual(made, [.direct])
  }

  func testADirectEndpointThatCantBeReachedFallsBackToTheRelay() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: list, calls: calls),
      direct: Fake(path: .direct, reply: .unavailable(.noReply), calls: calls))
    let routed = await route.send(.threads)
    XCTAssertEqual(routed.reply, list)
    XCTAssertEqual(routed.path, .relay)
    XCTAssertEqual(routed.tried, [.direct, .relay])
  }

  func testWithTheIPhoneAwayADirectEndpointStillServes() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: .unavailable(.notSent), calls: calls),
      direct: Fake(path: .direct, reply: list, calls: calls))
    let routed = await route.send(.threads)
    XCTAssertEqual(routed.reply, list)
    XCTAssertEqual(routed.path, .direct)
  }

  func testAnAnswerFromTheFarEndIsFinalEvenWhenItIsANo() async {
    let calls = Calls()
    let no = WatchReply.failed(reason: "Already answered")
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: list, calls: calls), direct: Fake(path: .direct, reply: no, calls: calls))
    let routed = await route.send(.threads)
    XCTAssertEqual(routed.reply, no)
    XCTAssertEqual(routed.path, .direct)
    let made = await calls.log
    XCTAssertEqual(made, [.direct])
  }

  func testWhenNeitherWayCanBeReachedTheLastWayTriedAndItsReasonAreReported() async {
    let calls = Calls()
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: .unavailable(.notSent), calls: calls),
      direct: Fake(path: .direct, reply: .unavailable(.noReply), calls: calls))
    let routed = await route.send(.threads)
    XCTAssertEqual(routed.reply, .unavailable(.notSent))
    XCTAssertEqual(routed.path, .relay)
    XCTAssertEqual(routed.tried, [.direct, .relay])
    XCTAssertEqual(routed.line, "Can't reach the Cockpit or your iPhone")
  }

  func testWithNoDirectEndpointAndNoIPhoneTheLineNamesTheIPhone() async {
    let route = WatchRoute(
      relay: Fake(path: .relay, reply: .unavailable(.notSent), calls: Calls()),
      direct: nil)
    let routed = await route.send(.threads)
    XCTAssertEqual(routed.line, "Can't reach your iPhone")
  }

  func testAnIPhoneThatCantReachTheCockpitIsNamedAsSuch() async {
    let calls = Calls()
    let relay = Fake(path: .relay, reply: .unavailable(.phoneOffCockpit), calls: calls)
    let direct = Fake(path: .direct, reply: .unavailable(.noReply), calls: calls)
    for transport in [nil, direct] {
      let routed = await WatchRoute(relay: relay, direct: transport).send(.threads)
      XCTAssertEqual(routed.line, "Can't reach the Cockpit")
    }
  }

  func testAWayThatAnsweredLeavesNoLine() async {
    let routed = await WatchRoute(relay: Fake(path: .relay, reply: list, calls: Calls()), direct: nil).send(.threads)
    XCTAssertNil(routed.line)
  }
}
