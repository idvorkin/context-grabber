import XCTest

@testable import ContextCore

/// Story 1814 (bead context-grabber-6rkw): a call's start through CallKit never waits on it.
final class CallKitStartTests: XCTestCase {
  private let a = UUID()
  private let b = UUID()

  func testAcceptedThenAudioHandedOverStartsTheCall() {
    var s = CallKitStart()
    XCTAssertTrue(s.ask(a, now: 0))
    XCTAssertEqual(s.accepted(a, now: 100), .nothing)
    XCTAssertEqual(s.activated(a), .startCall)
    XCTAssertEqual(s.step, .started(id: a))
    XCTAssertFalse(s.pending)
  }

  func testASecondTapWhilePendingDoesNothing() {
    var s = CallKitStart()
    XCTAssertTrue(s.ask(a, now: 0))
    XCTAssertFalse(s.ask(b, now: 500), "the first start keeps its 3 s")
    XCTAssertEqual(s.id, a)
  }

  func testARefusalGoesOnAsAnOrdinaryCall() {
    var s = CallKitStart()
    _ = s.ask(a, now: 0)
    XCTAssertEqual(s.refused(a, why: "denied"), .startOrdinary(why: "denied", endCallKit: false))
    XCTAssertEqual(s.step, .idle)
  }

  func testNoAnswerInThreeSecondsGoesOnAsOrdinary() {
    var s = CallKitStart()
    _ = s.ask(a, now: 0)
    XCTAssertEqual(s.tick(now: 2_999), .nothing)
    guard case .startOrdinary(_, false) = s.tick(now: 3_000) else { return XCTFail("\(s.step)") }
    XCTAssertEqual(s.accepted(a, now: 3_100), .turnDown, "a late answer is turned down")
  }

  func testAcceptedButNoAudioInThreeSecondsEndsTheIPhonesCallAndGoesOn() {
    var s = CallKitStart()
    _ = s.ask(a, now: 0)
    _ = s.accepted(a, now: 1_000)
    XCTAssertEqual(s.tick(now: 3_999), .nothing)
    guard case .startOrdinary(_, true) = s.tick(now: 4_000) else { return XCTFail("\(s.step)") }
    XCTAssertEqual(s.activated(a), .nothing, "audio handed over too late starts nothing")
  }

  func testAResetWhilePendingGoesOnAsOrdinary() {
    var s = CallKitStart()
    _ = s.ask(a, now: 0)
    XCTAssertEqual(s.reset(), .startOrdinary(why: "the iPhone's call screen reset", endCallKit: false))
    var t = CallKitStart()
    _ = t.ask(a, now: 0)
    _ = t.accepted(a, now: 10)
    XCTAssertEqual(t.reset(), .startOrdinary(why: "the iPhone's call screen reset", endCallKit: true))
    var started = CallKitStart()
    _ = started.ask(a, now: 0)
    _ = started.accepted(a, now: 10)
    _ = started.activated(a)
    XCTAssertEqual(started.reset(), .nothing, "a started call's reset is its ending, handled elsewhere")
  }

  func testAnswersForAnotherCallAreTurnedDownOrIgnored() {
    var s = CallKitStart()
    _ = s.ask(a, now: 0)
    XCTAssertEqual(s.accepted(b, now: 10), .turnDown)
    XCTAssertEqual(s.refused(b, why: "x"), .nothing)
    _ = s.accepted(a, now: 20)
    XCTAssertEqual(s.activated(b), .nothing)
    XCTAssertEqual(s.step, .accepted(id: a, at: 20))
  }
}
