// Stories 1749–1753: a new chat started on the wrist. The oracle is the spec's *A new chat*: "Starting a chat…", then the
// thread opens; "Waiting on your iPhone"; "Couldn't send" with *Retry* under the same id, so one thread at most;
// "Not sent:" with Larry's reason; "Look for it in Chats" when the phone can't say where it went.

import XCTest

@testable import WatchRelayKit

final class WatchNewChatTests: XCTestCase {
  private func routed(_ reply: WatchReply, misses: [WatchPath: WatchUnavailable] = [:]) -> WatchRouted {
    WatchRouted(reply: reply, path: .relay, tried: [.relay], misses: misses)
  }

  func testASpokenMessageStartsAChatThatOpensItsThread() throws {
    var chat = try XCTUnwrap(WatchNewChat("  Plan Saturday ", id: "n1"))
    XCTAssertEqual(chat.text, "Plan Saturday")
    XCTAssertEqual(chat.request, .newChat(id: "n1", text: "Plan Saturday"))
    XCTAssertEqual(chat.label, "Starting a chat…")
    chat.apply(routed(.started(id: "n1", .landed(thread: "igor2-88g.9"))))
    XCTAssertEqual(chat.thread, "igor2-88g.9")
  }

  func testABlankMessageStartsNothing() {
    XCTAssertNil(WatchNewChat(" \n"))
  }

  func testIdsAreLowercaseAsThePhonesInboxIds() throws {
    let chat = try XCTUnwrap(WatchNewChat("Hi"))
    XCTAssertEqual(chat.id, chat.id.lowercased())
  }

  func testRetryAfterNoAnswerSendsTheSameIdSoOneThreadAtMost() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    chat.apply(routed(.unavailable(.noReply), misses: [.relay: .noReply]))
    XCTAssertEqual(chat.label, "Couldn't send: Can't reach your iPhone")
    XCTAssertTrue(chat.retry())
    XCTAssertEqual(chat.request, .newChat(id: "n1", text: "Hi"))
    XCTAssertEqual(chat.label, "Starting a chat…")
  }

  func testThePhoneOffTheCockpitSaysSo() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    chat.apply(routed(.unavailable(.phoneOffCockpit), misses: [.relay: .phoneOffCockpit]))
    XCTAssertEqual(chat.label, "Couldn't send: Can't reach the Cockpit")
  }

  func testWaitingOnThePhoneThenLanding() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    chat.apply(routed(.started(id: "n1", .waiting)))
    XCTAssertEqual(chat.label, "Waiting on your iPhone")
    XCTAssertTrue(chat.isWaiting)
    XCTAssertFalse(chat.retry(), "a message the phone holds is never sent again from the watch")
    chat.apply(routed(.started(id: "n1", .landed(thread: "t"))))
    XCTAssertEqual(chat.thread, "t")
  }

  func testALostAnswerNeverUndoesWhatThePhoneSaid() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    chat.apply(routed(.started(id: "n1", .waiting)))
    chat.apply(routed(.unavailable(.notSent), misses: [.relay: .notSent]))
    XCTAssertEqual(chat.state, .waiting)
    chat.apply(routed(.failed(reason: "boom")))
    XCTAssertEqual(chat.state, .waiting)
  }

  func testAnotherChatCanStartOnlyOnceTheFirstIsSafeWithThePhone() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    XCTAssertTrue(chat.blocksAnother, "still on its way")
    chat.apply(routed(.failed(reason: "boom")))
    XCTAssertTrue(chat.blocksAnother, "only the watch has it")
    XCTAssertTrue(chat.retry())
    for start in [WatchStart.waiting, .landed(thread: "t"), .refused(reason: "r"), .unknown] {
      var answered = chat
      answered.apply(routed(.started(id: "n1", start)))
      XCTAssertFalse(answered.blocksAnother)
    }
  }

  func testRefusedSaysLarrysReasonAndOffersNoRetry() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    chat.apply(routed(.started(id: "n1", .refused(reason: "empty message"))))
    XCTAssertEqual(chat.label, "Not sent: empty message")
    XCTAssertFalse(chat.canRetry)
  }

  func testThePhoneNotKnowingWhereItWentPointsAtChats() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    chat.apply(routed(.started(id: "n1", .unknown)))
    XCTAssertEqual(chat.label, "Look for it in Chats")
    XCTAssertNil(chat.thread)
  }

  func testAnotherChatsAnswerOrTheWrongAnswerChangesNothingLanded() throws {
    var chat = try XCTUnwrap(WatchNewChat("Hi", id: "n1"))
    chat.apply(routed(.started(id: "other", .landed(thread: "x"))))
    XCTAssertEqual(chat.state, .starting)
    chat.apply(routed(.threads([])))
    XCTAssertTrue(chat.canRetry)
  }

  func testTheRequestAndAnswerCrossTheRelayIntact() throws {
    let request = WatchRequest.newChat(id: "n1", text: "Hi")
    XCTAssertEqual(try WatchRelay.request(from: WatchRelay.message(request)), request)
    XCTAssertEqual(request.kind, "new_chat")
    for start in [WatchStart.landed(thread: "t"), .waiting, .refused(reason: "r"), .unknown] {
      let reply = WatchReply.started(id: "n1", start)
      XCTAssertEqual(try WatchRelay.reply(from: WatchRelay.message(reply)), reply)
    }
  }
}
