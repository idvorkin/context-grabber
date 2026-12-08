//  Bead context-grabber-0439 (story 2054): a trigger skipped while a run goes gets one more pass when it ends.

import XCTest

@testable import ContextCore

final class ArchiveFollowUpTests: XCTestCase {
  func testNothingSkippedNothingFollows() {
    var followUp = ArchiveFollowUp()
    XCTAssertNil(followUp.passEnded(wasFollowUp: false))
  }

  func testASkipDuringARunIsFollowedUpOnceWhenItEnds() {
    var followUp = ArchiveFollowUp()
    XCTAssertTrue(followUp.skipped("location", running: true))
    XCTAssertTrue(followUp.skipped("hr_wake", running: true))
    XCTAssertTrue(followUp.skipped("location", running: true))
    XCTAssertEqual(followUp.passEnded(wasFollowUp: false), ["location", "hr_wake"], "each trigger once, in order")
    XCTAssertNil(followUp.passEnded(wasFollowUp: false), "once")
  }

  func testASkipWithNoRunGoingIsNotKept() {
    var followUp = ArchiveFollowUp()
    XCTAssertFalse(followUp.skipped("hr_wake", running: false))
    XCTAssertNil(followUp.passEnded(wasFollowUp: false))
  }

  func testAFollowUpIsNeverFollowedUp() {
    var followUp = ArchiveFollowUp()
    followUp.skipped("location", running: true)
    XCTAssertEqual(followUp.passEnded(wasFollowUp: false), ["location"])
    // Points arrive during the follow-up itself.
    followUp.skipped("location", running: true)
    XCTAssertNil(followUp.passEnded(wasFollowUp: true), "runs never chain")
    XCTAssertEqual(followUp.skipped, [], "and what it skipped waits for the next trigger")
  }
}
