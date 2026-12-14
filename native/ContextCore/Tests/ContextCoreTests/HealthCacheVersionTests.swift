import XCTest

@testable import ContextCore

/// Bead context-grabber-t1rx (the review's C6): the version purge is all or nothing. A trigger refuses the version's
/// stamp, as a full disk or a kill between the statements would leave it.
final class HealthCacheVersionTests: XCTestCase {
  func testAFailedPurgeLeavesTheCacheAsItWas() throws {
    let db = try SQLiteDatabase(path: nil)
    _ = try HealthCache(db: db)
    try db.execute(
      """
      INSERT INTO health_raw_cache (metric, date_key, data, cached_at) VALUES ('steps', '2026-12-01', '1', 1);
      UPDATE health_cache_meta SET value = '1' WHERE key = 'cache_version';
      CREATE TRIGGER refuse_stamp BEFORE UPDATE ON health_cache_meta BEGIN SELECT RAISE(ABORT, 'refused'); END;
      """)
    XCTAssertThrowsError(try HealthCache(db: db))
    XCTAssertEqual(
      try db.run("SELECT COUNT(*) AS n FROM health_raw_cache").first?["n"]?.intValue, 1,
      "the rows stay with the old version they belong to")
    XCTAssertEqual(
      try db.run("SELECT value FROM health_cache_meta WHERE key = 'cache_version'").first?["value"]?.textValue, "1")

    try db.execute("DROP TRIGGER refuse_stamp;")
    _ = try HealthCache(db: db)
    XCTAssertEqual(try db.run("SELECT COUNT(*) AS n FROM health_raw_cache").first?["n"]?.intValue, 0)
    XCTAssertEqual(
      try db.run("SELECT value FROM health_cache_meta WHERE key = 'cache_version'").first?["value"]?.textValue,
      HealthCache.version)
  }
}
