//  Story 446 (#1671): Health locked with the phone is the phone working, not a failure. A grab whose questions fail
//  with HealthKit's errorDatabaseInaccessible (code 6) files nothing; any other failure in it still reports.

import Foundation
import XCTest

@testable import ContextCore

/// What HealthKit throws while the phone is locked: HKError.errorDatabaseInaccessible.
private let lockedError = NSError(
  domain: "com.apple.healthkit", code: 6,
  userInfo: [NSLocalizedDescriptionKey: "Protected health data is inaccessible"])
/// Another HealthKit error (errorAuthorizationDenied), which is no lock.
private let deniedError = NSError(domain: "com.apple.healthkit", code: 5, userInfo: nil)

final class MirrorLockedTests: XCTestCase {
  private let now = la.localTime(year: 2026, month: 3, day: 15, hour: 9)

  func testEveryQuestionLockedIsLockedAndReportsNothing() async {
    let grab = MirrorGrab(source: ThrowingHealth { _ in lockedError }, cache: nil, clock: la)
    _ = await grab.health(now: now)
    XCTAssertTrue(grab.sawLocked, "the grab can tell it was locked out before it publishes today")
    let failures = MirrorFailures(grab.takeFailures())
    XCTAssertEqual(failures.locked, 12, "every one of today's twelve questions was turned away by the lock")
    XCTAssertTrue(failures.isLocked)
    XCTAssertEqual(failures.reported, [], "a locked phone files no report")
  }

  func testMixedErrorsReportOnlyTheOthers() async {
    let grab = MirrorGrab(
      source: ThrowingHealth { kind in kind == "steps" ? deniedError : lockedError }, cache: nil, clock: la)
    _ = await grab.health(now: now)
    let failures = MirrorFailures(grab.takeFailures())
    XCTAssertTrue(failures.isLocked)
    XCTAssertEqual(failures.reported.map(\.query), ["steps"], "the one failure that was not the lock still reports")
    XCTAssertEqual(failures.locked, 11)
  }

  func testOtherErrorsAreNotLocked() async {
    let grab = MirrorGrab(source: ThrowingHealth { _ in deniedError }, cache: nil, clock: la)
    _ = await grab.health(now: now)
    XCTAssertFalse(grab.sawLocked)
    let failures = MirrorFailures(grab.takeFailures())
    XCTAssertFalse(failures.isLocked)
    XCTAssertEqual(failures.locked, 0)
    XCTAssertEqual(failures.reported.count, 12, "every non-lock failure reports, as before")
  }

  func testNoErrorsReportNothing() async {
    let grab = MirrorGrab(source: ThrowingHealth { _ in nil }, cache: nil, clock: la)
    _ = await grab.health(now: now)
    XCTAssertFalse(grab.sawLocked)
    let failures = MirrorFailures(grab.takeFailures())
    XCTAssertFalse(failures.isLocked)
    XCTAssertEqual(failures.reported, [])
  }

  func testTheLockIsReadFromDomainAndCodeNotTheText() {
    let differentText = [NSLocalizedDescriptionKey: "Temporarily unavailable"]
    let incidentText = [NSLocalizedDescriptionKey: "Protected health data is inaccessible"]
    XCTAssertTrue(MirrorFailures.isHealthLocked(lockedError))
    XCTAssertTrue(
      MirrorFailures.isHealthLocked(NSError(domain: "com.apple.healthkit", code: 6, userInfo: differentText)))
    XCTAssertFalse(
      MirrorFailures.isHealthLocked(NSError(domain: "com.apple.healthkit", code: 5, userInfo: incidentText)))
    XCTAssertFalse(
      MirrorFailures.isHealthLocked(NSError(domain: "com.example", code: 6, userInfo: incidentText)),
      "code 6 of another domain is no lock")
  }
}

/// Every question throws what `error` gives for its kind (nil answers empty).
private struct ThrowingHealth: HealthSource {
  let error: @Sendable (String) -> Error?

  private func answer<T>(_ kind: String, _ empty: T) throws -> T {
    if let e = error(kind) { throw e }
    return empty
  }
  func sum(_ kind: QuantityKind, from: Double, to: Double) async throws -> Double? {
    try answer(kind == .steps ? "steps" : "sum", nil)
  }
  func latest(_ kind: QuantityKind) async throws -> Double? { try answer("latest", nil) }
  func samples(_ kind: QuantityKind, from: Double, to: Double) async throws -> [QuantitySampleRecord] {
    try answer("samples", [])
  }
  func sleep(from: Double, to: Double) async throws -> [SleepSample] { try answer("sleep", []) }
  func mindful(from: Double, to: Double) async throws -> [TimeSpan] { try answer("mindful", []) }
  func workouts(from: Double, to: Double) async throws -> [WorkoutRecord] { try answer("workouts", []) }
}
