import XCTest

@testable import ContextCore

/// Story 1816 (bead context-grabber-6rkw): with the iPhone's call screen on, a phone call puts Larry on hold.
final class CallHoldForPhoneTests: XCTestCase {
  /// Story 1819's own number, not the implementation's.
  private let fifteenMinutes = 15 * 60_000.0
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
    t.clock.advance(fifteenMinutes - 1)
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
    t.clock.advance(fifteenMinutes)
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

  // MARK: the review's cases (round 1)

  func testUnmutingDuringAHoldStaysMutedToTheBridge() {
    let t = CallHarness()
    healthy(t)
    t.session.setMuted(true)
    t.session.setOnHold(true)
    t.session.setMuted(false)
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, true, "still on hold")
    t.session.setOnHold(false)
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, false, "back, unmuted as Igor left it")
  }

  func testAHoldBeforeLarryAnswersWaitsForTheMic() {
    let t = CallHarness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.session.setOnHold(true)
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1"])
    XCTAssertEqual(t.session.snapshot.state, .live)
    XCTAssertFalse(t.audio.calls.contains("startMic"), "the phone call has the mic")
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, true, "the bridge hears the mic is off at ready")
    t.clock.advance(60_000)
    XCTAssertEqual(t.session.snapshot.state, .live, "no mic watch fires while on hold")
    XCTAssertFalse(t.eventTypes().contains("call_heal"))
    t.session.setOnHold(false)
    XCTAssertTrue(t.audio.calls.contains("startMic"), "the mic opens when the hold lifts")
  }

  func testNoMicWatchRedialsDuringAHold() {
    let t = CallHarness()
    t.goLive()  // the mic has not delivered yet: its first-buffer watch is armed
    t.session.setOnHold(true)
    t.clock.advance(5 * 60_000)
    XCTAssertEqual(t.session.snapshot.state, .live)
    XCTAssertFalse(t.eventTypes().contains("call_heal"), "\(t.eventTypes())")
  }

  func testAReconnectDuringAHoldTellsTheBridgeMutedAndPlaysNoTones() {
    let t = CallHarness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "k"])
    t.audio.mic(value: 0.1)
    t.session.setOnHold(true)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    second.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resumed": true,
      "last_reply_complete": true, "transport": "websocket",
    ])
    let mic = second.frames.last { $0["type"] as? String == "mic" }
    XCTAssertEqual(mic?["muted"] as? Bool, true)
    XCTAssertTrue(t.audio.cues.isEmpty, "no tones over a phone call: \(t.audio.cues)")
  }

  func testAHandoffRedialKeepsTheHoldAndItsDeadline() {
    let t = CallHarness()
    healthy(t)
    t.session.setOnHold(true)
    t.clock.advance(10 * 60_000)
    t.session.networkChanged()
    let second = t.nextSocket()
    t.socket.drop()
    XCTAssertTrue(t.session.snapshot.onHold, "the redial is the same call")
    second.open()
    second.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2"])
    XCTAssertEqual(second.frames.last?["muted"] as? Bool, true)
    t.clock.advance(5 * 60_000)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.heldTooLong, "15 minutes from the first hold")
  }

  func testComingBackAfterTheDeadlineEndsTheCallInstead() {
    let t = CallHarness()
    healthy(t)
    t.session.setOnHold(true)
    // A suspended app: its timer never ran. The hold lifting past 15 minutes ends the call.
    t.clock.elapsed += fifteenMinutes + 1
    t.session.setOnHold(false)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.heldTooLong)
  }

  func testTheAppComingForwardPastTheDeadlineEndsTheCall() {
    let t = CallHarness()
    healthy(t)
    t.session.setOnHold(true)
    t.clock.elapsed += fifteenMinutes
    t.session.appBecameActive()
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.heldTooLong)
  }

  // MARK: the hold on the wire (Larry, 2026-12-06, cockpit-166i)

  /// The mic frames exactly as the bridge reads them.
  private func micFrames(_ s: FakeSocket) -> [String] {
    s.texts.filter { $0.contains(#""type":"mic""#) }
  }

  func testEveryMicFrameSaysWhetherItsAHold() {
    let t = CallHarness()
    healthy(t)
    t.session.setOnHold(true)
    t.session.setMuted(false)  // unmuting during the hold: still a hold to the bridge
    t.session.setMuted(true)
    t.session.setOnHold(false)  // back, muted as Igor left it
    t.session.setMuted(false)  // an ordinary unmute
    XCTAssertEqual(
      micFrames(t.socket),
      [
        #"{"hold":true,"muted":true,"type":"mic"}"#,
        #"{"hold":true,"muted":true,"type":"mic"}"#,
        #"{"hold":false,"muted":true,"type":"mic"}"#,
        #"{"hold":false,"muted":false,"type":"mic"}"#,
      ])
  }

  func testAHoldAtReadyAndAtAResumeIsSentAsAHold() {
    let t = CallHarness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.session.setOnHold(true)
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "k"])
    XCTAssertEqual(micFrames(t.socket), [#"{"hold":true,"muted":true,"type":"mic"}"#], "at ready")
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    second.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resumed": true,
      "last_reply_complete": true, "transport": "websocket",
    ])
    XCTAssertEqual(micFrames(second), [#"{"hold":true,"muted":true,"type":"mic"}"#], "at the resume")
  }

  // MARK: the bridge's own 15-minute end (cockpit-166i)

  func testTheBridgesHoldCapEndsTheCallAsTheAppsOwnWould() {
    let t = CallHarness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "k"])
    t.session.setOnHold(true)
    t.socket.say(["type": "closed", "reason": "hold_cap"])
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(CallProtocol.endingText(t.session.snapshot.endedReason), "on hold 15 min")
    XCTAssertFalse(t.session.snapshot.endedBadly)
    XCTAssertTrue(t.audio.cues.isEmpty, "no reconnect tones")
  }

  func testAHoldCapErrorThenACloseIsAnEndingNotADrop() {
    let t = CallHarness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "k"])
    t.session.setOnHold(true)
    let connects = t.connects.count
    t.socket.say(["type": "error", "code": "hold_cap", "message": "held past 15 minutes"])
    t.socket.drop()
    XCTAssertEqual(CallProtocol.endingText(t.session.snapshot.endedReason), "on hold 15 min")
    XCTAssertEqual(t.connects.count, connects, "no reconnect")
    XCTAssertTrue(t.audio.cues.isEmpty)
  }
}
