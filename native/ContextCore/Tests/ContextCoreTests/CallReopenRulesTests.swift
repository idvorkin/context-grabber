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

  /// The 05:28 sequence, replayed from the log: the reopen's engine start lands 1.3 s after its build, voice processing
  /// being slow, and the configuration change it raises stops the engine (AVAudioEngine stops before posting it). The
  /// microphone reads 0 Hz until 1.7 s into the reopen's wait for it; nothing starts the engine again until the wait
  /// arms the microphone. Every change is looked at again when it asks for a recheck, with the engine as it is then.
  /// Before stories 1826-1827 this rebuilt four times in six seconds; a recheck that rebuilds the stopped engine
  /// while the microphone is still being waited for would loop every 2.8 s.
  func testTheSelfSustainingLoopOfThe0528CallStops() {
    let micReadyAt = 3_000.0
    var builtAt = 0.0
    var startedAt: Double? = 1_300
    var engineRunning = false
    var micWaitStartedAt: Double? = 1_300
    var rebuilds = 0
    var armedAt: Double? = nil

    func rebuild(at now: Double) {
      rebuilds += 1
      builtAt = now
      startedAt = now + 1_300
      engineRunning = false
      micWaitStartedAt = now + 1_300
    }

    func micWaiting(at now: Double) -> Bool {
      guard let since = micWaitStartedAt, armedAt == nil else { return false }
      return R.micReady(inputRate: now >= micReadyAt ? 48_000 : 0, channels: 1, waitedMs: now - since) != .arm
        && now - since < R.micWaitMs
    }

    func decide(at now: Double) -> R.ConfigurationChange {
      R.onConfigurationChange(
        engineRunning: engineRunning, healPending: micWaiting(at: now), msSinceBuild: now - builtAt,
        msSinceOwnStart: startedAt.map { now - $0 })
    }

    // The engine's start at 1.3 s raises its change 0.1 s later, which has stopped it.
    var changeAt = 1_400.0
    for _ in 0..<4 {
      switch decide(at: changeAt) {
      case .ignore: break
      case .rebuild: rebuild(at: changeAt)
      case .recheck(let afterMs):
        if decide(at: changeAt + afterMs) == .rebuild { rebuild(at: changeAt + afterMs) }
      }
      changeAt = (startedAt ?? 0) + 100
    }
    var now = micWaitStartedAt ?? 0
    while micWaiting(at: now) { now += R.micPollMs }
    engineRunning = now >= micReadyAt
    if engineRunning { armedAt = now }

    XCTAssertEqual(rebuilds, 0, "the reopen's own start never reopens it again, and the mic wait is left to finish")
    XCTAssertNotNil(armedAt, "the microphone is armed once it reads input")
  }

  func testAChangeWhileTheMicIsAwaitedIsLeftToTheWait() {
    XCTAssertEqual(
      R.onConfigurationChange(engineRunning: false, healPending: true, msSinceBuild: 2_800, msSinceOwnStart: 1_500),
      .ignore, "the wait's arm starts the engine, and its giving up hands over to the heal")
  }

  /// A microphone that never comes: the wait gives up and the heal's retries (`CallWatchdog.rebuildRetryMs`) run
  /// with no further wait. Each retry's playback start lands 1.3 s after its build and stops the engine with its own
  /// configuration change; the mic then fails and the next retry is scheduled. A recheck that found that stopped
  /// engine while a retry was due rebuilt it with a new wait, dropping the heal's last retry, so the audio never gave
  /// up and rebuilt every few seconds for the rest of the call. The heal has to run out and say the audio is gone.
  func testAMicThatNeverComesEndsTheHealInsteadOfLooping() {
    let retries = CallWatchdog.rebuildRetryMs
    var reopensByRecheck = 0
    var attempt = 0
    var buildAt = 0.0
    var audioGone = false
    while !audioGone, reopensByRecheck == 0 {
      let startAt = buildAt + 1_300
      let failedAt = startAt
      let retryAt: Double? = attempt < retries.count ? failedAt + retries[attempt] : nil
      let changeAt = startAt + 100
      var check = R.onConfigurationChange(
        engineRunning: false, healPending: retryAt != nil, msSinceBuild: changeAt - buildAt,
        msSinceOwnStart: changeAt - startAt)
      if case .recheck(let afterMs) = check {
        let recheckAt = changeAt + afterMs
        if let retryAt, retryAt <= recheckAt {
          check = .ignore
        } else {
          check = R.onConfigurationChange(
            engineRunning: false, healPending: retryAt.map { recheckAt < $0 } ?? false,
            msSinceBuild: recheckAt - buildAt, msSinceOwnStart: recheckAt - startAt)
        }
      }
      if check == .rebuild, retryAt != nil { reopensByRecheck += 1 }
      guard let retryAt else {
        audioGone = true
        break
      }
      attempt += 1
      buildAt = retryAt
    }
    XCTAssertEqual(reopensByRecheck, 0, "a recheck never takes the audio from a heal whose retry is due")
    XCTAssertTrue(audioGone, "the heal runs out and the call says its audio is gone")
    XCTAssertEqual(attempt, retries.count)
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

  /// The rule reads the session's preferred input, which a pick in the devices line and Larry's set_input both set.
  func testAChosenMicIsAskedForAgainWhenTheReopenLeftIt() {
    XCTAssertEqual(R.inputToRestore(chosen: usb, live: airPods), usb)
  }

  func testNothingIsAskedForWhenTheChosenMicIsLiveOrNothingWasChosen() {
    XCTAssertNil(R.inputToRestore(chosen: usb, live: usb), "asking again would move the route for nothing")
    XCTAssertNil(R.inputToRestore(chosen: nil, live: airPods), "Automatic: iOS routes as it would")
  }
}
