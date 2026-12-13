//  Story 3000: while still, one fix per two minutes; every fix more than 25 m on.

import XCTest

@testable import ContextCore

final class LocationStillThinTests: XCTestCase {
  /// A fix `metresNorth` north of a fixed spot, `seconds` in.
  private func fix(_ seconds: Double, north metresNorth: Double = 0) -> LocationPoint {
    LocationPoint(latitude: 40.75 + metresNorth / 111_195, longitude: -73.99, timestamp: seconds * 1000)
  }

  func testStillKeepsOneFixPerTwoMinutes() {
    var thin = LocationStillThin()
    // Every 15 s for ten minutes, jittering a few metres.
    let night = (0...40).map { fix(Double($0) * 15, north: Double($0 % 3) * 3) }
    let kept = thin.keep(night).kept
    XCTAssertEqual(kept.map { $0.timestamp / 1000 }, [0, 120, 240, 360, 480, 600])
  }

  func testEveryFixMoreThan25mOnIsKept() {
    var thin = LocationStillThin()
    let walk = (0..<10).map { fix(Double($0) * 15, north: Double($0) * 30) }
    XCTAssertEqual(thin.keep(walk).kept.count, 10)
  }

  func testAMoveEndsTheStillStretchWithItsCounts() {
    var thin = LocationStillThin()
    let still = (0...16).map { fix(Double($0) * 15) }  // 4 minutes still
    let first = thin.keep(still)
    XCTAssertEqual(first.ended, [], "still going")
    XCTAssertEqual(first.kept.count, 3, "the first, then one at 2 and 4 minutes")
    let move = thin.keep([fix(255, north: 40)])
    XCTAssertEqual(move.kept.count, 1)
    XCTAssertEqual(move.ended, [LocationStillThin.Stretch(dropped: 14, kept: 2, durationMs: 240_000)])
    XCTAssertEqual(thin.keep([fix(270, north: 80)]).ended, [], "a walk with nothing dropped is no stretch")
  }

  func testOneDeliveryOfSeveralFixesIsThinnedInOrder() {
    var thin = LocationStillThin()
    let batch = [fix(0), fix(15), fix(30), fix(130), fix(140, north: 50)]
    XCTAssertEqual(thin.keep(batch).kept.map { $0.timestamp / 1000 }, [0, 130, 140])
  }

  func testAStopReportsTheOpenStretchAndStartsAfresh() {
    var thin = LocationStillThin()
    _ = thin.keep((0...16).map { fix(Double($0) * 15) })  // 4 minutes still: 14 dropped, 2 kept while still
    XCTAssertEqual(thin.end(at: 300_000), LocationStillThin.Stretch(dropped: 14, kept: 2, durationMs: 285_000))
    // Back on, 10 m from where it stopped and 30 s later: the first fix is kept, and moving on reports no old stretch.
    XCTAssertEqual(thin.keep([fix(330, north: 10)]).kept.count, 1)
    let move = thin.keep([fix(345, north: 60)])
    XCTAssertEqual(move.kept.count, 1)
    XCTAssertEqual(move.ended, [])
    XCTAssertNil(thin.end(at: 400_000), "nothing dropped since the restart")
  }
}
