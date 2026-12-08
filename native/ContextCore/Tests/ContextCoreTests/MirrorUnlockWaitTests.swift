//  Story 446 (bead context-grabber-7mh6): the oracle is the spec's *Health locked with the phone* and the bead's case.
//  While a locked-out grab waits for the unlock, the 30-minute grab is quiet; a refresh that then skips its grab (Health
//  would show its sheet, can't say, or failed for another reason) ends the wait, or the timer stays quiet until a
//  manual grab. Before the fix the flag cleared only when a grab finished, so the skip left it set.

import XCTest

@testable import ContextCore

final class MirrorUnlockWaitTests: XCTestCase {
  func testALockedOutGrabQuietsTheTimerUntilHealthAnswers() {
    var wait = MirrorUnlockWait()
    XCTAssertTrue(wait.timerMayGrab)
    wait.lockedOut()
    XCTAssertFalse(wait.timerMayGrab, "a grab the lock turned away waits for the unlock")
    wait.answered()
    XCTAssertTrue(wait.timerMayGrab)
  }

  /// The bead's case: Today opens while locked, then an update adds a read type, so the unlock's refresh would show
  /// Health's sheet and skips.
  func testASkippedUnlockRefreshEndsTheWaitSoTheTimerGoesOn() {
    var wait = MirrorUnlockWait()
    wait.lockedOut()
    XCTAssertEqual(wait.refresh(.wouldAsk), .skip(status: "should_request"))
    XCTAssertTrue(wait.timerMayGrab, "nothing grabs after the unlock now, so the 30-minute grab must")
  }

  func testEverySkipEndsTheWaitAndSaysWhy() {
    let cases: [(MirrorUnlockWait.Asked, String)] = [
      (.wouldAsk, "should_request"), (.cannotSay, "unknown"), (.failed("authorization denied"), "authorization denied"),
    ]
    for (asked, status) in cases {
      var wait = MirrorUnlockWait()
      wait.lockedOut()
      XCTAssertEqual(wait.refresh(asked), .skip(status: status))
      XCTAssertFalse(wait.waiting, "\(asked)")
    }
  }

  func testARefreshThatGrabsKeepsWaitingUntilTheGrabAnswers() {
    var wait = MirrorUnlockWait()
    wait.lockedOut()
    XCTAssertEqual(wait.refresh(.noSheet), .grab)
    XCTAssertTrue(wait.waiting, "the grab itself may be locked out again; only its answer ends the wait")
    wait.answered()
    XCTAssertFalse(wait.waiting)
  }
}
