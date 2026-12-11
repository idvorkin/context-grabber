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
  /// is said only a second of zeros later.
  func testAHeldMuteIsLiftedOnceAfterTheResetBeforeTheSilenceIsSaid() throws {
    let t = CallHarness()
    t.audio.vpInputMuted = true
    t.goLive()
    zeros(t)  // the reset
    zeros(t)  // still zeros: lift
    XCTAssertEqual(t.audio.restarts, 1, "lifting the mutes is not a reset")
    XCTAssertEqual(t.audio.lifts, [CallReopenRules.Unmute(voiceProcessingInput: true)])
    XCTAssertNil(t.session.snapshot.problem, "the lift gets its second before the silence is said")
    let line = try XCTUnwrap(heals(t, "unmute").first)
    XCTAssertEqual(line["lifted"] as? String, "vp_input")
    XCTAssertEqual(line["before_vp_input_muted"] as? Bool, true)
    XCTAssertEqual(line["after_vp_input_muted"] as? Bool, false)
    XCTAssertEqual(line["callkit"] as? String, "off")
    zeros(t)
    XCTAssertEqual(t.session.snapshot.problem, CallSession.micSilent)
    zeros(t)
    XCTAssertEqual(t.audio.lifts.count, 1, "once per call")
    XCTAssertEqual(t.audio.restarts, 1)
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
}
