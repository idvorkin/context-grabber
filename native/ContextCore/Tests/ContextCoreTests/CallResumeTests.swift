import XCTest

@testable import ContextCore

/// Bead context-grabber-udt4, stories 1810–1813: a dropped call reconnects to the same conversation, against the
/// bridge's frames (Larry, 2026-12-04, cockpit 1433042).
final class CallResumeTests: XCTestCase {
  private func goLiveResumable(_ t: CallHarness, withMic: Bool = true) {
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "tok-1",
    ])
    if withMic { t.audio.mic(value: 0.1) }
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
        outRate: 24000, backend: "gemini", session: "s1", resumeToken: "t", resumed: true, lastReplyComplete: false,
        transport: "websocket"))
    XCTAssertEqual(
      CallProtocol.parse(#"{"type":"ready","out_rate":24000,"backend":"gemini","session":"s1"}"#),
      .ready(outRate: 24000, backend: "gemini", session: "s1"), "an older bridge: no token, nothing to resume")
    XCTAssertEqual(
      CallProtocol.parse(#"{"type":"error","code":"resume_failed","message":"gone"}"#), .resumeFailed)
    XCTAssertEqual(CallProtocol.parse(#"{"type":"error","message":"other"}"#), .error(message: "other"))
    let frame =
      try! JSONSerialization.jsonObject(
        with: Data(CallProtocol.resumeFrame(session: "s1", token: "t", build: "b").utf8)) as! [String: String]
    XCTAssertEqual(frame, ["type": "resume", "session": "s1", "token": "t", "build": "b"])
  }

  func testTriesEveryTwoSecondsThenFiveUntilNinetySeconds() {
    XCTAssertEqual(CallResume.nextTry(elapsed: 0), 2_000)
    XCTAssertEqual(CallResume.nextTry(elapsed: 9_999), 1)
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

  func testMicAudioCapturedDuringTheGapCannotReachTheResumedSocket() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let duringGap = t.audio.captureMic(value: 0.2)
    resumed(second)
    duringGap()
    XCTAssertTrue(second.binaries.isEmpty)
    XCTAssertEqual(second.types, ["resume", "stt_start", "mic"])
    t.audio.mic(value: 0.3)
    XCTAssertEqual(second.binaries.count, 1)
    XCTAssertEqual(second.types.last, "mic_probe")
  }

  func testRowsFromTheGapShowOnceAndACutOffSaysSo() {
    let t = CallHarness()
    goLiveResumable(t)
    t.socket.say(["type": "transcript", "who": "larry", "text": "Let's look at Tuesday."])
    let before = t.session.snapshot.captions
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    resumed(second, complete: false)
    second.say(["type": "transcript", "who": "larry", "text": "Let's look at Tuesday"])
    second.say(["type": "transcript", "who": "igor", "text": "After lunch."])
    second.say(["type": "tool_call", "question": "When?"])
    XCTAssertEqual(t.texts.last, "tool:asking Larry: When? …")
    second.say(["type": "consult_progress", "stage": "looking", "text": "Checking Tuesday"])
    XCTAssertEqual(t.texts.last, "tool:Checking Tuesday")
    second.say(["type": "tool_result", "ok": true, "answer": "Tuesday is open"])
    second.say(["type": "injected", "text": "Calendar"])
    XCTAssertEqual(Array(t.session.snapshot.captions.prefix(before.count)), before)
    XCTAssertEqual(
      Array(t.texts.dropFirst(before.count)),
      [
        "note:Larry was cut off", "larry:Let's look at Tuesday", "igor!:After lunch.",
        "tool:Tuesday is open", "note:added context: Calendar",
      ])
  }

  func testAnOpenConsultAndPendingTranscriptSettleBeforeHeldRows() {
    let t = CallHarness()
    goLiveResumable(t)
    t.socket.say(["type": "tool_call", "question": "When?"])
    t.socket.say(["type": "consult_progress", "text": "Checking the calendar"])
    t.socket.say(["type": "stt_partial", "text": "Before the drop"])
    let second = t.nextSocket()
    t.socket.drop()
    XCTAssertEqual(t.texts, ["tool:Checking the calendar", "igor:Before the drop"])
    let settled = t.session.snapshot.captions
    second.open()
    resumed(second)
    second.say(["type": "injected", "text": "Tuesday's calendar"])
    second.say(["type": "consult_progress", "text": "Checking Tuesday"])
    XCTAssertEqual(t.texts.last, "tool:Checking Tuesday")
    second.say(["type": "tool_result", "ok": true, "answer": "Tuesday is open"])
    second.say(["type": "transcript", "who": "igor", "text": "After lunch"])
    XCTAssertEqual(Array(t.session.snapshot.captions.prefix(settled.count)), settled)
    XCTAssertEqual(
      Array(t.texts.dropFirst(settled.count)),
      ["note:added context: Tuesday's calendar", "tool:Tuesday is open", "igor!:After lunch"])
  }

  // MARK: retries and the grace (story 1812)

  func testSilentOpenSocketsGiveWayToTheNextTryAndDeadline() {
    assertRetryWindow(opens: true)
  }

  func testSocketsThatNeverOpenGiveWayToTheNextTryAndDeadline() {
    assertRetryWindow(opens: false)
  }

  private func assertRetryWindow(opens: Bool) {
    let t = CallHarness()
    goLiveResumable(t)
    let times = [0.0, 2_000, 4_000, 6_000, 8_000, 10_000] + Array(stride(from: 15_000.0, to: 90_000, by: 5_000))
    let retries = times.map { _ in t.nextSocket() }
    let droppedAt = t.clock.elapsed
    t.socket.drop()
    for (index, retry) in retries.enumerated() {
      if index > 0 {
        t.clock.advance(times[index] - times[index - 1] - 1)
        XCTAssertEqual(t.connects.count, index + 1)
        XCTAssertFalse(retries[index - 1].closed)
        t.clock.advance(1)
        XCTAssertTrue(retries[index - 1].closed)
      }
      XCTAssertEqual(t.connects.count, index + 2, "retry at \(times[index]) ms")
      if opens { retry.open() }
      XCTAssertEqual(retry.types, opens ? ["resume"] : [])
    }
    t.clock.advance(4_999)
    XCTAssertTrue(t.session.snapshot.reconnecting)
    t.clock.advance(1)
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.connectionLost)
    XCTAssertFalse(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.clock.elapsed - droppedAt, 90_000)
    XCTAssertEqual(t.connects.count, retries.count + 1, "no dial at the deadline")
    XCTAssertEqual(retries.last?.closed, true)
    XCTAssertEqual(t.last("call_resume")?["action"] as? String, "gave_up")
  }

  func testAReplyCannotWinAfterTheDeadlineEvenIfTheTimerHasntRun() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    t.clock.now += 90_000  // time passes with the timer not yet run
    t.clock.elapsed += 90_000
    resumed(second)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.connectionLost)
    XCTAssertEqual(second.types, ["resume"])
    XCTAssertEqual(t.audio.cues, [.reconnecting])
  }

  // MARK: the phone's clock set mid-reconnect (bead context-grabber-4016)

  func testAClockSetForwardMidReconnectNeitherEndsTheCallNorSkipsATry() {
    let t = CallHarness()
    goLiveResumable(t)
    let startedAt = t.session.snapshot.startedAt
    let first = t.nextSocket()
    let second = t.nextSocket()
    t.socket.drop()
    t.clock.now += 2 * 3_600_000  // the phone's clock set two hours forward
    first.open()
    XCTAssertEqual(first.types, ["resume"], "the resume still goes out")
    t.clock.advance(1_999)
    XCTAssertEqual(t.connects.count, 2, "the next try keeps its 2 s spacing")
    t.clock.advance(1)
    XCTAssertEqual(t.connects.count, 3)
    second.open()
    resumed(second)
    XCTAssertEqual(t.session.snapshot.state, .live)
    XCTAssertFalse(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.last("call_resume")?["gap_ms"] as? Double, 2_000)
    XCTAssertEqual(t.session.snapshot.startedAt, startedAt, "the call's timer still counts from its start")
  }

  func testAClockSetBackMidReconnectStillEndsTheCallAtNinetySeconds() {
    let t = CallHarness()
    goLiveResumable(t)
    for _ in 0..<30 { _ = t.nextSocket() }
    t.socket.drop()
    t.clock.now -= 3_600_000  // the phone's clock set an hour back
    t.clock.advance(89_999)
    XCTAssertTrue(t.session.snapshot.reconnecting)
    t.clock.advance(1)
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.connectionLost)
    XCTAssertEqual(t.last("call_resume")?["action"] as? String, "gave_up")
  }

  func testTheElapsedClockCountsMilliseconds() {
    XCTAssertEqual(CallElapsedClock.ms(.seconds(90)), 90_000)
    XCTAssertEqual(CallElapsedClock.ms(.milliseconds(2_500)), 2_500)
    let clock = CallElapsedClock()
    let first = clock.ms
    XCTAssertGreaterThanOrEqual(first, 0)
    XCTAssertGreaterThanOrEqual(clock.ms, first)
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
    for opens in [false, true] {
      let t = CallHarness(diagnostics: true)
      goLiveResumable(t)
      let second = t.nextSocket()
      t.socket.drop()
      if opens { second.open() }
      t.session.stop()
      XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.stopped)
      XCTAssertEqual(second.types, opens ? ["resume"] : [])
      XCTAssertTrue(second.closed)
      t.clock.advance(30_000)
      XCTAssertEqual(t.connects.count, 2, "no try after the hang-up")
    }
  }

  func testResumeSocketCarriesNoCallDataUntilAccepted() {
    let t = CallHarness(diagnostics: true)
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let location = CallLocation(lat: 47.6, lon: -122.3, accuracyM: 12, at: "2026-12-04T12:00:00Z", place: "Home")
    let route = CallRoute(input: CallRoutePort(name: "Earbuds", type: "Bluetooth"), outputs: [])
    let network = CallNetworkPath(status: "satisfied", interfaces: ["cellular"], expensive: true, constrained: false)
    t.meta = CallMeta(
      device: CallDevice(model: "iPhone", system: "iOS"), route: route,
      audio: CallAudioState(
        category: "playAndRecord", mode: "voiceChat", sampleRate: 48000, ioBufferMs: 5,
        voiceProcessing: true),
      network: network)
    t.session.setLocation(location)
    t.session.routeChanged(route, audio: nil, reason: "test")
    t.session.networkPathChanged(network)
    t.audio.mic(value: 0.1)
    t.session.setMuted(true)
    second.speak()
    second.say(["type": "injected", "text": "unaccepted"])
    XCTAssertEqual(second.order, ["t"])
    XCTAssertEqual(second.types, ["resume"])
    XCTAssertTrue(t.audio.played.isEmpty)
    XCTAssertTrue(t.texts.isEmpty)
    resumed(second)
    XCTAssertEqual(second.types, ["resume", "stt_start", "mic", "location", "route", "network"])
    XCTAssertEqual(second.frames[2]["muted"] as? Bool, true)
    XCTAssertEqual(second.frames[3]["place"] as? String, "Home")
    XCTAssertEqual((second.frames[4]["input"] as? [String: String])?["name"], "Earbuds")
    XCTAssertEqual(second.frames[5]["interfaces"] as? String, "cellular")
    t.session.routeChanged(route, audio: nil, reason: "test")
    XCTAssertEqual(second.types.filter { $0 == "route" }.count, 1)
    t.session.stop()
    XCTAssertEqual(Array(second.types.suffix(3)), ["diagnostics", "stt_stop", "stop"])
  }

  // MARK: location across a resume (bead context-grabber-znpk)

  private let home = CallLocation(lat: 47.6, lon: -122.3, accuracyM: 12, at: "2026-12-04T12:00:00Z", place: "Home")
  private let school = CallLocation(lat: 47.7, lon: -122.3, accuracyM: 9, at: "2026-12-04T12:05:00Z", place: nil)
  private let park = CallLocation(lat: 47.8, lon: -122.4, accuracyM: 7, at: "2026-12-04T12:07:00Z", place: nil)

  func testAResumeDoesNotResendALocationTheStartFrameCarried() {
    let t = CallHarness()
    t.session.setLocation(home)
    goLiveResumable(t)
    XCTAssertEqual(t.socket.frames.first?["type"] as? String, "start")
    XCTAssertNotNil(t.socket.frames.first?["location"])
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    resumed(second)
    XCTAssertFalse(second.types.contains("location"))
  }

  func testAResumeDoesNotResendALiveFixAfterTextFromTheBridge() {
    let t = CallHarness()
    goLiveResumable(t)
    t.session.setLocation(home)
    XCTAssertEqual(t.socket.types.filter { $0 == "location" }.count, 1)
    t.socket.say(["type": "future_bridge_event"])
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    resumed(second)
    XCTAssertFalse(second.types.contains("location"))
  }

  func testAResumeResendsTheLatestLiveFixWhenTrafficPrecededWriteCompletion() {
    let t = CallHarness()
    goLiveResumable(t)
    t.session.setLocation(home)
    t.socket.speak()
    t.socket.deferTextWriteCompletion = true
    t.session.setLocation(school)
    XCTAssertEqual(t.socket.types.filter { $0 == "location" }.count, 2)
    t.socket.speak()
    t.socket.completeTextWrite()
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    resumed(second)
    let locations = second.frames.filter { $0["type"] as? String == "location" }
    XCTAssertEqual(locations.count, 1)
    XCTAssertEqual(locations.first?["lat"] as? Double, 47.7)
  }

  func testAResumeSendsOnlyTheNewestFixFromTheGapOnce() {
    let t = CallHarness()
    t.session.setLocation(home)
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    t.session.setLocation(school)  // the move lands with no socket at all
    second.open()
    t.session.setLocation(park)  // and a later one on the resume socket before it is accepted
    XCTAssertEqual(second.types, ["resume"])
    resumed(second)
    let locations = second.frames.filter { $0["type"] as? String == "location" }
    XCTAssertEqual(locations.count, 1, "only the newest gap fix goes")
    XCTAssertEqual(locations.first?["lat"] as? Double, 47.8)
  }

  // MARK: a failed location write leaves a trace (bead context-grabber-3zmt)

  func testAFailedLocationWriteIsLoggedOncePerSpellWithoutCoordinates() {
    let t = CallHarness()
    goLiveResumable(t)
    t.socket.deferTextWriteCompletion = true
    func failures() -> [[String: Any]] {
      t.events.filter { $0.0 == "error" && $0.1["where"] as? String == "call_location_write" }.map(\.1)
    }
    t.session.setLocation(home)
    t.socket.completeTextWrite(error: Boom("write failed"))
    XCTAssertEqual(failures().count, 1)
    XCTAssertEqual(failures().first?["message"] as? String, describe(Boom("write failed")))
    XCTAssertFalse("\(failures())".contains("47.6"), "no coordinates in the log")
    t.session.setLocation(school)
    t.socket.completeTextWrite(error: Boom("write failed"))
    XCTAssertEqual(failures().count, 1, "once per failure spell")
    t.session.setLocation(home)
    t.socket.completeTextWrite()
    t.session.setLocation(school)
    t.socket.completeTextWrite(error: Boom("write failed again"))
    XCTAssertEqual(failures().count, 2, "a success ends the spell")
  }

  func testANewCallStartsANewFailureSpellAndIgnoresTheLastCallsWrites() {
    let t = CallHarness()
    goLiveResumable(t)
    t.socket.deferTextWriteCompletion = true
    func failures() -> Int {
      t.events.filter { $0.0 == "error" && $0.1["where"] as? String == "call_location_write" }.count
    }
    t.session.setLocation(home)
    t.session.setLocation(school)
    t.session.setLocation(park)
    t.socket.completeTextWrite(error: Boom("write failed"))
    XCTAssertEqual(failures(), 1)
    t.session.stop()
    let second = t.nextSocket()
    t.session.start(.gemini, voice: .tony)
    second.open()
    second.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2", "resume_token": "tok-3"])
    second.deferTextWriteCompletion = true
    t.socket.completeTextWrite(error: Boom("late failure"))
    XCTAssertEqual(failures(), 1, "the last call's failure is not this call's")
    t.session.setLocation(home)
    second.completeTextWrite(error: Boom("write failed"))
    XCTAssertEqual(failures(), 2, "a new call starts a new spell")
    t.socket.completeTextWrite()
    t.session.setLocation(school)
    second.completeTextWrite(error: Boom("write failed again"))
    XCTAssertEqual(failures(), 2, "the last call's success does not end this call's spell")
  }

  func testTheNextResumeSkipsAResentFixConfirmedAfterItsWrite() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    let third = t.nextSocket()
    t.socket.deferTextWriteCompletion = true
    t.session.setLocation(school)
    t.socket.say(["type": "future_bridge_event"])
    t.socket.drop()
    second.deferTextWriteCompletion = true
    second.open()
    resumed(second)
    XCTAssertEqual(second.types.filter { $0 == "location" }.count, 1)
    second.completeTextWrite()
    t.socket.completeTextWrite(error: Boom("old connection lost"))
    second.speak()
    second.drop()
    third.open()
    resumed(third)
    XCTAssertFalse(third.types.contains("location"))
  }

  func testTheNextResumeResendsAGapFixWhenTheBridgeHasNotReplied() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    let third = t.nextSocket()
    t.socket.drop()
    t.session.setLocation(school)
    second.open()
    resumed(second)
    XCTAssertEqual(second.types.filter { $0 == "location" }.count, 1)
    second.drop()
    third.open()
    resumed(third)
    let locations = third.frames.filter { $0["type"] as? String == "location" }
    XCTAssertEqual(locations.count, 1)
    XCTAssertEqual(locations.first?["lat"] as? Double, 47.7)
  }

  func testTheNextResumeResendsAFailedGapWriteDespiteBridgeTraffic() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    let third = t.nextSocket()
    t.socket.drop()
    t.session.setLocation(school)
    second.deferTextWriteCompletion = true
    second.open()
    resumed(second)
    XCTAssertEqual(second.types.filter { $0 == "location" }.count, 1)
    second.say(["type": "transcript", "who": "larry", "text": "Still here after the drop."])
    second.completeTextWrite(error: Boom("write failed"))
    second.speak()
    second.drop()
    third.open()
    resumed(third)
    let locations = third.frames.filter { $0["type"] as? String == "location" }
    XCTAssertEqual(locations.count, 1)
    XCTAssertEqual(locations.first?["lat"] as? Double, 47.7)
  }

  func testRestartClosesThePendingSocketAndStartsAnOrdinaryCall() {
    let t = CallHarness(diagnostics: true)
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    t.session.restart()
    XCTAssertEqual(second.types, ["resume"])
    XCTAssertTrue(second.closed)
    fresh.open()
    XCTAssertEqual(fresh.types, ["start"])
  }

  func testFirstBufferWatchWaitsForResume() {
    let t = CallHarness()
    goLiveResumable(t, withMic: false)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    t.audio.mic(value: 0.1)
    XCTAssertTrue(second.binaries.isEmpty)
    t.clock.advance(1_999)
    XCTAssertTrue(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.audio.restarts, 0)
    resumed(second)
    t.clock.advance(1_499)
    XCTAssertEqual(t.audio.restarts, 0)
    t.clock.advance(1)
    XCTAssertEqual(t.audio.restarts, 1)
  }

  func testReplayCaptionsDoNotTriggerAnAudioReportAndTheWatchResumesAfterPCM() {
    let t = CallHarness()
    goLiveResumable(t)
    t.socket.speak()
    let retries = (0..<6).map { _ in t.nextSocket() }
    t.socket.drop()
    t.clock.advance(10_000)
    guard let second = retries.last else { return XCTFail("Expected a retry socket") }
    second.open()
    resumed(second)
    t.clock.advance(4_999)
    second.say(["type": "transcript", "who": "larry", "text": "A held reply"])
    t.clock.advance(1)
    XCTAssertEqual(t.texts.last, "larry:A held reply")
    XCTAssertNil(t.session.snapshot.problem)
    XCTAssertFalse(CallEventLog.hadTrouble(t.events.map { CallEvent(t: 0, type: $0.0, fields: $0.1) }))

    second.speak()
    t.clock.advance(9_999)
    second.say(["type": "transcript", "who": "larry", "text": "A new reply"])
    t.clock.advance(1)
    XCTAssertEqual(t.session.snapshot.problem, CallWatchdog.audioNotArriving)
    XCTAssertTrue(CallEventLog.hadTrouble(t.events.map { CallEvent(t: 0, type: $0.0, fields: $0.1) }))
  }

  func testAResumableDropLogsSocketTiming() {
    let t = CallHarness()
    goLiveResumable(t)
    t.clock.advance(1_000)
    t.socket.speak()
    t.clock.advance(100)
    t.nextSocket()
    t.socket.drop()
    let loss = t.last("call_socket")
    XCTAssertEqual(loss?["action"] as? String, "lost")
    XCTAssertEqual(loss?["since_rx_ms"] as? Double, 100)
    XCTAssertEqual(loss?["since_tx_ms"] as? Double, 1_100)
    XCTAssertEqual(loss?["live_ms"] as? Double, 1_100)
  }

  func testOldProbeAndSilentBuffersCannotSpendTheMicRestartDuringResume() {
    let t = CallHarness()
    goLiveResumable(t)
    let oldToken = t.socket.frames.last?["token"] as? Int
    XCTAssertNotNil(oldToken)
    for _ in 0..<3 { t.nextSocket() }
    t.socket.drop()
    for _ in 0..<10 { t.audio.mic() }
    t.clock.advance(5_000)
    XCTAssertEqual(t.audio.restarts, 0)
    let retry = t.sockets[3]
    retry.open()
    resumed(retry)
    t.audio.mic(value: 0.1)
    XCTAssertEqual(retry.types.last, "mic_probe")
    XCTAssertNotEqual(retry.frames.last?["token"] as? Int, oldToken)
    t.clock.advance(5_000)
    XCTAssertEqual(t.audio.restarts, 1)
  }

  func testAnUnknownReplyFlagAndAnOmittedTokenPreserveTheConversation() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    second.say(["type": "ready", "session": "s1", "resumed": true, "transport": "websocket"])
    XCTAssertFalse(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.last("call_resume")?["last_reply_complete"] as? String, "unknown")
    XCTAssertFalse(t.texts.contains("note:Larry was cut off"))
    let third = t.nextSocket()
    second.drop()
    third.open()
    XCTAssertEqual(third.frames.first?["token"] as? String, "tok-1")
  }

  func testOnlyExplicitWebSocketResumeForThePendingSessionIsAccepted() {
    let mismatches: [[String: Any]] = [
      ["session": "wrong"], ["session": NSNull()], ["resumed": 1], ["resumed": NSNull()],
      ["transport": "webrtc"], ["transport": NSNull()],
    ]
    for mismatch in mismatches {
      let t = CallHarness()
      goLiveResumable(t)
      let second = t.nextSocket()
      t.socket.drop()
      second.open()
      let retry = t.nextSocket()
      let ready: [String: Any] = ["type": "ready", "session": "s1", "resumed": true, "transport": "websocket"]
      second.say(ready.merging(mismatch) { _, replacement in replacement })
      XCTAssertTrue(t.session.snapshot.reconnecting, "\(mismatch)")
      XCTAssertEqual(t.session.snapshot.state, .live)
      XCTAssertEqual(t.connects.count, 2)
      XCTAssertEqual(second.types, ["resume"])
      t.clock.advance(2_000)
      XCTAssertTrue(second.closed)
      retry.open()
      XCTAssertEqual(retry.types, ["resume"])
      resumed(retry)
      XCTAssertFalse(t.session.snapshot.reconnecting)
    }
  }

  // MARK: story 1811

  func testRefusalCarriesTheMicHoldUntilTheAppCanPrepareAudio() {
    for entersWhileDialing in [false, true] {
      let t = CallHarness()
      t.appState = "background"
      t.audio.startMicError = Boom("microphone unavailable while locked")
      // A held call takes the usual stop and prepare even with the engine's tap reading live (el3k).
      t.audio.liveness = CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 0)
      goLiveResumable(t, withMic: false)
      let heldSince = t.session.snapshot.heldSince
      XCTAssertNotNil(heldSince)
      t.clock.advance(2_000)
      let second = t.nextSocket()
      t.socket.drop()
      second.open()
      let fresh = t.nextSocket()
      second.say(["type": "error", "code": "resume_failed"])
      XCTAssertEqual(t.session.snapshot.state, .connecting)
      XCTAssertEqual(t.session.snapshot.heldSince, heldSince)
      XCTAssertEqual(t.notices, [.post])
      XCTAssertEqual(t.audio.stops, 1)
      if entersWhileDialing {
        t.appState = "active"
        t.audio.startMicError = nil
        t.session.appBecameActive()
      }
      XCTAssertEqual(t.audio.calls, ["prepare", "startMic"])
      fresh.open()
      fresh.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2"])
      if !entersWhileDialing {
        XCTAssertEqual(t.session.snapshot.heldSince, heldSince)
        XCTAssertEqual(t.notices, [.post])
        XCTAssertEqual(t.audio.calls, ["prepare", "startMic"])
        t.appState = "active"
        t.audio.startMicError = nil
        t.session.appBecameActive()
      }
      XCTAssertFalse(t.session.snapshot.held)
      XCTAssertEqual(t.notices, [.post, .remove])
      XCTAssertEqual(t.audio.calls, ["prepare", "startMic", "prepare", "startMic"])
      t.audio.mic(value: 0.1)
      XCTAssertEqual(fresh.binaries.count, 1)
    }
  }

  func testTheOriginalMicHoldTimesOutEvenWhileTheFreshCallDials() {
    let t = CallHarness()
    t.appState = "background"
    t.audio.startMicError = Boom("microphone unavailable while locked")
    goLiveResumable(t, withMic: false)
    t.clock.advance(CallHold.ceilingMs - 1_000)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed"])
    fresh.open()
    t.clock.advance(1_000)
    XCTAssertEqual(t.session.snapshot.endedReason, CallHold.timedOut)
    XCTAssertEqual(t.notices, [.post, .remove])
    XCTAssertEqual(fresh.types, ["start"])
    XCTAssertTrue(fresh.closed)
  }

  func testABufferWithNoCaptureTimeAfterAResumeIsSent() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    resumed(second)
    t.audio.onBuffer?([Float](repeating: 0.3, count: 480), 48000, nil)
    XCTAssertEqual(second.binaries.count, 1, "a buffer the engine could not time is sent, never dropped")
  }

  func testARefusedResumesFreshCallSendsItsMicAsAnOrdinaryCallDoes() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed", "message": "no such session"])
    fresh.open()
    fresh.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2"])
    t.audio.onBuffer?([Float](repeating: 0.3, count: 480), 48000, nil)
    t.audio.mic(value: 0.3)
    XCTAssertEqual(fresh.binaries.count, 2)
  }

  // MARK: a refusal keeps a live tap's audio (bead context-grabber-el3k)

  private func refuse(_ t: CallHarness, liveness: CallMicLiveness, appState: String = "background") -> FakeSocket {
    goLiveResumable(t)
    t.appState = appState  // the phone locked during the call
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    t.audio.liveness = liveness
    t.audio.calls.removeAll()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed", "message": "no such session"])
    return fresh
  }

  private func freshReady(_ fresh: FakeSocket) {
    fresh.open()
    fresh.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2"])
  }

  func testARefusalWithALiveTapKeepsTheRunningAudioForTheFreshCall() {
    let t = CallHarness()
    let fresh = refuse(t, liveness: CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 100))
    XCTAssertEqual(t.audio.stops, 0, "the running audio is not stopped")
    XCTAssertFalse(t.audio.calls.contains("prepare"), "nor started again, which a locked phone can refuse")
    XCTAssertEqual(t.connects.count, 3, "the fresh call dials at once")
    let refusal = t.events.last { $0.0 == "call_resume" && $0.1["action"] as? String == "refusal_audio" }?.1
    XCTAssertEqual(refusal?["kept"] as? Bool, true)
    XCTAssertEqual(refusal?["why"] as? String, "live")
    XCTAssertEqual(refusal?["last_buffer_ms"] as? Double, 100)
    let opened = t.audio.openedAt.count
    freshReady(fresh)
    XCTAssertEqual(t.audio.openedAt.count, opened + 1, "playback opens the ordinary way")
    XCTAssertEqual(t.audio.calls, ["startMic"], "and the mic too")
    // The kept tap kept capturing: a buffer from before ready that reaches the fresh call's listener late is not sent.
    t.audio.onBuffer?([Float](repeating: 0.3, count: 480), 48000, t.audio.micCaptureTime)
    XCTAssertEqual(fresh.binaries.count, 0)
    t.audio.mic(value: 0.3)
    XCTAssertEqual(fresh.binaries.count, 1, "audio captured once the fresh call is live is sent")
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back])
    XCTAssertTrue(t.texts.contains("note:Reconnected as a new call"))
    t.session.stop()
    XCTAssertEqual(t.audio.stops, 1, "hanging up the fresh call stops the audio")
  }

  func testARefusalWithADeadTapStartsTheFreshCallsAudioTheUsualWay() {
    for (liveness, why) in [
      (CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 5_000), "last buffer too old"),
      (CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: nil), "no buffer"),
      (CallMicLiveness(engineRunning: true, interrupted: true, lastBufferAgeMs: 100), "interrupted"),
      (CallMicLiveness(engineRunning: false, interrupted: false, lastBufferAgeMs: 100), "engine stopped"),
    ] {
      let t = CallHarness()
      let fresh = refuse(t, liveness: liveness)
      XCTAssertEqual(t.audio.stops, 1, why)
      XCTAssertEqual(t.audio.calls, ["prepare"], why)
      let refusal = t.events.last { $0.0 == "call_resume" && $0.1["action"] as? String == "refusal_audio" }?.1
      XCTAssertEqual(refusal?["kept"] as? Bool, false, why)
      XCTAssertEqual(refusal?["why"] as? String, why)
      freshReady(fresh)
      t.audio.mic(value: 0.3)
      XCTAssertEqual(fresh.binaries.count, 1, why)
    }
  }

  func testARefusalWithTheAppInFrontStartsTheFreshCallsAudioTheUsualWay() {
    let t = CallHarness()
    let fresh = refuse(
      t, liveness: CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 100), appState: "active")
    XCTAssertEqual(t.audio.stops, 1)
    XCTAssertEqual(t.audio.calls, ["prepare"])
    let refusal = t.events.last { $0.0 == "call_resume" && $0.1["action"] as? String == "refusal_audio" }?.1
    XCTAssertEqual(refusal?["kept"] as? Bool, false)
    XCTAssertEqual(refusal?["why"] as? String, "app in front")
    XCTAssertEqual(refusal?["mic"] as? String, "live")
    XCTAssertEqual(refusal?["app_state"] as? String, "active")
    freshReady(fresh)
    t.audio.mic(value: 0.3)
    XCTAssertEqual(fresh.binaries.count, 1)
  }

  func testAKeptFreshCallThatNeverGoesLiveStopsTheAudio() {
    let t = CallHarness()
    let fresh = refuse(t, liveness: CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 0))
    XCTAssertEqual(t.audio.stops, 0)
    fresh.open()
    fresh.drop()
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.audio.stops, 1)
  }

  func testAnOrdinaryCallStillPreparesAndStopsItsAudio() {
    let t = CallHarness()
    t.audio.liveness = CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 0)
    goLiveResumable(t)
    XCTAssertEqual(t.audio.calls.first, "prepare")
    t.session.stop()
    XCTAssertEqual(t.audio.stops, 1)
  }

  func testMicLivenessSaysWhy() {
    XCTAssertTrue(CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 2_000).live)
    XCTAssertFalse(CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 2_001).live)
    XCTAssertEqual(CallMicLiveness.unknown.why, "engine stopped")
  }

  // MARK: a handoff while a refusal's fresh call dials (bead context-grabber-a67i)

  func testAHandoffWhileTheFreshCallDialsKeepsTheRefusal() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    let redial = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed"])
    fresh.open()
    t.session.networkChanged()
    fresh.drop()  // the handoff takes the fresh call's socket before ready
    XCTAssertEqual(t.connects.count, 4, "the handoff redials")
    XCTAssertEqual(t.last("call_resume")?["action"] as? String, "fresh_redial")
    redial.open()
    redial.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s3"])
    XCTAssertEqual(t.session.snapshot.state, .live)
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back])
    XCTAssertTrue(t.texts.contains("note:Reconnected as a new call"))
  }

  func testAHandoffWhileAHeldFreshCallDialsKeepsTheMicHold() {
    let t = CallHarness()
    t.appState = "background"
    t.audio.startMicError = Boom("microphone unavailable while locked")
    goLiveResumable(t, withMic: false)
    let heldSince = t.session.snapshot.heldSince
    XCTAssertNotNil(heldSince)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    let redial = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed"])
    fresh.open()
    t.session.networkChanged()
    fresh.drop()
    XCTAssertEqual(t.session.snapshot.state, .connecting)
    XCTAssertEqual(t.session.snapshot.heldSince, heldSince, "the hold's deadline runs from the original")
    XCTAssertEqual(t.notices, [.post], "its notice stays")
    redial.open()
    redial.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s3"])
    XCTAssertTrue(t.texts.contains("note:Reconnected as a new call"))
  }

  func testAHandoffWhileAKeptFreshCallDialsKeepsTheRunningAudio() {
    let t = CallHarness()
    let fresh = refuse(t, liveness: CallMicLiveness(engineRunning: true, interrupted: false, lastBufferAgeMs: 100))
    let redial = t.nextSocket()
    fresh.open()
    t.session.networkChanged()
    fresh.drop()
    XCTAssertEqual(t.connects.count, 4, "the handoff redials")
    let redialed = t.last("call_resume")
    XCTAssertEqual(redialed?["action"] as? String, "fresh_redial")
    XCTAssertEqual(redialed?["audio_kept"] as? Bool, true)
    XCTAssertEqual(t.audio.stops, 0, "the running audio is not stopped across the redial")
    XCTAssertFalse(t.audio.calls.contains("prepare"), "nor started again, which a locked phone can refuse")
    let opened = t.audio.openedAt.count
    redial.open()
    redial.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s3"])
    XCTAssertEqual(t.session.snapshot.state, .live)
    XCTAssertEqual(t.audio.openedAt.count, opened + 1, "playback opens the ordinary way")
    XCTAssertEqual(t.audio.calls, ["startMic"], "and the mic too")
    t.audio.onBuffer?([Float](repeating: 0.3, count: 480), 48000, t.audio.micCaptureTime)
    XCTAssertEqual(redial.binaries.count, 0, "a buffer captured before ready is not sent")
    t.audio.mic(value: 0.3)
    XCTAssertEqual(redial.binaries.count, 1)
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back])
    XCTAssertTrue(t.texts.contains("note:Reconnected as a new call"))
    t.session.stop()
    XCTAssertEqual(t.audio.stops, 1)
  }

  func testAHandoffAfterTheFreshCallIsLiveIsAnOrdinaryRedial() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed"])
    let redial = t.nextSocket()
    fresh.open()
    fresh.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2"])  // no resume token
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back])
    t.session.networkChanged()
    fresh.drop()
    XCTAssertEqual(t.connects.count, 4, "the handoff redials")
    XCTAssertFalse(t.events.contains { $0.0 == "call_resume" && $0.1["action"] as? String == "fresh_redial" })
    redial.open()
    redial.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s3"])
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back], "no second back tone")
    let notes = t.events.filter { $0.0 == "call_caption" && $0.1["text"] as? String == "Reconnected as a new call" }
    XCTAssertEqual(notes.count, 1, "the redial adds no second new-call caption")
  }

  func testARefusedResumeStartsAFreshCallAndSaysSo() {
    let t = CallHarness()
    var card = LiveActivityCallTracker()
    t.session.onChange = { [unowned t] snap in
      card.update(snap, now: t.clock.now / 1_000) { UUID().uuidString }
    }
    goLiveResumable(t)
    t.socket.say(["type": "call_thread", "thread": "old-thread"])
    let originalCard = card.call
    t.clock.advance(1_000)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed", "message": "no such session"])
    XCTAssertEqual(t.session.snapshot.state, .connecting, "a fresh call at once")
    XCTAssertNil(t.session.snapshot.thread)
    XCTAssertEqual(card.call, originalCard)
    XCTAssertEqual(t.audio.cues, [.reconnecting])
    XCTAssertEqual(t.audio.stops, 1)
    XCTAssertEqual(t.audio.calls, ["prepare", "startMic", "prepare"])
    fresh.open()
    XCTAssertEqual(fresh.types.first, "start")
    fresh.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s2", "resume_token": "tok-9"])
    XCTAssertEqual(t.session.snapshot.state, .live)
    XCTAssertNil(t.session.snapshot.thread)
    XCTAssertEqual(card.call, originalCard)
    XCTAssertTrue(t.texts.contains("note:Reconnected as a new call"), "\(t.texts)")
    XCTAssertEqual(t.audio.cues, [.reconnecting, .back])
    XCTAssertFalse(t.session.snapshot.reconnecting)
    XCTAssertEqual(t.audio.calls, ["prepare", "startMic", "prepare", "startMic"])
    fresh.say(["type": "call_thread", "thread": "new-thread"])
    XCTAssertEqual(t.session.snapshot.thread, "new-thread")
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
    XCTAssertEqual(t.audio.stops, 2)
    XCTAssertEqual(t.texts.filter { $0 == "note:Reconnected as a new call" }.count, 1)
  }

  func testARedirectedFreshStartEndsWithTheRefusalStatus() {
    let t = CallHarness()
    goLiveResumable(t)
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    let fresh = t.nextSocket()
    second.say(["type": "error", "code": "resume_failed"])
    fresh.drop("Cockpit redirect refused (HTTP 307)")
    XCTAssertTrue(fresh.types.isEmpty)
    XCTAssertEqual(t.session.snapshot.endedReason, "Cockpit redirect refused (HTTP 307)")
    XCTAssertEqual(t.audio.stops, 2)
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
