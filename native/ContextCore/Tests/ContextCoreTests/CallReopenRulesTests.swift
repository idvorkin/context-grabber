import XCTest

@testable import ContextCore

/// Stories 1826-1828 (#1698): a device change reopens a call's audio once, waits for a microphone still switching
/// over, and keeps the microphone chosen for the call.
final class CallReopenRulesTests: XCTestCase {
  typealias R = CallReopenRules

  // MARK: story 1826 — the audio's own start is not another change

  func testARunningEngineIgnoresAConfigurationChange() {
    XCTAssertEqual(R.onConfigurationChange(engineRunning: true, msSinceBuild: 50, msSinceOwnStart: 10), .ignore)
  }

  /// 05:28: each engine start came 1.2-1.4 s after its build, so a window counted from the build alone (1 s) let the
  /// start's own change rebuild again, four times in six seconds.
  func testTheChangeAnEngineStartRaisesLateAfterItsBuildIsItsOwn() {
    let decision = R.onConfigurationChange(engineRunning: false, msSinceBuild: 1_400, msSinceOwnStart: 100)
    XCTAssertEqual(decision, .recheck(afterMs: 1_400), "looked at again when the window is over, not rebuilt now")
  }

  func testAChangeRightAfterTheBuildIsItsOwnToo() {
    XCTAssertEqual(
      R.onConfigurationChange(engineRunning: false, msSinceBuild: 300, msSinceOwnStart: nil),
      .recheck(afterMs: 1_200))
  }

  func testAStoppedEngineLongAfterItsOwnStartRebuildsOnce() {
    XCTAssertEqual(R.onConfigurationChange(engineRunning: false, msSinceBuild: 9_000, msSinceOwnStart: 7_500), .rebuild)
  }

  /// The 05:28 sequence, replayed: a rebuild every time the start's own change arrives would loop; with the rule, each
  /// own change is a recheck and only a stop found after the window rebuilds.
  func testTheSelfSustainingLoopOfThe0528CallStops() {
    var rebuilds = 0
    var builtAt = 0.0
    var startedAt: Double? = nil
    var now = 0.0
    for _ in 0..<4 {
      // Voice processing comes up slowly: the start lands 1.3 s after the build, and its change 0.1 s after that.
      startedAt = builtAt + 1_300
      now = startedAt! + 100
      if R.onConfigurationChange(engineRunning: false, msSinceBuild: now - builtAt, msSinceOwnStart: now - startedAt!)
        == .rebuild
      {
        rebuilds += 1
        builtAt = now
      }
    }
    XCTAssertEqual(rebuilds, 0, "the engine's own starts never rebuild it")
  }

  // MARK: story 1827 — a microphone still switching over is waited for

  func testAReadyMicIsArmed() {
    XCTAssertEqual(R.micReady(inputRate: 24_000, channels: 1, waitedMs: 0), .arm)
  }

  func testAMicReadingZeroHertzIsWaitedForUpToTwoSeconds() {
    XCTAssertEqual(R.micReady(inputRate: 0, channels: 1, waitedMs: 0), .wait(ms: 250))
    XCTAssertEqual(R.micReady(inputRate: 0, channels: 1, waitedMs: 1_900), .wait(ms: 100))
    XCTAssertEqual(R.micReady(inputRate: 48_000, channels: 1, waitedMs: 750), .arm, "armed the moment it is ready")
    XCTAssertEqual(R.micReady(inputRate: 0, channels: 1, waitedMs: 2_000), .giveUp)
  }

  func testAMicWithNoChannelsIsNotReady() {
    XCTAssertEqual(R.micReady(inputRate: 24_000, channels: 0, waitedMs: 0), .wait(ms: 250))
  }

  func testTheWaitPollsAtMostTwoSecondsInAll() {
    var waited = 0.0
    var polls = 0
    while case .wait(let ms) = R.micReady(inputRate: 0, channels: 1, waitedMs: waited) {
      waited += ms
      polls += 1
    }
    XCTAssertEqual(waited, R.micWaitMs)
    XCTAssertEqual(polls, 8)
  }

  // MARK: story 1828 — the category and the chosen microphone

  private let call = R.SessionShape(
    category: "AVAudioSessionCategoryPlayAndRecord", mode: "AVAudioSessionModeVoiceChat", options: 0x2C)

  func testAReopenLeavesAnUnchangedCategoryAlone() {
    XCTAssertFalse(R.setsCategory(current: call, wanted: call), "setting it again moved the route back to AirPods")
  }

  func testAReopenSetsTheCategoryWhenItDiffers() {
    var other = call
    other.mode = "AVAudioSessionModeDefault"
    XCTAssertTrue(R.setsCategory(current: other, wanted: call))
    other = call
    other.options = 0x1
    XCTAssertTrue(R.setsCategory(current: other, wanted: call))
    other = call
    other.category = "AVAudioSessionCategoryPlayback"
    XCTAssertTrue(R.setsCategory(current: other, wanted: call), "after the Gym Timer's playback session")
  }

  private let usb = "AppleUSBAudioEngine:S70-RX-C:3"
  private let airPods = "AirPods-uid"

  /// Igor's pick in the devices line and Larry's set_input both end as the session's preferred input, which is what
  /// the reopen reads: the same rule keeps either.
  func testAMicIgorChoseInTheDevicesLineIsAskedForAgainWhenTheReopenLeftIt() {
    let chosenInDevicesLine = usb
    XCTAssertEqual(R.inputToRestore(chosen: chosenInDevicesLine, live: airPods), usb)
  }

  func testAMicLarryChoseWithSetInputIsAskedForAgainWhenTheReopenLeftIt() {
    let chosenBySetInput = usb
    XCTAssertEqual(R.inputToRestore(chosen: chosenBySetInput, live: airPods), usb)
  }

  func testNothingIsAskedForWhenTheChosenMicIsLiveOrNothingWasChosen() {
    XCTAssertNil(R.inputToRestore(chosen: usb, live: usb), "asking again would move the route for nothing")
    XCTAssertNil(R.inputToRestore(chosen: nil, live: airPods), "Automatic: iOS routes as it would")
  }
}
