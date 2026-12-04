// Story 1766 (bead context-grabber-sczt): the watch's ask screen and a tapped alert. The oracle is the watch spec's
// *Notifications*: a tap in the first 0.6 s after a different decision appears answers nothing; the same decision
// coming back is ready at once.

import XCTest

@testable import WatchRelayKit

final class WatchTapGuardTests: XCTestCase {
  private let start = ContinuousClock.now

  private func at(_ ms: Int) -> ContinuousClock.Instant { start + .milliseconds(ms) }

  func testAnAlertsDecisionIgnoresATapInItsFirstMoment() {
    var taps = WatchTapGuard()
    taps.shown("a", at: at(0))
    XCTAssertTrue(taps.accepts("a", at: at(2000)), "a decision on screen for 2 s takes a tap")
    taps.shown("b", at: at(2000))
    XCTAssertFalse(taps.accepts("b", at: at(2100)), "a tap 0.1 s after the alert's decision appears answers nothing")
    XCTAssertFalse(taps.accepts("b", at: at(2599)), "nor just inside the moment")
    XCTAssertTrue(taps.accepts("b", at: at(2600)), "a tap after the moment answers it")
  }

  func testTheSameDecisionComingBackIsReadyAtOnce() {
    var taps = WatchTapGuard()
    taps.shown("a", at: at(0))
    taps.shown("a", at: at(5000))
    XCTAssertTrue(taps.accepts("a", at: at(5010)), "opening the same decision again starts no wait")
  }

  func testATapForADecisionNoLongerOnScreenIsIgnored() {
    var taps = WatchTapGuard()
    taps.shown("a", at: at(0))
    taps.shown("b", at: at(5000))
    XCTAssertFalse(taps.accepts("a", at: at(9000)), "the decision that was replaced takes no tap")
  }

  func testAFirstDecisionWaitsItsMoment() {
    var taps = WatchTapGuard()
    XCTAssertFalse(taps.accepts("a", at: at(0)), "nothing shown yet: no tap")
    taps.shown("a", at: at(0))
    XCTAssertFalse(taps.accepts("a", at: at(300)))
    XCTAssertTrue(taps.accepts("a", at: at(700)))
  }
}
