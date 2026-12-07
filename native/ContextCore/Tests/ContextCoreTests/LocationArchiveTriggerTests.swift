//  Story 2052: background location points start an archive run, at most one per 15 minutes.

import XCTest

@testable import ContextCore

final class LocationArchiveTriggerTests: XCTestCase {
  private let minute: Int64 = 60_000

  func testPointsInTheBackgroundWithNoRunYetStartOne() {
    var trigger = LocationArchiveTrigger()
    XCTAssertEqual(trigger.points(nowMs: 0, onScreen: false, running: false, lastRunStartedMs: nil), .run)
  }

  func testOnScreenStartsNothing() {
    var trigger = LocationArchiveTrigger()
    XCTAssertEqual(trigger.points(nowMs: 0, onScreen: true, running: false, lastRunStartedMs: nil), .onScreen)
  }

  func testARunGoingIsLoggedAsDuringRun() {
    var trigger = LocationArchiveTrigger()
    XCTAssertEqual(trigger.points(nowMs: 0, onScreen: false, running: true, lastRunStartedMs: 0), .duringRun)
  }

  func testOneRunPerFifteenMinutesWhateverStartedTheLast() {
    var trigger = LocationArchiveTrigger()
    let last = 100 * minute
    XCTAssertEqual(
      trigger.points(nowMs: last + 14 * minute, onScreen: false, running: false, lastRunStartedMs: last), .tooSoon)
    XCTAssertEqual(
      trigger.points(nowMs: last + 15 * minute - 1, onScreen: false, running: false, lastRunStartedMs: last), .tooSoon)
    XCTAssertEqual(
      trigger.points(nowMs: last + 15 * minute, onScreen: false, running: false, lastRunStartedMs: last), .run)
  }

  func testSkippedDeliveriesAreCountedForTheNextLoggedLine() {
    var trigger = LocationArchiveTrigger()
    for offset in 1...3 {
      _ = trigger.points(nowMs: Int64(offset) * minute, onScreen: false, running: false, lastRunStartedMs: 0)
    }
    XCTAssertEqual(trigger.takeSkipped(), 3)
    XCTAssertEqual(trigger.takeSkipped(), 0, "counted once")
  }
}
