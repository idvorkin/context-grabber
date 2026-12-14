//  Story 5001 (bead context-grabber-eb5n): the app's stores on its one SQLite file, each opened on its own. One store
//  whose open throws (a failed migration, say) costs only itself: the ones after it still open, and the failure is
//  kept, by store, for the screen to show as a copyable problem. Before, one `do` opened them all and a throw left
//  every later store nil with only a log line, so the app silently forgot.

import Foundation

/// A store that could not open: which one, and SQLite's (or the file system's) words.
public struct StoreOpenFailure: Equatable, Sendable {
  public let store: String
  public let message: String

  public init(store: String, message: String) {
    self.store = store
    self.message = message
  }
}

/// Opens one thing at a time, keeping each failure instead of stopping at the first.
public struct StoreOpener {
  public private(set) var failures: [StoreOpenFailure] = []

  public init() {}

  public mutating func open<T>(_ store: String, _ make: () throws -> T) -> T? {
    do {
      return try make()
    } catch {
      failures.append(StoreOpenFailure(store: store, message: "\(error)"))
      return nil
    }
  }
}

public struct AppStores {
  public let settings: SettingsStore?
  public let accessoryLog: AccessoryLog?
  public let activityLog: ActivityLog?
  public let locations: LocationStore?
  public let archiveCursors: ArchiveCursorStore?
  public let dailyStrip: DailyStrip?
  /// On its own connection to the same file: a grab reads and writes it off the main actor.
  public let healthCache: HealthCache?
  /// What failed to open, in order; empty when everything did.
  public let failures: [StoreOpenFailure]
  public let path: String
  /// The main connection's journal mode ("wal" when all is well), and SQLite's words when the switch failed.
  public let journalMode: String?
  public let journalModeError: String?

  /// The file `path`, its folder made first.
  public init(path: String) {
    self.path = path
    var opener = StoreOpener()
    let dir = (path as NSString).deletingLastPathComponent
    let folder: Void? = opener.open("folder") {
      try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    }
    // Without the file no store can open: that is one failure, not seven.
    let db = folder == nil ? nil : opener.open("database") { try SQLiteDatabase(path: path) }
    if let db {
      settings = opener.open("settings") { try SettingsStore(db: db) }
      accessoryLog = opener.open("accessory_log") { try AccessoryLog(db: db) }
      activityLog = opener.open("activity_log") { try ActivityLog(db: db) }
      locations = opener.open("locations") { try LocationStore(db: db) }
      archiveCursors = opener.open("archive_cursors") { try ArchiveCursorStore(db: db) }
      dailyStrip = opener.open("daily_strip") { try DailyStrip(db: db) }
      healthCache = opener.open("health_cache") { try HealthCache(db: SQLiteDatabase(path: path)) }
    } else {
      settings = nil
      accessoryLog = nil
      activityLog = nil
      locations = nil
      archiveCursors = nil
      dailyStrip = nil
      healthCache = nil
    }
    failures = opener.failures
    journalMode = db?.journalMode
    journalModeError = db?.journalModeError
  }

  /// What the screen says when something failed, nil when nothing did.
  public var problem: String? {
    guard !failures.isEmpty else { return nil }
    let names = failures.map(\.store).joined(separator: ", ")
    return "Part of Grabber's database didn't open (\(names)): what it holds won't be read or saved until the app "
      + "starts again. \(failures[0].message)"
  }
}
