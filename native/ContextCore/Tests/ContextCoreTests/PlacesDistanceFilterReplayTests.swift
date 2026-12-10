//  Bead context-grabber-r1s9: the real fixture trail replayed as a distance filter would have delivered it (CoreLocation
//  sends a point only once the phone is that far from the last point it sent), clustered, and set against the trail as
//  it was recorded. Whether a filter keeps the stays and the transit the Places screen shows.

import XCTest

@testable import ContextCore

private let replayRepo = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent()

final class PlacesDistanceFilterReplayTests: XCTestCase {
  private struct Known: Decodable { let knownPlaces: [KnownPlace] }

  private func trail() throws -> ([LocationPoint], [KnownPlace]) {
    let points = try JSONDecoder().decode(
      [LocationPoint].self,
      from: Data(contentsOf: replayRepo.appendingPathComponent("__tests__/fixtures/locations.json")))
    let known = try JSONDecoder().decode(
      Known.self,
      from: Data(
        contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent(
          "Fixtures/places-expected.json")))
    return (points.sorted { $0.timestamp < $1.timestamp }, known.knownPlaces)
  }

  /// What a distance filter of `metres` would have delivered: each point at least that far from the last delivered.
  static func filtered(_ points: [LocationPoint], metres: Double) -> [LocationPoint] {
    var kept: [LocationPoint] = []
    for point in points {
      if let last = kept.last,
        Geo.distance(last.latitude, last.longitude, point.latitude, point.longitude) < metres
      {
        continue
      }
      kept.append(point)
    }
    return kept
  }

  /// Bead context-grabber-r1s9, measured 2026-12-09: a distance filter alone loses most stays. A still phone sends
  /// only its arrival points, the running centre leans toward the way in, the first point on leaving lands outside
  /// 100 m, and the stay ends at its arrival, under five minutes, and is dropped. Pinned so a clustering change that
  /// fixes it shows here.
  func testADistanceFilterAloneLosesMostOfTheFixturesStays() throws {
    let (points, known) = try trail()
    XCTAssertEqual(StayClustering.cluster(points, knownPlaces: known).stays.count, 34, "the trail as recorded")
    let stays = [25.0, 50.0, 75.0].map {
      StayClustering.cluster(Self.filtered(points, metres: $0), knownPlaces: known).stays.count
    }
    XCTAssertEqual(stays, [15, 11, 9], "stays under a 25, 50 and 75 m filter")
  }

}
