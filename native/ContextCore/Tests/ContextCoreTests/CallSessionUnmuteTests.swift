import XCTest

@testable import ContextCore

/// Story 1829 (#1698): after the call's one reset, zeros lift the mutes once before the screen says the silence.
final class CallSessionUnmuteTests: XCTestCase {
  private func zeros(_ t: CallHarness, _ n: Int = CallSession.zeroBuffersBeforeRearm) {
    for _ in 0..<n { t.audio.mic(480) }
  }

  private func heals(_ t: CallHarness, _ action: String) -> [[String: Any]] {
    t.events.filter { $0.0 == "call_heal" && $0.1["action"] as? String == action }.map(\.1)
  }

  /// 03bf and 159b: zeros past the reset with a mute held. The mute is lifted with no second reset, and the silence
  /// is said only once the lift's 4 s have passed.
  func testAHeldMuteIsLiftedOnceAfterTheResetBeforeTheSilenceIsSaid() throws {
    let t = CallHarness()
    t.audio.vpInputMuted = true
    t.goLive()
    zeros(t)  // the reset
    zeros(t)  // still zeros: lift
    XCTAssertEqual(t.audio.restarts, 1, "lifting the mutes is not a reset")
    XCTAssertEqual(t.audio.lifts, [CallReopenRules.Unmute(voiceProcessingInput: true)])
    XCTAssertNil(t.session.snapshot.problem, "the lift gets its time before the silence is said")
    let line = try XCTUnwrap(heals(t, "unmute").first)
    XCTAssertEqual(line["lifted"] as? String, "vp_input")
    XCTAssertEqual(line["before_vp_input_muted"] as? Bool, true)
    XCTAssertEqual(line["after_vp_input_muted"] as? Bool, false)
    XCTAssertEqual(line["callkit"] as? String, "off")
    t.clock.advance(CallReopenRules.unmuteGraceMs)
    zeros(t)
    XCTAssertEqual(t.session.snapshot.problem, CallSession.micSilent)
    zeros(t)
    XCTAssertEqual(t.audio.lifts.count, 1, "once per call")
    XCTAssertEqual(t.audio.restarts, 1)
  }

  func testARefusedLiftIsLoggedAsAnError() throws {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.audio.liftRefusal = "app input: refused (OSStatus 1)"
    t.goLive()
    zeros(t)
    zeros(t)
    let line = try XCTUnwrap(heals(t, "unmute").first)
    XCTAssertEqual(line["after_message"] as? String, "app input: refused (OSStatus 1)")
    XCTAssertEqual(line["after_app_input_muted"] as? Bool, true)
    let error = try XCTUnwrap(t.events.first { $0.0 == "error" && $0.1["where"] as? String == "call_heal_unmute" })
    XCTAssertEqual(error.1["message"] as? String, "app input: refused (OSStatus 1)")
  }

  func testAHeldMuteThatLiftsLogsNoError() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.goLive()
    zeros(t)
    zeros(t)
    XCTAssertFalse(heals(t, "unmute").isEmpty)
    XCTAssertFalse(t.events.contains { $0.0 == "error" })
  }

  func testSoundAfterTheLiftIsAudioBack() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.goLive()
    zeros(t)
    zeros(t)
    t.audio.mic(480, value: 0.2)
    XCTAssertNil(t.session.snapshot.problem)
    XCTAssertEqual(t.events.last { $0.0 == "call_mic" }?.1["action"] as? String, "audio_back")
  }

  func testNeverLiftsWhenIgorMuted() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.callKit = true
    t.goLive()
    t.session.setMuted(true)
    zeros(t)
    zeros(t)
    XCTAssertEqual(t.audio.lifts, [], "his mute wins")
    XCTAssertEqual(t.callKitUnmutes, 0)
    XCTAssertTrue(heals(t, "unmute").isEmpty)
  }

  func testACallKitCallAsksTheIPhoneToUnmute() {
    let t = CallHarness()
    t.callKit = true
    t.goLive()
    zeros(t)
    zeros(t)
    XCTAssertEqual(t.callKitUnmutes, 1)
    XCTAssertEqual(heals(t, "unmute").first?["lifted"] as? String, "callkit")
    XCTAssertEqual(heals(t, "unmute").first?["callkit"] as? String, "on")
    XCTAssertNil(t.session.snapshot.problem)
  }

  func testAnOrdinaryCallNeverAsksTheIPhone() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.goLive()
    zeros(t)
    zeros(t)
    XCTAssertEqual(t.callKitUnmutes, 0)
  }

  /// Nothing held and no iPhone call: nothing to lift, so the silence is said at once, as before, and the log says so.
  func testNothingHeldSaysTheSilenceAtOnce() {
    let t = CallHarness()
    t.goLive()
    zeros(t)
    zeros(t)
    XCTAssertEqual(heals(t, "unmute").first?["lifted"] as? String, "none")
    XCTAssertEqual(t.session.snapshot.problem, CallSession.micSilent)
  }

  /// The lift never fights the one reset: before the reset, zeros reset; the lift waits for the reset to be spent.
  func testZerosBeforeTheResetResetRatherThanLift() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.goLive()
    zeros(t)
    XCTAssertEqual(t.audio.restarts, 1)
    XCTAssertEqual(t.audio.lifts, [])
  }

  /// Story 1830.
  func testCallStartSaysWhetherTheCallIsOnTheIPhoneScreen() {
    let off = CallHarness()
    off.goLive()
    XCTAssertEqual(off.last("call_start")?["callkit"] as? String, "off")
    let on = CallHarness()
    on.callKit = true
    on.goLive()
    XCTAssertEqual(on.last("call_start")?["callkit"] as? String, "on")
  }

  func testARedialSaysCallKitAgain() {
    let t = CallHarness()
    t.callKit = true
    t.goLive()
    t.nextSocket()
    t.clock.advance(CallSession.firstFrameMs)  // reset
    t.clock.advance(CallSession.firstFrameMs)  // redial
    let starts = t.events.filter { $0.0 == "call_start" }.map { $0.1["callkit"] as? String }
    XCTAssertEqual(starts, ["on", "on"])
  }

  // MARK: the audio answers after a hop, as the real engine's queue does

  private func liftPending(_ t: CallHarness) {
    t.audio.deferLift = true
    t.goLive()
    zeros(t)
    zeros(t)
    XCTAssertNotNil(t.audio.pendingLift)
  }

  func testZerosDuringTheHopSayNothing() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    liftPending(t)
    zeros(t, 30)
    XCTAssertNil(t.session.snapshot.problem, "the lift's answer is waited for")
    XCTAssertEqual(t.audio.lifts.count, 1)
    t.audio.pendingLift?()
    XCTAssertNil(t.session.snapshot.problem, "the lift's grace starts from its answer")
    t.clock.advance(CallReopenRules.unmuteGraceMs)
    zeros(t)
    XCTAssertEqual(t.session.snapshot.problem, CallSession.micSilent)
  }

  func testIgorMutingDuringTheHopStopsTheIPhoneUnmute() {
    let t = CallHarness()
    t.callKit = true
    liftPending(t)
    t.session.setMuted(true)
    t.audio.pendingLift?()
    XCTAssertEqual(t.callKitUnmutes, 0, "his mute wins")
    XCTAssertEqual(heals(t, "unmute").first?["lifted"] as? String, "none")
  }

  func testSoundDuringTheHopLeavesNothingToSay() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    liftPending(t)
    t.audio.mic(480, value: 0.2)
    t.audio.pendingLift?()
    zeros(t, 3)
    XCTAssertNil(t.session.snapshot.problem)
    XCTAssertEqual(heals(t, "unmute").count, 1, "the line is still logged")
  }

  func testAnAnswerAfterTheHangUpIsIgnored() {
    let t = CallHarness()
    t.callKit = true
    liftPending(t)
    t.session.stop()
    let before = t.events.count
    t.audio.pendingLift?()
    XCTAssertEqual(t.events.count, before)
    XCTAssertEqual(t.callKitUnmutes, 0)
  }

  // MARK: the lift's grace (159b came back 3.4 s after Igor's Unmute)

  /// A recovery as slow as 159b's (3.4 s) never shows the silence; zeros at 4 s do.
  func testTheLiftGetsFourSecondsBeforeTheSilenceIsSaid() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.goLive()
    zeros(t)  // the reset
    zeros(t)  // the lift
    t.clock.advance(3_400)
    zeros(t, 34)
    XCTAssertNil(t.session.snapshot.problem, "3.4 s after the lift: still its time")
    t.clock.advance(600)
    zeros(t, 1)
    XCTAssertEqual(t.session.snapshot.problem, CallSession.micSilent, "4 s after the lift, zeros are said")
  }

  func testSoundWithinTheGraceNeverShowsTheSilence() {
    let t = CallHarness()
    t.audio.appInputMuted = true
    t.goLive()
    zeros(t)
    zeros(t)
    t.clock.advance(3_400)
    zeros(t)
    t.audio.mic(480, value: 0.2)
    XCTAssertNil(t.session.snapshot.problem)
    XCTAssertFalse(t.events.contains { $0.0 == "call_problem" && ($0.1["problem"] as? String ?? "") != "" })
  }

  // MARK: bead context-grabber-xb4i — Igor's Mute on its way to the iPhone

  /// He tapped Mute on the iPhone's call screen; the iPhone hasn't carried it out. The lift waits, says so once, and
  /// once the Mute lands (the call muted) leaves it: the iPhone is never asked to unmute.
  func testALiftWaitsForAMuteOnItsWayAndThenLeavesIt() {
    let t = CallHarness()
    t.callKit = true
    t.goLive()
    zeros(t)  // the reset
    t.muteRequestAgeMs = 40
    zeros(t, 20)
    XCTAssertEqual(t.audio.lifts, [], "nothing lifted while his Mute is on its way")
    XCTAssertEqual(heals(t, "unmute_wait").count, 1, "the wait is said once")
    XCTAssertNil(t.session.snapshot.problem, "the silence waits too")
    t.muteRequestAgeMs = nil
    t.session.setMuted(true)  // the iPhone carried it out
    zeros(t)
    XCTAssertEqual(t.audio.lifts, [])
    XCTAssertEqual(t.callKitUnmutes, 0)
  }

  /// A Mute that never lands stops holding the lift after 2 s.
  func testAMuteThatNeverLandsStopsHoldingTheLift() {
    let t = CallHarness()
    t.callKit = true
    t.goLive()
    zeros(t)
    t.muteRequestAgeMs = CallReopenRules.muteSettleMs
    zeros(t)
    XCTAssertEqual(t.audio.lifts.count, 1)
  }

  /// His Mute went out while the audio read the mutes: the iPhone isn't asked to unmute behind it.
  func testAMuteSentDuringTheHopStopsTheIPhoneUnmute() {
    let t = CallHarness()
    t.callKit = true
    liftPending(t)
    t.muteRequestAgeMs = 10
    t.audio.pendingLift?()
    XCTAssertEqual(t.callKitUnmutes, 0)
    XCTAssertEqual(heals(t, "unmute").first?["lifted"] as? String, "none")
  }
}
