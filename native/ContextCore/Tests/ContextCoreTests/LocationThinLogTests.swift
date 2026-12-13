//  Story 3000 (bead context-grabber-8oei): a still stretch of 10 minutes or more gets its own location_thin line; a
//  shorter one is counted on the quarter-hourly location_point line, and no dropped fix goes uncounted.

import XCTest

@testable import ContextCore

final class LocationThinLogTests: XCTestCase {
  private func stretch(minutes: Double, dropped: Int) -> LocationStillThin.Stretch {
    LocationStillThin.Stretch(dropped: dropped, kept: 0, durationMs: minutes * 60_000)
  }

  func testOnlyStretchesOfTenMinutesOrMoreGetALine() {
    var log = LocationThinLog()
    let long = stretch(minutes: 10, dropped: 36)
    let longer = stretch(minutes: 505, dropped: 2676)
    let lines = log.fold([stretch(minutes: 0, dropped: 1), long, stretch(minutes: 2, dropped: 9), longer])
    XCTAssertEqual(lines, [long, longer], "in order")
    XCTAssertEqual(log.short, LocationThinLog.Short(stretches: 2, dropped: 10))
    _ = log.fold([LocationStillThin.Stretch(dropped: 30, kept: 0, durationMs: 599_999)])
    XCTAssertEqual(log.short, LocationThinLog.Short(stretches: 3, dropped: 40), "just under ten minutes is short")
  }

  func testTakingTheCountsStartsAfresh() {
    var log = LocationThinLog()
    _ = log.fold([stretch(minutes: 1, dropped: 4)])
    XCTAssertEqual(log.take(), LocationThinLog.Short(stretches: 1, dropped: 4))
    XCTAssertEqual(log.take(), LocationThinLog.Short(), "nothing since")
  }

  func testOneDeferredDeliveryCountsBothEndedStretches() {
    let latitudes = [40.75, 40.75, 40.751, 40.751, 40.751, 40.752]
    let points = latitudes.enumerated().map { index, latitude in
      LocationPoint(latitude: latitude, longitude: -73.99, timestamp: Double(index) * 15_000)
    }
    var thin = LocationStillThin()
    var log = LocationThinLog()
    let (kept, ended) = thin.keep(points)

    XCTAssertEqual(kept.map(\.timestamp), [0, 30_000, 75_000])
    XCTAssertEqual(
      ended,
      [
        LocationStillThin.Stretch(dropped: 1, kept: 0, durationMs: 15_000),
        LocationStillThin.Stretch(dropped: 2, kept: 0, durationMs: 30_000),
      ])
    XCTAssertEqual(log.fold(ended), [])
    XCTAssertEqual(log.take(), LocationThinLog.Short(stretches: 2, dropped: 3))
  }

  /// The real fixture trail fed fix by fix: one line where there were about sixty, and every dropped fix is
  /// either on a line of its own or in the short counts.
  func testTheFixtureTrailLogsFewLinesAndLosesNoDroppedFix() throws {
    let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let points = try JSONDecoder().decode(
      [LocationPoint].self, from: Data(contentsOf: repo.appendingPathComponent("__tests__/fixtures/locations.json"))
    ).sorted { $0.timestamp < $1.timestamp }
    var thin = LocationStillThin()
    var log = LocationThinLog()
    var stretches: [LocationStillThin.Stretch] = []
    var lines: [LocationStillThin.Stretch] = []
    var keptCount = 0
    for point in points {
      let (kept, ended) = thin.keep([point])
      keptCount += kept.count
      stretches += ended
      lines += log.fold(ended)
    }
    if let open = thin.end(at: points.last!.timestamp) {
      stretches.append(open)
      lines += log.fold([open])
    }
    let short = log.take()
    let allDropped = stretches.reduce(0) { $0 + $1.dropped }
    XCTAssertEqual(allDropped, points.count - keptCount, "every dropped fix is in some stretch")
    XCTAssertEqual(lines.reduce(0) { $0 + $1.dropped } + short.dropped, allDropped, "and every one is logged")
    XCTAssertEqual(lines.count + short.stretches, stretches.count)
    XCTAssertTrue(lines.allSatisfy { $0.durationMs >= 600_000 })
    // The fixture's 36,601 fixes end 2,482 still stretches: 39 lines instead of 2,482, the other 2,443 counted.
    XCTAssertEqual(stretches.count, 2482)
    XCTAssertEqual(lines.count, 39)
    XCTAssertEqual(short, LocationThinLog.Short(stretches: 2443, dropped: 10564))
  }
}
