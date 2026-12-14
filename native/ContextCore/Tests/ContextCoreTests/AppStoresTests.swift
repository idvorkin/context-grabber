import XCTest

@testable import ContextCore

/// Story 5001 (bead context-grabber-eb5n, the review's C1): each store opens on its own, so one that throws costs only
/// itself, and what failed is kept for the copyable problem.
final class AppStoresTests: XCTestCase {
  private var dir: URL!
  private var path: String { dir.appendingPathComponent("SQLite/context-grabber.db").path }

  override func setUpWithError() throws {
    dir = FileManager.default.temporaryDirectory.appendingPathComponent("stores-\(UUID().uuidString)")
  }

  override func tearDownWithError() throws {
    try? FileManager.default.removeItem(at: dir)
  }

  func testEverythingOpens() throws {
    let stores = AppStores(path: path)
    XCTAssertEqual(stores.failures, [])
    XCTAssertNil(stores.problem)
    XCTAssertNotNil(stores.settings)
    XCTAssertNotNil(stores.healthCache)
  }

  /// A `locations` that can't take its index (a view, here) makes LocationStore's open throw, as a failed migration
  /// would. Before, the stores after it (archive cursors, the strip, the health cache) stayed nil.
  func testAStoreWhoseOpenThrowsCostsOnlyItself() throws {
    try FileManager.default.createDirectory(
      atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    try SQLiteDatabase(path: path).execute("CREATE VIEW locations AS SELECT 1 AS timestamp;")
    let stores = AppStores(path: path)
    XCTAssertEqual(stores.failures.map(\.store), ["locations"])
    XCTAssertNil(stores.locations)
    XCTAssertNotNil(stores.settings)
    XCTAssertNotNil(stores.archiveCursors)
    XCTAssertNotNil(stores.dailyStrip)
    XCTAssertNotNil(stores.healthCache)
    try stores.settings?.set("k", "v")
    XCTAssertEqual(try stores.settings?.get("k"), "v", "the stores that opened still work")
    let problem = try XCTUnwrap(stores.problem)
    XCTAssertTrue(problem.contains("locations"), problem)
    XCTAssertTrue(stores.failures[0].message.contains("SQLite"), stores.failures[0].message)
  }

  /// No file, no store: one failure naming the database, not one per store.
  func testAFileThatWontOpenIsOneFailure() throws {
    // A directory where the file should be.
    try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
    let stores = AppStores(path: path)
    XCTAssertEqual(stores.failures.map(\.store), ["database"])
    XCTAssertNil(stores.settings)
    XCTAssertNil(stores.healthCache)
    XCTAssertNotNil(stores.problem)
  }

  func testTheOpenerKeepsGoingPastAFailure() {
    struct Boom: Error {}
    var opener = StoreOpener()
    let a: Int? = opener.open("a") { throw Boom() }
    let b: Int? = opener.open("b") { 2 }
    XCTAssertNil(a)
    XCTAssertEqual(b, 2)
    XCTAssertEqual(opener.failures.map(\.store), ["a"])
  }
}

/// Bead context-grabber-t1rx (the review's C7): the journal mode a file got is kept, so a failed switch to WAL is seen.
final class JournalModeTests: XCTestCase {
  func testAFileIsInWAL() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("wal-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    let stores = AppStores(path: dir.appendingPathComponent("SQLite/context-grabber.db").path)
    XCTAssertEqual(stores.journalMode, "wal")
  }

  func testMemoryIsNotWAL() throws {
    XCTAssertEqual(try SQLiteDatabase(path: ":memory:").journalMode, "memory")
    XCTAssertNil(try SQLiteDatabase(path: nil).journalMode, "a private database asks for no mode")
  }

  /// Another connection holding the file's write lock past the busy timeout: the switch fails, and says so.
  func testASwitchRefusedByALockIsKept() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("wal-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let path = dir.appendingPathComponent("x.db").path
    let holder = try SQLiteDatabase(path: path)
    try holder.execute("PRAGMA journal_mode=DELETE; CREATE TABLE t (x); BEGIN EXCLUSIVE; INSERT INTO t VALUES (1);")
    let late = try SQLiteDatabase(path: path)
    XCTAssertNotEqual(late.journalMode, "wal")
    XCTAssertNotNil(late.journalModeError)
    try holder.execute("COMMIT;")
  }
}
