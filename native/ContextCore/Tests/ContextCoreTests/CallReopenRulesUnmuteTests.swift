import XCTest

@testable import ContextCore

/// Story 1829 (#1698): a mic still exact zeros after the call's one reset has its mutes lifted once, never Igor's own.
final class CallReopenRulesUnmuteTests: XCTestCase {
  typealias R = CallReopenRules

  func testLiftsOnlyOnceTheResetIsSpent() {
    XCTAssertEqual(R.lift(restartSpent: false, alreadyTried: false, muted: false, onHold: false), .no, "reset first")
    XCTAssertEqual(R.lift(restartSpent: true, alreadyTried: false, muted: false, onHold: false), .lift)
  }

  func testLiftsOncePerCall() {
    XCTAssertEqual(R.lift(restartSpent: true, alreadyTried: true, muted: false, onHold: false), .no)
  }

  func testNeverLiftsWhenIgorMutedOrTheCallIsOnHold() {
    XCTAssertEqual(R.lift(restartSpent: true, alreadyTried: false, muted: true, onHold: false), .no)
    XCTAssertEqual(R.lift(restartSpent: true, alreadyTried: false, muted: false, onHold: true), .no)
  }

  func testLiftsTheMutesTheAudioReadsAsHeld() {
    XCTAssertEqual(
      R.unmute(appInputMuted: true, vpInputMuted: false, callKit: false, muted: false),
      R.Unmute(appInput: true))
    XCTAssertEqual(
      R.unmute(appInputMuted: false, vpInputMuted: true, callKit: false, muted: false),
      R.Unmute(voiceProcessingInput: true))
    XCTAssertEqual(
      R.unmute(appInputMuted: true, vpInputMuted: true, callKit: true, muted: false).logValue,
      "app_input,vp_input,callkit")
  }

  /// 159b: whatever the flags say, a call on the iPhone's call screen asks the iPhone to unmute, as Igor's tap did.
  func testACallKitCallAsksTheIPhoneEvenWithNoFlagHeld() {
    XCTAssertEqual(
      R.unmute(appInputMuted: false, vpInputMuted: false, callKit: true, muted: false), R.Unmute(callKit: true))
  }

  func testNothingHeldOffTheIPhoneScreenIsEmpty() {
    let none = R.unmute(appInputMuted: false, vpInputMuted: nil, callKit: false, muted: false)
    XCTAssertTrue(none.isEmpty)
    XCTAssertEqual(none.logValue, "none")
  }

  func testIgorsMuteWinsOverEveryHeldMute() {
    XCTAssertTrue(R.unmute(appInputMuted: true, vpInputMuted: true, callKit: true, muted: true).isEmpty)
  }

  /// 159b's voice came back 3.4 s after Igor's Unmute: the grace is 4 s, and nothing lifted means no grace.
  func testTheSilenceWaitsFourSecondsAfterALift() {
    XCTAssertEqual(R.unmuteGraceMs, 4_000)
    XCTAssertFalse(R.saysSilence(msSinceLift: 1_000))
    XCTAssertFalse(R.saysSilence(msSinceLift: 3_400))
    XCTAssertTrue(R.saysSilence(msSinceLift: 4_000))
    XCTAssertTrue(R.saysSilence(msSinceLift: nil))
  }

  // MARK: bead context-grabber-xb4i — a Mute on its way to the iPhone

  /// Igor tapped Mute on an iPhone-call-screen call and the iPhone hasn't carried it out yet: the app still reads
  /// unmuted, but the lift waits rather than queue an unmute behind his Mute.
  func testALiftWaitsWhileAMuteIsOnItsWayToTheIPhone() {
    XCTAssertEqual(
      R.lift(restartSpent: true, alreadyTried: false, muted: false, onHold: false, muteRequestAgeMs: 40), .wait)
  }

  /// Once it has landed the call is muted, and the look again leaves it.
  func testOnceTheMuteLandsTheLiftLeavesIt() {
    XCTAssertEqual(
      R.lift(restartSpent: true, alreadyTried: false, muted: true, onHold: false, muteRequestAgeMs: nil), .no)
  }

  /// A request that never landed stops counting after 2 s, so the silence is never held off for good.
  func testAMuteRequestThatNeverLandsStopsHoldingTheLift() {
    XCTAssertEqual(
      R.lift(restartSpent: true, alreadyTried: false, muted: false, onHold: false, muteRequestAgeMs: R.muteSettleMs),
      .lift)
  }

  func testTheIPhoneIsNotAskedToUnmuteWhileAMuteIsOnItsWay() {
    let callKit = R.Unmute(callKit: true)
    XCTAssertFalse(R.asksCallKit(callKit, muted: false, muteRequestAgeMs: 40))
    XCTAssertFalse(R.asksCallKit(callKit, muted: true, muteRequestAgeMs: nil))
    XCTAssertTrue(R.asksCallKit(callKit, muted: false, muteRequestAgeMs: nil))
    XCTAssertFalse(R.asksCallKit(R.Unmute(appInput: true), muted: false, muteRequestAgeMs: nil))
  }
}
