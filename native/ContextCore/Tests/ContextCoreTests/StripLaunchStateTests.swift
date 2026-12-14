import XCTest

@testable import ContextCore

private struct ReadFailed: Error, CustomStringConvertible {
  var description: String { "SQLite 10: disk I/O error" }
}

/// Story 153, bead context-grabber-vchv: what a launch makes of the stored first-sync state and this device's own
/// rows. A read that throws is unknown, never "empty" or "not waiting".
final class StripLaunchStateTests: XCTestCase {
  private func decide(_ state: Result<String?, Error>, _ empty: Result<Bool, Error>) -> StripLaunchState {
    StripLaunchState.decide(state: state, ownRowsEmpty: empty)
  }

  func testDoneIsReadyWhateverTheRows() {
    XCTAssertEqual(decide(.success("done"), .success(true)), .ready(store: nil))
    XCTAssertEqual(decide(.success("done"), .failure(ReadFailed())), .ready(store: nil))
  }

  func testAWaitingDatabaseStaysWaitingEvenWithRows() {
    XCTAssertEqual(decide(.success("waiting"), .success(false)), .waiting(store: nil))
  }

  func testAnEmptyDatabaseWaitsAndSaysSo() {
    XCTAssertEqual(decide(.success(nil), .success(true)), .waiting(store: "waiting"))
  }

  func testOneWithRowsPublishesAtOnce() {
    XCTAssertEqual(decide(.success(nil), .success(false)), .ready(store: "done"))
  }

  /// The review's C3: `(try? ownRows()) ?? []` made a failed read an empty database, and wrote `waiting`.
  func testAFailedRowReadIsUnknownNotEmpty() {
    let d = decide(.success(nil), .failure(ReadFailed()))
    XCTAssertEqual(d, .unknown(read: "own_rows", message: "SQLite 10: disk I/O error"))
    XCTAssertFalse(d.ready, "unknown never publishes")
    XCTAssertNil(d.store, "and persists nothing")
  }

  /// A waiting device with rows whose state read failed read as "never decided": with rows it would have published
  /// and written `done`, the overwrite #380 exists to prevent.
  func testAFailedStateReadIsUnknownNotUndecided() {
    let d = decide(.failure(ReadFailed()), .success(false))
    XCTAssertEqual(d, .unknown(read: "state", message: "SQLite 10: disk I/O error"))
    XCTAssertFalse(d.ready)
    XCTAssertNil(d.store)
  }
}
