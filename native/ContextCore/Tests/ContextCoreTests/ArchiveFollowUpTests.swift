//  Bead context-grabber-0439 (story 2054): a trigger skipped while a run goes, after the run started its streams, gets
//  one more pass over those streams when it ends.

import XCTest

@testable import ContextCore

final class ArchiveFollowUpTests: XCTestCase {
  private let points = "location.points"
  private let heartRate = "health.HKQuantityTypeIdentifierHeartRate"
  private let resting = "health.HKQuantityTypeIdentifierRestingHeartRate"
  private let hrv = "health.HKQuantityTypeIdentifierHeartRateVariabilitySDNN"

  func testNothingSkippedNothingFollows() {
    var followUp = ArchiveFollowUp()
    XCTAssertNil(followUp.passEnded(wasFollowUp: false))
  }

  func testASkipAfterItsStreamStartedIsFollowedUpOnceWhenItEnds() {
    var followUp = ArchiveFollowUp()
    followUp.streamStarted(points)
    followUp.streamStarted("strip.magic")
    followUp.streamStarted(hrv)
    XCTAssertTrue(followUp.skipped("location", running: true))
    XCTAssertTrue(followUp.skipped("hr_wake", running: true))
    XCTAssertTrue(followUp.skipped("location", running: true))
    XCTAssertEqual(followUp.passEnded(wasFollowUp: false), ["location", "hr_wake"], "each trigger once, in order")
    XCTAssertNil(followUp.passEnded(wasFollowUp: false), "once")
  }

  func testASkipBeforeItsStreamStartedIsCoveredByThePass() {
    var followUp = ArchiveFollowUp()
    // A Watch burst while the run is still on the trail and the strip: the pass reaches Health after it.
    followUp.streamStarted(points)
    followUp.streamStarted("strip.magic")
    XCTAssertFalse(followUp.skipped("hr_wake", running: true))
    XCTAssertNil(followUp.passEnded(wasFollowUp: false), "no follow-up")
  }

  func testWhatAPassStartedIsForgottenWhenItEnds() {
    var followUp = ArchiveFollowUp()
    followUp.streamStarted(heartRate)
    XCTAssertNil(followUp.passEnded(wasFollowUp: false))
    XCTAssertFalse(followUp.skipped("hr_wake", running: true), "the next run has not reached Health yet")
  }

  func testASkipWithNoRunGoingIsNotKept() {
    var followUp = ArchiveFollowUp()
    followUp.streamStarted(heartRate)
    XCTAssertFalse(followUp.skipped("hr_wake", running: false))
    XCTAssertNil(followUp.passEnded(wasFollowUp: false))
  }

  func testAFollowUpIsNeverFollowedUp() {
    var followUp = ArchiveFollowUp()
    followUp.streamStarted(points)
    followUp.skipped("location", running: true)
    XCTAssertEqual(followUp.passEnded(wasFollowUp: false), ["location"])
    // Points arrive during the follow-up itself.
    followUp.streamStarted(points)
    followUp.skipped("location", running: true)
    XCTAssertNil(followUp.passEnded(wasFollowUp: true), "runs never chain")
    XCTAssertEqual(followUp.skipped, [], "and what it skipped waits for the next trigger")
  }

  func testTheFollowUpReadsOnlyTheKeptTriggersStreams() {
    XCTAssertEqual(ArchiveFollowUp.streams(for: ["location"]), [points])
    XCTAssertEqual(ArchiveFollowUp.streams(for: ["hr_wake"]), [heartRate, resting, hrv])
    XCTAssertEqual(
      ArchiveFollowUp.streams(for: ["hr_wake", "location", "hr_wake"]), [heartRate, resting, hrv, points])
  }
}
