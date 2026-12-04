import XCTest

@testable import ContextCore

/// Story 1816 (bead context-grabber-6rkw): with the iPhone's call screen on, a phone call puts Larry on hold.
final class CallHoldForPhoneTests: XCTestCase {
  /// A live call whose mic works and whose bridge acknowledged it, so the mic's own watches stay quiet for hours.
  private func healthy(_ t: CallHarness) {
    t.goLive()
    t.audio.mic(value: 0.1)
    t.socket.say(["type": "mic_ack", "token": 1])
  }
  func testOnHoldNothingIsSentOrPlayedAndTheBridgeHearsTheMicIsOff() {
    let t = CallHarness()
    t.goLive()
    t.audio.mic()
    let sent = t.socket.binaries.count
    t.session.setOnHold(true)
    XCTAssertTrue(t.session.snapshot.onHold)
    XCTAssertEqual(t.socket.frames.last?["type"] as? String, "mic")
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, true)
    XCTAssertEqual(t.audio.flushes, 1, "Larry's audio stops")
    t.audio.mic()
    XCTAssertEqual(t.socket.binaries.count, sent, "nothing Igor says goes while on hold")
    let played = t.audio.played.count
    t.socket.speak()
    XCTAssertEqual(t.audio.played.count, played, "nothing of Larry's plays while on hold")
    XCTAssertEqual(t.session.snapshot.state, .live, "the call carries on")
  }

  func testBackFromHoldCarriesOnAsIgorLeftIt() {
    let t = CallHarness()
    t.goLive()
    t.audio.mic()
    t.session.setOnHold(true)
    t.session.setOnHold(false)
    XCTAssertFalse(t.session.snapshot.onHold)
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, false)
    let sent = t.socket.binaries.count
    t.audio.mic()
    XCTAssertEqual(t.socket.binaries.count, sent + 1, "the mic goes again")
    t.socket.speak()
    XCTAssertFalse(t.audio.played.isEmpty)
  }

  func testMutedStaysMutedThroughAHold() {
    let t = CallHarness()
    t.goLive()
    t.session.setMuted(true)
    t.session.setOnHold(true)
    t.session.setOnHold(false)
    XCTAssertTrue(t.session.snapshot.muted)
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, true)
  }

  func testAHoldWithNoCallDoesNothing() {
    let t = CallHarness()
    t.session.setOnHold(true)
    XCTAssertFalse(t.session.snapshot.onHold)
    XCTAssertTrue(t.socket.texts.isEmpty)
  }

  func testAHangUpOnHoldEndsTheCall() {
    let t = CallHarness()
    t.goLive()
    t.session.setOnHold(true)
    t.session.stop()
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.stopped)
  }

  // MARK: Larry, 2026-12-04: the hold is a muted mic to the bridge, capped at 15 minutes

  func testAHoldTellsTheBridgeMutedAndBackTellsItUnmuted() {
    let t = CallHarness()
    t.goLive()
    t.session.setOnHold(true)
    XCTAssertEqual(t.socket.frames.last?["type"] as? String, "mic")
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, true)
    t.session.setOnHold(false)
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, false)
  }

  func testAHoldPastFifteenMinutesEndsTheCall() {
    let t = CallHarness()
    healthy(t)
    t.session.setOnHold(true)
    t.clock.advance(CallSession.holdCapMs - 1)
    XCTAssertEqual(t.session.snapshot.state, .live, "the bridge's idle clock waits while the mic is muted")
    t.clock.advance(1)
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.heldTooLong)
    XCTAssertEqual(CallProtocol.endingText(t.session.snapshot.endedReason), "on hold 15 min")
    XCTAssertEqual(Array(t.socket.types.suffix(2)), ["stt_stop", "stop"], "the bridge is told, as a hang-up")
  }

  func testComingBackBeforeTheCapKeepsTheCall() {
    let t = CallHarness()
    healthy(t)
    t.session.setOnHold(true)
    t.clock.advance(14 * 60_000)
    t.session.setOnHold(false)
    t.clock.advance(CallSession.holdCapMs)
    XCTAssertEqual(t.session.snapshot.state, .live)
  }

  func testASecondHoldStartsItsOwnFifteenMinutes() {
    let t = CallHarness()
    healthy(t)
    t.session.setOnHold(true)
    t.clock.advance(10 * 60_000)
    t.session.setOnHold(false)
    t.session.setOnHold(true)
    t.clock.advance(10 * 60_000)
    XCTAssertEqual(t.session.snapshot.state, .live, "each hold counts on its own")
    t.clock.advance(5 * 60_000)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.heldTooLong)
  }
}
