//  The app's one SQLite file, where the React Native app keeps its own: Documents/SQLite/context-grabber.db,
//  with the same tables, so the cutover opens that file in place. Used from the main actor only.

import BugKit
import ContextCore
import Foundation

@MainActor
final class AppDatabase {
  let settings: SettingsStore?
  let accessoryLog: AccessoryLog?
  /// What Igor finished, for Larry (story 037).
  let activityLog: ActivityLog?
  /// The daily strip's checks and counts (#236).
  let dailyStrip: DailyStrip?
  /// The trail, the known places, the tracking switch and the retention (Places).
  let locations: LocationStore?
  /// Where each archive stream's last taken page ended (story 270).
  let archiveCursors: ArchiveCursorStore?
  /// The file itself, for the database export.
  let url: URL
  /// The health cache, on its own connection to the same file: a grab reads and writes it off the main actor.
  let healthCache: HealthCache?
  private let log: SessionLog

  /// What failed to open at launch, as home's copyable problem (story 5001); nil when everything opened.
  let openProblem: BugProblem?

  init(log: SessionLog) {
    self.log = log
    let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("SQLite", isDirectory: true)
    let url = dir.appendingPathComponent("context-grabber.db")
    self.url = url
    // Each store on its own (story 5001, bead context-grabber-eb5n): one that throws costs only itself, and says so.
    let stores = AppStores(path: url.path)
    settings = stores.settings
    accessoryLog = stores.accessoryLog
    activityLog = stores.activityLog
    locations = stores.locations
    archiveCursors = stores.archiveCursors
    dailyStrip = stores.dailyStrip
    healthCache = stores.healthCache
    for failure in stores.failures {
      log.event("error", ["where": "database", "store": failure.store, "message": failure.message, "path": url.path])
    }
    // The two connections need WAL (bead context-grabber-t1rx): a file left in rollback-journal mode is said, not
    // silent. The next launch tries the switch again.
    if stores.journalMode != "wal" && !stores.failures.contains(where: { $0.store == "database" }) {
      log.event(
        "error",
        [
          "where": "database_journal_mode", "mode": stores.journalMode ?? "",
          "message": stores.journalModeError ?? "", "path": url.path,
        ])
    }
    openProblem = stores.problem.map { message in
      .grabber(
        message, context: "AppDatabase.open",
        extra: [
          "path": .string(url.path),
          "failed": .array(stores.failures.map { .string($0.store) }),
          "errors": .object(Dictionary(uniqueKeysWithValues: stores.failures.map { ($0.store, .string($0.message)) })),
        ])
    }
  }

  /// Story 037: a finished workout or breathing session, recorded for the summary.
  func logActivity(_ kind: ActivityEntry.Kind, name: String, seconds: Int) {
    guard let activityLog else { return }
    do {
      let e = try activityLog.log(kind, name: name, seconds: seconds)
      log.event("activity_logged", ["kind": kind.rawValue, "name": name, "seconds": seconds, "date": e.dateKey])
    } catch {
      log.event("error", ["where": "activity_log", "message": "\(error)"])
    }
  }

  func setting(_ key: String) -> String? {
    do {
      return try settings?.get(key)
    } catch {
      log.event("error", ["where": "settings", "key": key, "message": "\(error)"])
      return nil
    }
  }

  func setSetting(_ key: String, _ value: String) {
    do {
      try settings?.set(key, value)
    } catch {
      log.event("error", ["where": "settings", "key": key, "message": "\(error)"])
    }
  }
}
