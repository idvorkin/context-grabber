//  Story 3000 (bead context-grabber-r1s9): the real fixture trail, thinned as the recorder now thins it, clusters to
//  the same stays as every fix did: the same places in the same order, starting within minutes of today's.

import XCTest

@testable import ContextCore

final class PlacesStillThinReplayTests: XCTestCase {
  private struct Known: Decodable { let knownPlaces: [KnownPlace] }

  func testTheThinnedFixtureTrailKeepsEveryStay() throws {
    let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let points = try JSONDecoder().decode(
      [LocationPoint].self, from: Data(contentsOf: repo.appendingPathComponent("__tests__/fixtures/locations.json"))
    ).sorted { $0.timestamp < $1.timestamp }
    let known = try JSONDecoder().decode(
      Known.self,
      from: Data(
        contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent(
          "Fixtures/places-expected.json"))
    ).knownPlaces
    var thin = LocationStillThin()
    let kept = thin.keep(points).kept
    XCTAssertLessThan(kept.count, points.count / 7, "about one in seven kept")
    let every = StayClustering.cluster(points, knownPlaces: known)
    let thinned = StayClustering.cluster(kept, knownPlaces: known)
    XCTAssertEqual(thinned.stays.map(\.placeId), every.stays.map(\.placeId), "the same stays in the same order")
    XCTAssertEqual(thinned.stays.count, 34)
    for (t, e) in zip(thinned.stays, every.stays) {
      XCTAssertEqual(t.startTime, e.startTime, accuracy: 8 * 60_000, "\(e.placeId) starts within minutes")
      XCTAssertEqual(t.endTime, e.endTime, accuracy: 3 * 60_000, "\(e.placeId) ends within minutes")
    }
    XCTAssertEqual(thinned.transit.count, every.transit.count, "the same transit")
  }
}
