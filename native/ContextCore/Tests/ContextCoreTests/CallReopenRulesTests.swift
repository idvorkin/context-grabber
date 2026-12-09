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
      if R.reopenDeferred(micWaiting: micWaiting(at: now), retryPending: false, healGaveUp: false) != nil {
        return .ignore
      }
      return R.onConfigurationChange(
        engineRunning: engineRunning, msSinceBuild: now - builtAt, msSinceOwnStart: startedAt.map { now - $0 })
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

  func testEveryReopenTriggerLeavesTheAudioToTheHealHoldingIt() {
    XCTAssertNil(R.reopenDeferred(micWaiting: false, retryPending: false, healGaveUp: false))
    XCTAssertEqual(R.reopenDeferred(micWaiting: true, retryPending: false, healGaveUp: false), .micWait)
    XCTAssertEqual(R.reopenDeferred(micWaiting: false, retryPending: true, healGaveUp: false), .retryPending)
    XCTAssertEqual(R.reopenDeferred(micWaiting: false, retryPending: false, healGaveUp: true), .audioGone)
    XCTAssertEqual(R.reopenDeferred(micWaiting: true, retryPending: true, healGaveUp: true), .audioGone)
  }

  /// After a give-up the automatic triggers (the configuration change and its recheck, the watchdog's clock,
  /// output-stall and silent-mixer heals, a media reset) stay silent, but a real device event still reopens the audio
  /// once and ends the give-up, so Igor is never locked out (the coordinator's requirement on #1698). The events come
  /// from iOS: a device came (`new_device`) or went (`device_gone`), or a pick moved the live microphone.
  func testAfterAGiveUpOnlyADeviceEventReopensAndOnlyOnce() {
    let usb = "AppleUSBAudioEngine:S70-RX-C:3"
    let airPods = "AirPods-uid"
    var gaveUp = true
    var reopening = false
    var reopens = 0
    func trigger(deviceEvent: Bool) {
      guard
        R.reopenDeferred(micWaiting: reopening, retryPending: false, healGaveUp: gaveUp, deviceEvent: deviceEvent)
          == nil
      else { return }
      reopens += 1
      gaveUp = false
      reopening = true
    }
    for _ in ["engine configuration change", "recheck", "clock", "output stall", "silent mixer", "media reset"] {
      trigger(deviceEvent: false)
    }
    XCTAssertEqual(reopens, 0, "the automatic triggers stay silent after the heal gave up")
    XCTAssertTrue(R.isDeviceEvent(reason: "configuration", liveInput: usb, inputAtGiveUp: airPods), "a pick")
    XCTAssertTrue(R.isDeviceEvent(reason: "new_device", liveInput: airPods, inputAtGiveUp: airPods))
    XCTAssertTrue(R.isDeviceEvent(reason: "device_gone", liveInput: airPods, inputAtGiveUp: airPods))
    XCTAssertFalse(R.isDeviceEvent(reason: "configuration", liveInput: airPods, inputAtGiveUp: airPods))
    trigger(deviceEvent: true)
    trigger(deviceEvent: true)
    XCTAssertEqual(reopens, 1, "a device event reopens once, ends the give-up, and its reopen holds the audio")
    XCTAssertFalse(gaveUp)
  }

  /// After a give-up with the USB mic live but silent, Igor picks the USB mic again in the devices line (or Larry
  /// sets it): the live input does not change and iOS may report no new device, yet the pick is how he retries, so
  /// it reopens the audio once (the coordinator's "a give-up never locks Igor out").
  func testAfterAGiveUpPickingTheLiveMicAgainReopensOnce() {
    let usb = "AppleUSBAudioEngine:S70-RX-C:3"
    var gaveUp = true
    var reopening = false
    var reopens = 0
    for _ in 0..<2 {
      let event = R.isDeviceEvent(picked: true, reason: nil, liveInput: usb, inputAtGiveUp: usb)
      guard
        R.reopenDeferred(micWaiting: reopening, retryPending: false, healGaveUp: gaveUp, deviceEvent: event) == nil
      else { continue }
      reopens += 1
      gaveUp = false
      reopening = true
    }
    XCTAssertEqual(reopens, 1, "the re-pick reopens once and its reopen then holds the audio")
    XCTAssertFalse(gaveUp)
  }

  /// Bead context-grabber-udpd: Larry's greeting is queued at the start of almost every call, just when a reopen
  /// waits for its microphone. The reopen's own start (1.3 s after its build) stops the engine, so the greeting is due
  /// on a clock that does not move and the watchdog finds the output stalled (`CallWatchdog.output`, checked twice a
  /// second, rebuilding at most every `reopenMinGapMs`). A heal then would cancel the wait that arms the microphone
  /// (and starts the engine) at 3 s, and reopen the audio a second time for one device change (story 1826).
  func testAGreetingQueuedDuringAMicWaitLeavesTheAudioToTheWait() {
    let startAt = 1_300.0
    let micReadyAt = 3_000.0
    var waitStartedAt = startAt
    var lastReopenAt = -CallWatchdog.reopenMinGapMs
    var rebuilds = 0
    var now = startAt
    while now < micReadyAt {
      let waiting = R.micReady(inputRate: 0, channels: 1, waitedMs: now - waitStartedAt) != .giveUp
      let stalled = now - startAt >= 1_000
      if stalled, now - lastReopenAt >= CallWatchdog.reopenMinGapMs {
        lastReopenAt = now
        if R.reopenDeferred(micWaiting: waiting, retryPending: false, healGaveUp: false) == nil {
          rebuilds += 1
          waitStartedAt = now + 1_300
        }
      }
      now += 500
    }
    XCTAssertEqual(rebuilds, 0, "the output-stall heal steps aside for the wait; its arm starts the engine")
    XCTAssertEqual(R.micReady(inputRate: 48_000, channels: 1, waitedMs: micReadyAt - waitStartedAt), .arm)
  }

  /// A microphone that never comes: the wait gives up and the heal's retries (`CallWatchdog.rebuildRetryMs`) run
  /// with no further wait. Each retry's playback start lands 1.3 s after its build and stops the engine with its own
  /// configuration change, which arrives after the retry's failure is handled; its recheck comes 1.5 s after the
  /// start unless the next retry replaced the engine first. The oracle is the intent: after giving up, the heal's
  /// retries run and the audio is gone, with no reopen by anything else. Before the rule a recheck that found the
  /// engine stopped (while the last retry was due, or after the heal gave up) reopened with a new wait, and the whole
  /// ladder ran again for the rest of the call.
  func testAMicThatNeverComesEndsTheHealInsteadOfLooping() {
    let retries = CallWatchdog.rebuildRetryMs
    var reopensByOthers = 0
    var attempt = 0
    var buildAt = 0.0
    var gaveUp = false
    while true {
      let startAt = buildAt + 1_300
      let retryAt: Double? = attempt < retries.count ? startAt + retries[attempt] : nil
      gaveUp = retryAt == nil
      func reopens(at now: Double) -> Bool {
        let pending = retryAt.map { now < $0 } ?? false
        if R.reopenDeferred(micWaiting: false, retryPending: pending, healGaveUp: gaveUp) != nil { return false }
        return R.onConfigurationChange(
          engineRunning: false, msSinceBuild: now - buildAt, msSinceOwnStart: now - startAt) == .rebuild
      }
      let changeAt = startAt + 100
      if reopens(at: changeAt) { reopensByOthers += 1 }
      if case .recheck(let afterMs) = R.onConfigurationChange(
        engineRunning: false, msSinceBuild: changeAt - buildAt, msSinceOwnStart: changeAt - startAt)
      {
        let recheckAt = changeAt + afterMs
        let replaced = retryAt.map { $0 <= recheckAt } ?? false
        if !replaced, reopens(at: recheckAt) { reopensByOthers += 1 }
      }
      guard let retryAt else { break }
      attempt += 1
      buildAt = retryAt
    }
    XCTAssertEqual(reopensByOthers, 0, "nothing reopens the audio while a retry is due or after the heal gave up")
    XCTAssertTrue(gaveUp, "the heal runs out and the call says its audio is gone")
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
