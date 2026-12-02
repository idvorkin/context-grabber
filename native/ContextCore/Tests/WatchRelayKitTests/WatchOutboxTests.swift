// #1599, stories 1719 and 1725–1728: a wrist reply from the tap to the thread. The oracle is the spec's *Replying* and
// *Neither way*: sending, then sent; waiting on the iPhone; "Couldn't send" with *Retry* under the same id.

import WatchRelayKit
import XCTest

final class WatchOutboxTests: XCTestCase {
  func testAReplyShowsAtOnceAsSendingThenSent() throws {
    var box = WatchOutbox()
    let reply = try XCTUnwrap(box.add("  On my way ", to: "t", id: "a"))
    XCTAssertEqual(reply.text, "On my way")
    XCTAssertEqual(box.pending(in: "t").map(\.label), ["Sending…"])
    box.apply(.delivery(id: "a", .sent), to: "a")
    XCTAssertEqual(box.pending(in: "t").map(\.label), ["Sent"])
  }

  func testABlankReplyIsNotMade() {
    var box = WatchOutbox()
    XCTAssertNil(box.add(" \n", to: "t"))
    XCTAssertTrue(box.replies.isEmpty)
  }

  func testIdsAreLowercaseAsThePhonesInboxIds() throws {
    var box = WatchOutbox()
    let reply = try XCTUnwrap(box.add("Yes", to: "t"))
    XCTAssertEqual(reply.id, reply.id.lowercased())
  }

  private func message(_ id: String) -> WatchMessage {
    WatchMessage(id: id, speaker: "You", fromIgor: true, text: "Yes", at: nil)
  }

  func testASentReplyGivesWayOnlyToAReadThatBeganAfterItOrListsIt() {
    var box = WatchOutbox()
    _ = box.add("Yes", to: "t", id: "a")
    box.apply(.delivery(id: "a", .sent), to: "a", at: Date(timeIntervalSince1970: 100))
    box.landed([message("z")], in: "t", startedAt: Date(timeIntervalSince1970: 90))
    XCTAssertEqual(box.pending(in: "t").map(\.id), ["a"])
    box.landed([], in: "other", startedAt: Date(timeIntervalSince1970: 110))
    XCTAssertEqual(box.pending(in: "t").map(\.id), ["a"])
    var listed = box
    listed.landed([message("a")], in: "t", startedAt: Date(timeIntervalSince1970: 90))
    XCTAssertEqual(listed.pending(in: "t"), [])
    box.landed([message("z")], in: "t", startedAt: Date(timeIntervalSince1970: 110))
    XCTAssertEqual(box.pending(in: "t"), [])
  }

  func testACouldntSendReplyThatGotThroughShowsOnce() {
    var box = WatchOutbox()
    _ = box.add("Yes", to: "t", id: "a")
    box.apply(.unavailable(.noReply), to: "a")
    box.landed([message("z")], in: "t", startedAt: Date())
    XCTAssertEqual(box.pending(in: "t").map(\.label), ["Couldn't send"])
    box.landed([message("a")], in: "t", startedAt: Date())
    XCTAssertEqual(box.pending(in: "t"), [])
  }

  func testAWaitingReplyStaysWaitingWhenACheckGetsNoResult() {
    for miss in [WatchReply.unavailable(.notSent), .failed(reason: "garbled"), .threads([])] {
      var box = WatchOutbox()
      _ = box.add("Later", to: "t", id: "a")
      box.apply(.delivery(id: "a", .waiting), to: "a")
      box.apply(miss, to: "a")
      XCTAssertEqual(box.waiting(in: "t").map(\.id), ["a"])
      box.apply(.delivery(id: "a", .refused(reason: "Deleted on the iPhone")), to: "a")
      XCTAssertEqual(box.replies.first?.label, "Not sent: Deleted on the iPhone")
    }
  }

  func testALateAnswerNeverUndoesSent() {
    for late in [
      WatchReply.unavailable(.noReply), .failed(reason: "garbled"), .threads([]), .delivery(id: "a", .waiting),
      .delivery(id: "a", .refused(reason: "no")),
    ] {
      var box = WatchOutbox()
      _ = box.add("Yes", to: "t", id: "a")
      box.apply(.delivery(id: "a", .waiting), to: "a")
      box.apply(.delivery(id: "a", .sent), to: "a")
      box.apply(late, to: "a")
      XCTAssertEqual(box.replies.first?.label, "Sent")
    }
  }

  func testAReplyTheIPhoneHoldsWaitsAndIsAskedAboutAgain() {
    var box = WatchOutbox()
    _ = box.add("Later", to: "t", id: "a")
    box.apply(.delivery(id: "a", .waiting), to: "a")
    XCTAssertEqual(box.waiting(in: "t").map(\.id), ["a"])
    XCTAssertEqual(box.pending(in: "t").map(\.label), ["Waiting on your iPhone"])
  }

  func testOutOfReachItSaysCouldntSendAndRetryKeepsTheId() throws {
    var box = WatchOutbox()
    _ = box.add("Thanks", to: "t", id: "a")
    box.apply(.unavailable(.notSent), to: "a", line: "Can't reach your iPhone")
    XCTAssertEqual(box.replies.first?.label, "Couldn't send")
    XCTAssertEqual(box.replies.first?.state, .couldntSend(reason: "Can't reach your iPhone"))
    XCTAssertTrue(try XCTUnwrap(box.replies.first).canRetry)
    let again = try XCTUnwrap(box.retry("a"))
    XCTAssertEqual(again.id, "a")
    XCTAssertEqual(again.state, .sending)
    XCTAssertNil(box.retry("a"), "only a reply that couldn't send is retried")
  }

  func testAFailureOnTheWaySaysCouldntSendWithRetry() {
    var box = WatchOutbox()
    _ = box.add("Yes", to: "t", id: "a")
    box.apply(.failed(reason: "The disk is full"), to: "a")
    XCTAssertEqual(box.replies.first?.state, .couldntSend(reason: "The disk is full"))
    XCTAssertEqual(box.retry("a")?.id, "a")
  }

  func testARefusedReplySaysWhyAndIsNotRetried() {
    var box = WatchOutbox()
    _ = box.add("Yes", to: "t", id: "a")
    box.apply(.delivery(id: "a", .refused(reason: "thread archived")), to: "a")
    XCTAssertEqual(box.replies.first?.label, "Not sent: thread archived")
    XCTAssertNil(box.retry("a"))
  }

  func testTheReplyRequestAndItsDeliveryRoundTrip() throws {
    let request = WatchRequest.reply(thread: "t", id: "a", text: "Yes")
    XCTAssertEqual(try WatchRelay.request(from: WatchRelay.message(request)), request)
    XCTAssertEqual(request.kind, "reply")
    for delivery in [WatchDelivery.sent, .waiting, .refused(reason: "no")] {
      let reply = WatchReply.delivery(id: "a", delivery)
      XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(reply)), reply)
    }
  }
}
