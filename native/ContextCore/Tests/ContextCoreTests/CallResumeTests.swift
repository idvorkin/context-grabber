import XCTest

@testable import ContextCore

/// Bead context-grabber-udt4, stories 1810–1813: a dropped call reconnects to the same conversation, against the
/// bridge's frames (Larry, 2026-12-04, cockpit 1433042).
final class CallResumeTests: XCTestCase {
  private func goLiveResumable(_ t: CallHarness) {
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "tok-1",
    ])
    t.audio.mic()
  }

  private func resumed(_ s: FakeSocket, complete: Bool = true) {
    s.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "tok-2",
      "resumed": true, "last_reply_complete": complete, "transport": "websocket",
    ])
  }

  // MARK: the frames

  func testTheFramesReadAndWrite() {
    let ready = CallProtocol.parse(
      #"{"type":"ready","out_rate":24000,"backend":"gemini","session":"s1","resume_token":"t","resumed":true,"last_reply_complete":false,"transport":"websocket"}"#
    )
    XCTAssertEqual(
      ready,
      .ready(
        outRate: 24000, backend: "gemini", session: "s1", resumeToken: "t", resumed: true, lastReplyComplete: false))
    XCTAssertEqual(
      CallProtocol.parse(#"{"type":"ready","out_rate":24000,"backend":"gemini","session":"s1"}"#),
      .ready(outRate: 24000, backend: "gemini", session: "s1"), "an older bridge: no token, nothing to resume")
    XCTAssertEqual(
      CallProtocol.parse(#"{"type":"error","code":"resume_failed","message":"gone"}"#), .resumeFailed(message: "gone"))
    XCTAssertEqual(CallProtocol.parse(#"{"type":"error","message":"other"}"#), .error(message: "other"))
    let frame =
      try! JSONSerialization.jsonObject(
        with: Data(CallProtocol.resumeFrame(session: "s1", token: "t", build: "b").utf8)) as! [String: String]
    XCTAssertEqual(frame, ["type": "resume", "session": "s1", "token": "t", "build": "b"])
  }

  func testTriesEveryTwoSecondsThenFiveUntilNinetySeconds() {
    XCTAssertEqual(CallResume.nextTry(elapsed: 0), 2_000)
    XCTAssertEqual(CallResume.nextTry(elapsed: 9_999), 2_000)
    XCTAssertEqual(CallResume.nextTry(elapsed: 10_000), 5_000)
    XCTAssertEqual(CallResume.nextTry(elapsed: 88_000), 2_000, "never past the grace")
    XCTAssertNil(CallResume.nextTry(elapsed: 90_000))
  }

  // MARK: story 1810

  func testADropResumesTheSameConversation() {
    let t = CallHarness()
    goLiveResumable(t)
    let startedAt = t.session.snapshot.startedAt
    let second = t.nextSocket()
    t.socket.drop()
    XCTAssertEqual(t.session.snapshot.state, .live, "the call stays up")
    XCTAssertTrue(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.audio.cues, [.reconnecting])
    XCTAssertEqual(t.audio.flushes, 1, "Larry's audio from before the drop stops")
    second.open()
    XCTAssertEqual(
      second.frames.first as? [String: String], ["type": "resume", "session": "s1", "token": "tok-1", "build": ""])
    t.audio.mic()
    XCTAssertTrue(second.binaries.isEmpty, "nothing Igor says goes until it's back")
    resumed(second)
    XCTAssertFalse(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back])
    XCTAssertEqual(Array(second.types.suffix(2)), ["stt_start", "mic"])
    XCTAssertEqual(second.frames.last?["muted"] as? Bool, false)
    XCTAssertEqual(t.session.snapshot.startedAt, startedAt, "the call's timer keeps counting from the start")
    t.audio.mic()
    XCTAssertEqual(second.binaries.count, 1, "the mic goes to the resumed socket")
    XCTAssertFalse(t.texts.contains { $0.contains("cut off") })
    XCTAssertFalse(t.eventTypes().contains("call_ended"))
  }

  func testMutedStaysMutedAcrossAResume() {
    let t = CallHarness()
    goLiveResumable(t)
    t.session.setMuted(true)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    resumed(second)
    XCTAssertEqual(second.frames.last?["type"] as? String, "mic")
    XCTAssertEqual(second.frames.last?["muted"] as? Bool, true, "the bridge unmutes on a resume; the phone says muted")
    XCTAssertTrue(t.session.snapshot.muted)
  }

  func testRowsFromTheGapShowOnceAndACutOffSaysSo() {
    let t = CallHarness()
    goLiveResumable(t)
    t.socket.say(["type": "transcript", "who": "larry", "text": "Let's look at Tuesday."])
    let before = t.texts
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    resumed(second, complete: false)
    second.say(["type": "transcript", "who": "larry", "text": "Let's look at Tuesday."])
    second.say(["type": "transcript", "who": "larry", "text": "And Wednesday too."])
    XCTAssertTrue(t.texts.contains("note:Larry was cut off"), "\(t.texts)")
    XCTAssertEqual(t.texts.filter { $0.contains("Let's look at Tuesday.") }.count, 1, "never twice: \(t.texts)")
    XCTAssertTrue(t.texts.contains { $0.contains("And Wednesday too.") })
    XCTAssertTrue(before.allSatisfy { t.texts.contains($0) || $0.hasPrefix("larry") })
  }

  // MARK: retries and the grace (story 1812)

  func testItTriesAgainThenGivesUpAfterNinetySeconds() {
    let t = CallHarness()
    goLiveResumable(t)
    t.connectError = nil
    let second = t.nextSocket()
    let droppedAt = t.clock.now
    t.socket.drop()
    XCTAssertEqual(t.connects.count, 2, "the first try at once")
    second.drop()  // nothing there yet
    t.clock.advance(1_999)
    XCTAssertEqual(t.connects.count, 2)
    let third = t.nextSocket()
    t.clock.advance(1)
    XCTAssertEqual(t.connects.count, 3, "2 s later")
    third.drop()
    var last = third
    while t.session.snapshot.state == .live {
      let next = t.nextSocket()
      t.clock.advance(5_000)
      if t.connects.count > 3, next !== last { next.drop() }
      last = next
    }
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.connectionLost)
    XCTAssertFalse(t.session.snapshot.reconnecting)
    XCTAssertGreaterThanOrEqual(t.clock.now - droppedAt, CallResume.graceMs, "not before the grace is over")
    XCTAssertLessThanOrEqual(t.clock.now - droppedAt, CallResume.graceMs + 5_000)
    XCTAssertEqual(t.last("call_resume")?["action"] as? String, "gave_up")
  }

  func testAConnectThatThrowsIsTriedAgain() {
    let t = CallHarness()
    goLiveResumable(t)
    t.connectError = Boom("offline")
    t.socket.drop()
    XCTAssertEqual(t.connects.count, 2)
    XCTAssertTrue(t.session.snapshot.reconnecting)
    t.clock.advance(2_000)
    XCTAssertEqual(t.connects.count, 3)
    t.connectError = nil
    let back = t.nextSocket()
    t.clock.advance(2_000)
    back.open()
    resumed(back)
    XCTAssertFalse(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.session.snapshot.state, .live)
  }

  func testHangingUpWhileReconnectingEndsItAndStopsTrying() {
    let t = CallHarness()
    goLiveResumable(t)
    t.connectError = Boom("offline")
    t.socket.drop()
    t.session.stop()
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.stopped)
    let tries = t.connects.count
    t.clock.advance(30_000)
    XCTAssertEqual(t.connects.count, tries, "no try after the hang-up")
  }

  // MARK: story 1811

  func testARefusedResumeStartsAFreshCallAndSaysSo() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed", "message": "no such session"])
    XCTAssertEqual(t.session.snapshot.state, .connecting, "a fresh call at once")
    fresh.open()
    XCTAssertEqual(fresh.types.first, "start")
    fresh.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2", "resume_token": "tok-9"])
    XCTAssertEqual(t.session.snapshot.state, .live)
    XCTAssertTrue(t.texts.contains("note:Reconnected as a new call"), "\(t.texts)")
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back])
    XCTAssertFalse(t.session.snapshot.reconnecting)
  }

  func testARefusedResumeEndingThatFreshCallLaterIsAnOrdinaryEnding() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed", "message": "gone"])
    fresh.open()
    fresh.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2"])
    t.session.stop()
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.stopped)
    XCTAssertEqual(t.texts.filter { $0 == "note:Reconnected as a new call" }.count, 1)
  }

  // MARK: as before

  func testAnOlderBridgeWithNoTokenDropsAsBefore() {
    let t = CallHarness()
    t.goLive()
    t.audio.mic()
    t.socket.drop()
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.connectionLost)
    XCTAssertTrue(t.audio.cues.isEmpty)
  }

  func testADropBeforeTheCallIsLiveIsAsBefore() {
    let t = CallHarness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.drop()
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertTrue(t.audio.cues.isEmpty)
  }
}
