import XCTest

@testable import ContextCore

/// Story 1829 (#1698): a mic still exact zeros after the call's one reset has its mutes lifted once, never Igor's own.
final class CallReopenRulesUnmuteTests: XCTestCase {
  typealias R = CallReopenRules

  func testLiftsOnlyOnceTheResetIsSpent() {
    XCTAssertFalse(R.liftsMutes(restartSpent: false, alreadyTried: false, muted: false, onHold: false), "reset first")
    XCTAssertTrue(R.liftsMutes(restartSpent: true, alreadyTried: false, muted: false, onHold: false))
  }

  func testLiftsOncePerCall() {
    XCTAssertFalse(R.liftsMutes(restartSpent: true, alreadyTried: true, muted: false, onHold: false))
  }

  func testNeverLiftsWhenIgorMutedOrTheCallIsOnHold() {
    XCTAssertFalse(R.liftsMutes(restartSpent: true, alreadyTried: false, muted: true, onHold: false))
    XCTAssertFalse(R.liftsMutes(restartSpent: true, alreadyTried: false, muted: false, onHold: true))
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
}
