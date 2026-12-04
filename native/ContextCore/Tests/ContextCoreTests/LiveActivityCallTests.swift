import XCTest

@testable import ContextCore

/// Stories 1801–1807 (bead context-grabber-pdf5): the call on the Live Activity.
final class LiveActivityCallTests: XCTestCase {
  private var ids = 0
  private func newID() -> String {
    ids += 1
    return "call-\(ids)"
  }

  private func snap(_ state: CallState, reason: String? = nil, redialing: Bool = false, muted: Bool = false)
    -> CallSnapshot
  {
    var s = CallSnapshot()
    s.state = state
    s.endedReason = reason
    s.redialing = redialing
    s.muted = muted
    return s
  }

  private func timer(paused: Bool = false, finished: Bool = false) -> LiveActivityContent {
    let profile = TimerProfile(name: "2min", workTime: 120, restTime: 15, rounds: 4, prepTime: 10)
    var engine = TimerEngine(profile: profile)
    _ = engine.start(now: 0)
    _ = engine.tick(now: finished ? 10_000 : 175)
    if paused { engine.pause(now: 175) }
    return LiveActivityContent(timer: engine.state, profile: profile)!
  }

  private func breathing() -> LiveActivityContent {
    LiveActivityContent(
      breath: BreathPlan(breathSeconds: 8, sessionMinutes: 5), elapsed: 3, paused: false, finished: false)!
  }

  // MARK: the call's phases

  func testCallingThenLiveThenEnded() {
    var tracker = LiveActivityCallTracker()
    let calling = tracker.update(snap(.connecting), now: 100, newID: newID)
    XCTAssertEqual(calling?.phase, .calling)
    XCTAssertEqual(calling?.title, "Calling Larry…")
    let live = tracker.update(snap(.live), now: 103, newID: newID)
    XCTAssertEqual(live?.phase, .live(since: 103))
    XCTAssertEqual(live?.title, "Larry")
    XCTAssertEqual(tracker.update(snap(.live, muted: true), now: 110, newID: newID)?.detail, "Muted")
    let ended = tracker.update(snap(.ended, reason: CallProtocol.stopped), now: 103 + 754, newID: newID)
    XCTAssertEqual(ended?.phase, .ended(seconds: 754))
    XCTAssertEqual("\(ended!.title) · \(ended!.detail)", "Call ended · 12:34")
    XCTAssertEqual(calling?.id, ended?.id)
  }

  func testAFailedCallSaysSoThenClears() {
    var tracker = LiveActivityCallTracker()
    tracker.update(snap(.connecting), now: 100, newID: newID)
    let failed = tracker.update(snap(.ended, reason: "closed by the bridge (code 1011)"), now: 101, newID: newID)
    XCTAssertEqual(failed?.phase, .failed)
    XCTAssertEqual(failed?.title, "Call failed")
    XCTAssertNotNil(tracker.showing(now: 104))
    XCTAssertNil(tracker.showing(now: 105), "never a stuck card: gone after a few seconds")
  }

  func testABridgeThatNeverAnswersFailsAndClears() {
    var tracker = LiveActivityCallTracker()
    tracker.update(snap(.connecting), now: 100, newID: newID)
    let timedOut = tracker.update(snap(.ended, reason: "no answer from the bridge in 10 s"), now: 110, newID: newID)
    XCTAssertEqual(timedOut?.phase, .failed)
    XCTAssertNil(tracker.showing(now: 114))
  }

  func testACancelBeforeTheAnswerLeavesNothing() {
    var tracker = LiveActivityCallTracker()
    tracker.update(snap(.connecting), now: 100, newID: newID)
    let cancelled = tracker.update(snap(.ended, reason: CallProtocol.stopped), now: 102, newID: newID)
    XCTAssertEqual(cancelled?.phase, .cancelled)
    XCTAssertNil(tracker.showing(now: 102), "no card of its own")
    XCTAssertNil(LiveActivityPlan.plan(screen: nil, call: cancelled), "and the card goes")
    XCTAssertEqual(
      LiveActivityPlan.plan(screen: breathing(), call: cancelled), LiveActivityPlan(lock: .screen, island: .screen),
      "breathing's card comes straight back")
  }

  func testARedialIsTheSameCallWithItsTimer() {
    var tracker = LiveActivityCallTracker()
    tracker.update(snap(.connecting), now: 100, newID: newID)
    let first = tracker.update(snap(.live), now: 102, newID: newID)
    XCTAssertEqual(
      tracker.update(snap(.ended, reason: "connection lost", redialing: true), now: 200, newID: newID)?.phase,
      .live(since: 102), "a handoff isn't an ending")
    XCTAssertEqual(tracker.update(snap(.connecting), now: 201, newID: newID)?.phase, .live(since: 102))
    let again = tracker.update(snap(.live), now: 203, newID: newID)
    XCTAssertEqual(again?.id, first?.id)
    XCTAssertEqual(again?.phase, .live(since: 102), "the timer counts from the first connect")
  }

  func testANewCallAfterAnEndedOneIsANewCall() {
    var tracker = LiveActivityCallTracker()
    tracker.update(snap(.connecting), now: 100, newID: newID)
    let first = tracker.update(snap(.ended, reason: "refused"), now: 101, newID: newID)
    let second = tracker.update(snap(.connecting), now: 300, newID: newID)
    XCTAssertNotEqual(first?.id, second?.id)
    XCTAssertEqual(second?.phase, .calling)
  }

  // MARK: Hang up on the card

  /// How many times Hang up ran the call's stop for `card` against `current`, and whether it said it acted.
  private func stops(card: String?, current: LiveActivityCall?) -> (acted: Bool, count: Int) {
    var count = 0
    let acted = LiveActivityCall.hangUp(card: card, current: current) { count += 1 }
    return (acted, count)
  }

  func testHangUpStopsOnlyTheCallItWasMadeForOnce() {
    let live = LiveActivityCall(id: "call-1", name: "Larry", phase: .live(since: 1))
    XCTAssertTrue(stops(card: "call-1", current: live) == (true, 1))
    let calling = LiveActivityCall(id: "call-1", name: "Larry", phase: .calling)
    XCTAssertTrue(stops(card: "call-1", current: calling) == (true, 1), "cancels a call not yet answered")
  }

  func testHangUpOnAStaleCardNeverStops() {
    XCTAssertTrue(stops(card: "call-1", current: nil) == (false, 0), "no call at all")
    XCTAssertTrue(stops(card: nil, current: nil) == (false, 0), "the app launched by the tap, nothing known")
    let ended = LiveActivityCall(id: "call-1", name: "Larry", phase: .ended(seconds: 9))
    XCTAssertTrue(stops(card: "call-1", current: ended) == (false, 0), "the call already ended")
    let later = LiveActivityCall(id: "call-2", name: "Larry", phase: .live(since: 1))
    XCTAssertTrue(stops(card: "call-1", current: later) == (false, 0), "a later call is never hung up")
    for gone in [LiveActivityCall.Phase.failed, .cancelled] {
      let call = LiveActivityCall(id: "call-1", name: "L", phase: gone)
      XCTAssertTrue(stops(card: "call-1", current: call) == (false, 0), "\(gone)")
    }
  }

  func testHangUpMidRedialStillEndsTheCall() {
    var tracker = LiveActivityCallTracker()
    tracker.update(snap(.connecting), now: 100, newID: newID)
    tracker.update(snap(.live), now: 101, newID: newID)
    let redialing = tracker.update(snap(.ended, redialing: true), now: 150, newID: newID)
    XCTAssertTrue(stops(card: "call-1", current: redialing) == (true, 1))
  }

  // MARK: who has the card

  func testACountingTimerKeepsTheLockScreenAndTheCallHasTheIsland() {
    let calling = LiveActivityCall(id: "c", name: "Larry", phase: .calling)
    let live = LiveActivityCall(id: "c", name: "Larry", phase: .live(since: 1))
    for call in [calling, live] {
      XCTAssertEqual(LiveActivityPlan.plan(screen: timer(), call: call), LiveActivityPlan(lock: .screen, island: .call))
    }
  }

  func testATimerThatStopsGivesTheCallTheCard() {
    let live = LiveActivityCall(id: "c", name: "Larry", phase: .live(since: 1))
    XCTAssertEqual(
      LiveActivityPlan.plan(screen: timer(paused: true), call: live), LiveActivityPlan(lock: .call, island: .call))
    XCTAssertEqual(
      LiveActivityPlan.plan(screen: timer(finished: true), call: live), LiveActivityPlan(lock: .call, island: .call))
  }

  func testACallEndingFirstLeavesTheCountingTimer() {
    let ended = LiveActivityCall(id: "c", name: "Larry", phase: .ended(seconds: 60), endedAt: 10)
    XCTAssertEqual(
      LiveActivityPlan.plan(screen: timer(), call: ended), LiveActivityPlan(lock: .screen, island: .screen))
  }

  func testBreathingAndNothingGiveWayToTheCall() {
    let live = LiveActivityCall(id: "c", name: "Larry", phase: .live(since: 1))
    XCTAssertEqual(LiveActivityPlan.plan(screen: breathing(), call: live), LiveActivityPlan(lock: .call, island: .call))
    XCTAssertEqual(LiveActivityPlan.plan(screen: nil, call: live), LiveActivityPlan(lock: .call, island: .call))
    XCTAssertNil(LiveActivityPlan.plan(screen: nil, call: nil))
    XCTAssertEqual(
      LiveActivityPlan.plan(screen: breathing(), call: nil), LiveActivityPlan(lock: .screen, island: .screen))
  }

  func testAHangUpDuringATimerGivesTheTimerItsCardBack() {
    var tracker = LiveActivityCallTracker()
    tracker.update(snap(.connecting), now: 100, newID: newID)
    tracker.update(snap(.live), now: 101, newID: newID)
    XCTAssertTrue(stops(card: tracker.call?.id, current: tracker.call) == (true, 1))
    let ended = tracker.update(snap(.ended, reason: CallProtocol.stopped), now: 160, newID: newID)
    XCTAssertEqual(
      LiveActivityPlan.plan(screen: timer(), call: ended), LiveActivityPlan(lock: .screen, island: .screen))
  }
}
