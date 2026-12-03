// Stories 2027–2030: the oracle is the spec's *A thread*: replies are read in order, by their ends on screen; one unseen,
// or too old for the list, keeps itself and every later one unread. Stamps go back exactly as the Cockpit sent them.

import ChatWireKit
import WatchRelayKit
import XCTest

final class WatchSeenTests: XCTestCase {
  private func ts(_ n: Int) -> String { "2026-12-02T10:\(String(format: "%02d", n)):00.123456Z" }

  private func message(_ n: Int, who: String = "larry", text: String = "hi", ts stamp: String? = nil) -> ChatMessage {
    ChatMessage(id: "m\(n)", ts: stamp ?? ts(n), who: who, text: text)
  }

  private func rows(_ messages: [ChatMessage], seen: String?) -> [WatchMessage] {
    WatchRelay.lastMessages(messages, seen: seen)
  }

  func testTheMarkIsTheNewestReplyWhoseEndAndEveryEarlierUnreadEndWereSeen() {
    let list = rows([message(1), message(2), message(3, who: "igor"), message(4)], seen: ts(1))
    XCTAssertEqual(list.map(\.unread), [false, true, false, true])
    XCTAssertNil(WatchSeen.upTo(list, ended: ["m4"]), "the older unread reply's end wasn't seen")
    XCTAssertEqual(WatchSeen.upTo(list, ended: ["m2"]), ts(2))
    XCTAssertEqual(WatchSeen.upTo(list, ended: ["m2", "m4"]), ts(4))
    XCTAssertNil(WatchSeen.upTo(list, ended: ["m1"]), "a reply already read marks nothing")
  }

  func testAnUnreadReplyTooOldForTheListMarksNothing() {
    let list = rows((1...12).map { message($0) }, seen: ts(1))
    XCTAssertNil(WatchSeen.upTo(list, ended: Set(list.map(\.id))))
    let fits = rows((1...12).map { message($0) }, seen: ts(2))
    XCTAssertEqual(WatchSeen.upTo(fits, ended: Set(fits.map(\.id))), ts(12))
  }

  func testACockpitThatDoesntSayMarksNothing() {
    XCTAssertNil(WatchSeen.mark(in: Data(#"{"messages":[]}"#.utf8)))
    XCTAssertEqual(WatchSeen.mark(in: Data(#"{"seen":""}"#.utf8)), "")
    let list = rows([message(1)], seen: nil)
    XCTAssertNil(WatchSeen.upTo(list, ended: ["m1"]))
  }

  func testNothingReadYetMakesEveryReplyUnread() {
    XCTAssertEqual(WatchSeen.upTo(rows([message(1), message(2)], seen: ""), ended: ["m1", "m2"]), ts(2))
  }

  func testTwoRepliesInTheSameMillisecondAreToldApart() {
    let a = "2026-12-02T10:01:00.123400Z"
    let b = "2026-12-02T10:01:00.123900Z"
    let list = rows([message(1, ts: a), message(2, ts: b)], seen: a)
    XCTAssertEqual(list.map(\.unread), [false, true])
  }

  func testAnUnreadableStampIsUnreadAndStopsTheMarkBeforeIt() {
    let list = rows([message(1, ts: ""), message(2)], seen: ts(0))
    XCTAssertEqual(list.map(\.unread), [true, true])
    XCTAssertNil(WatchSeen.upTo(list, ended: ["m1", "m2"]))
  }

  func testACutReplySaysSo() {
    let long = rows([message(1, text: String(repeating: "word ", count: 200)), message(2)], seen: "")
    XCTAssertEqual(long.map(\.cut), [true, nil])
  }

  func testAMarkGoesOnceAndAFailedOneAgain() {
    let list = rows([message(1), message(2)], seen: "")
    var reading = WatchReading()
    XCTAssertNil(reading.next(list))
    reading.sawEnd(of: "m1")
    XCTAssertEqual(reading.next(list), ts(1))
    XCTAssertNil(reading.next(list), "one at a time")
    reading.sent(ts(1), ok: false)
    XCTAssertEqual(reading.next(list), ts(1))
    reading.sent(ts(1), ok: true)
    XCTAssertNil(reading.next(list))
    reading.sawEnd(of: "m2")
    XCTAssertEqual(reading.next(list), ts(2))
  }

  func testTheRequestAndAnswerSurviveTheTrip() throws {
    let asked = WatchRequest.seen(thread: "a", upTo: ts(1))
    XCTAssertEqual(try WatchRelay.request(from: WatchRelay.message(asked)), asked)
    let answer = WatchReply.seen(thread: "a", upTo: ts(1))
    XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(answer)), answer)
  }

  func testAMessageKeptBeforeReadMarksStillDecodes() throws {
    let old = #"{"id":"m1","speaker":"Larry","fromIgor":false,"text":"hi"}"#
    let row = try JSONDecoder().decode(WatchMessage.self, from: Data(old.utf8))
    XCTAssertNil(WatchSeen.upTo([row], ended: ["m1"]))
  }
}
