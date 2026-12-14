//  The mirror's state (stories 002–009, 013, 019, 020–029): the last grab, a grab in progress, and the two
//  exports. Today and the sheets draw from it; ContextCore does the math.

import BugKit
import ContextCore
import HealthKit
import SwiftUI

@MainActor
final class MirrorModel: ObservableObject {
  private(set) var snapshot: MirrorSnapshot?
  @Published private(set) var todaySnapshot: MirrorSnapshot?
  /// "Health access", "Today", "Week" while a grab runs; nil otherwise.
  @Published private(set) var phase: String?
  @Published private(set) var grabStartedAt: Date?
  /// The last grab's failure, shown with its state and a copy button.
  @Published var problem: BugProblem?
  /// A quiet line in place of the cards: a Mac has no Health store, which is no failure (#700).
  @Published private(set) var note: String?
  @Published var sleepTarget: Double = MirrorModel.defaultSleepTarget
  /// The fixture hook's state, on screen for the simulator's UI test: "running", then "done" or "failed".
  @Published var hookStatus: String?

  let clock = LocalClock.current
  private let log: SessionLog
  private let database: AppDatabase
  private let dailyPush: DailyPushModel
  /// The home strip, refreshed after a grab (#404); AppModel sets it once the strip is made, nothing before.
  var refreshStrip: () -> Void = {}
  private var source: HealthSource
  /// Set by the fixture hook: the grab's "now" (the fixture's week moved to this week).
  private var fixedNow: Double?
  /// Set by the fixture hook: the accessory log the export reads instead of the app's.
  private var fixtureAccessory: [AccessoryLogEntry]?
  /// Set by the fixture hook: a cache of its own, so one mode's cached days never answer for the other's
  /// (a healthkit run caches days without exercise minutes, which Health will not let an app write).
  private var fixtureCache: HealthCache?
  private var grabTask: Task<Void, Never>?
  /// Story 446: a grab was turned away by the locked phone, so the unlock (or the next foreground) grabs again.
  private var unlockWait = MirrorUnlockWait()
  private var unlockObserver: NSObjectProtocol?

  static let lastSnapshotKey = "last_snapshot"
  /// Story 242: writing Mindful Minutes is asked with the reads, where Health's sheet can show (not over a cover).
  static let grabShareTypes: Set<HKSampleType> = [HealthKitSource.mindfulType]
  static let sleepTargetKey = "sleep_target_hours"
  /// #301: seven hours until Igor picks another; a chosen one is kept in the settings.
  static let defaultSleepTarget: Double = 7
  static let sleepTargetRange: ClosedRange<Double> = 4...12

  /// For the copyable problem's `copy_error` line.
  var bugLogger: BugLogger { log.bugLogger }

  /// What the mirror needs of the app, and nothing else (bead context-grabber-4gg7: it took the whole app before).
  init(log: SessionLog, database: AppDatabase, dailyPush: DailyPushModel) {
    self.log = log
    self.database = database
    self.dailyPush = dailyPush
    source = HealthKitSource()
    if let raw = database.setting(Self.sleepTargetKey), let v = Double(raw), v > 0 { sleepTarget = v }
    if let raw = database.setting(Self.lastSnapshotKey), let json = JSValue.parse(raw),
      let stamp = json["timestamp"]?.string, let health = json["health"].flatMap(HealthData.init(json:))
    {
      snapshot = MirrorSnapshot(timestamp: stamp, health: health)
      todaySnapshot = snapshot
    }
    unlockObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil, queue: .main
    ) { [weak self] _ in Task { @MainActor in self?.grabAfterUnlock(reason: "unlock") } }
  }

  /// Story 446: the grab a locked phone turned away, once Health can answer. Through `refresh`, so it never puts up
  /// Health's sheet, and after any grab still running.
  private func grabAfterUnlock(reason: String) {
    guard unlockWait.waiting else { return }
    Task { [weak self] in
      await self?.grabTask?.value
      guard let self, unlockWait.waiting else { return }
      refresh(reason: reason)
    }
  }

  var grabbing: Bool { phase != nil }
  static let macHealthNote = "Health lives on your phone. This Mac has none."

  /// #396, story 226: the Today card's numbers onto the usage tile, keyed by the day of the grab (not of the look),
  /// so the tile never shows an older grab's steps as today's.
  private func publishToday() {
    guard let snapshot,
      let taken = ISO8601DateFormatter.withFraction.date(from: snapshot.timestamp)
        ?? ISO8601DateFormatter().date(from: snapshot.timestamp)
    else { return }
    let cards = MirrorText.cards(snapshot.health, weekly: snapshot.weekly, now: now(), clock: clock)
    UsageTileStore.writeToday(TodayGlance(cards: cards, day: AccessoryLog.dateKey(taken)))
    // #404, story 226: a grab can turn meditation green even while the home strip is off screen.
    refreshStrip()
  }

  var cards: [MetricCard] {
    MirrorText.cards(todaySnapshot?.health, weekly: todaySnapshot?.weekly ?? [:], now: now(), clock: clock)
  }

  func now() -> Double { fixedNow ?? jsMillis(Date()) }

  func setSleepTarget(_ hours: Double) {
    sleepTarget = hours
    database.setSetting(Self.sleepTargetKey, SummaryText.js(hours))
    log.event("ui", ["action": "sleep_target", "hours": hours])
  }

  // MARK: - grabbing

  /// One grab at a time; a second request while one runs is dropped (the running one is as fresh).
  func grab(reason: String) {
    startGrab(reason: reason, requestAuthorization: true)
  }

  /// Today's 30-minute grab. Story 446: quiet while a locked grab waits for the unlock or the next foreground.
  func timerGrab() {
    guard unlockWait.timerMayGrab else { return }
    grab(reason: "timer")
  }

  private func startGrab(reason: String, requestAuthorization: Bool) {
    guard grabTask == nil, hookStatus != "running" else { return }
    grabTask = Task { [weak self] in
      await self?.runGrab(reason: reason, requestAuthorization: requestAuthorization)
      self?.grabTask = nil
    }
  }

  /// #355: the home card's refresh when the app comes to the front. It runs in the background (`grab` never waits),
  /// the old numbers stay until the new land, and it grabs only when Health says asking would show no sheet (every
  /// type the grab asks for has been asked), so it can never put Health's sheet up by itself.
  func refresh(reason: String) {
    guard let hk = source as? HealthKitSource else { return }
    let log = self.log
    // Story 1630 (bead context-grabber-8dnk): a UI test that isn't about Health asks HealthKit nothing, so a crash
    // inside HealthKit's own logging on the simulator (bead context-grabber-2xyj) can't fail it.
    if ProcessInfo.processInfo.environment["GRABBER_HEALTH"] == "off" {
      log.event("mirror_refresh_skipped", ["reason": reason, "health_request_status": "health_off"])
      return
    }
    Task { [weak self] in
      guard let self, hookStatus != "running" else { return }
      guard grabTask == nil else {
        grabAfterUnlock(reason: reason)
        return
      }
      let started = Date()
      guard canReadHealth(reason: reason, started: started) else { return }
      let asked: MirrorUnlockWait.Asked
      do {
        let answer = try await hk.requestStatus(share: Self.grabShareTypes)
        guard grabTask == nil, canReadHealth(reason: reason, started: started) else { return }
        asked = answer == .unnecessary ? .noSheet : answer == .shouldRequest ? .wouldAsk : .cannotSay
      } catch {
        guard grabTask == nil, canReadHealth(reason: reason, started: started, error: error) else { return }
        asked = .failed("\(error)")
      }
      // Bead context-grabber-7mh6: a skip ends any wait for the unlock, so the 30-minute grab goes on.
      let waited = unlockWait.waiting
      switch unlockWait.refresh(asked) {
      case .grab: startGrab(reason: reason, requestAuthorization: false)
      case .skip(let status):
        log.event(
          "mirror_refresh_skipped", ["reason": reason, "health_request_status": status, "ended_unlock_wait": waited])
      }
    }
  }

  func grabNow(reason: String) async {
    grab(reason: reason)
    await grabTask?.value
  }

  private func runGrab(reason: String, requestAuthorization: Bool) async {
    let started = Date()
    grabStartedAt = started
    defer {
      phase = nil
      grabStartedAt = nil
    }
    let log = self.log
    log.event("mirror_grab", ["reason": reason, "source": source is HealthKitSource ? "healthkit" : "fixture"])
    if let hk = source as? HealthKitSource {
      guard canReadHealth(reason: reason, started: started),
        await prepareHealth(hk, requestAuthorization: requestAuthorization, reason: reason, started: started)
      else { return }
    }
    let grab = MirrorGrab(source: source, cache: fixtureCache ?? database.healthCache, clock: clock)
    let now = now()
    phase = "Today"
    let health = await grab.health(now: now)
    // Story 446 (#1671): the phone locked before Health answered today. Today keeps its last numbers: nothing is
    // published, saved or sent to Larry, and the grab runs again on unlock.
    if grab.sawLocked {
      _ = settle(grab, reason: reason, started: started, phase: "today")
      return
    }
    let stamp = fixedNow ?? jsMillis(Date())
    var snap = MirrorSnapshot(
      timestamp: isoString(stamp), health: health, weekly: snapshot?.weekly ?? [:],
      sleepBundle: snapshot?.sleepBundle, workoutsByDay: snapshot?.workoutsByDay ?? [:])
    todaySnapshot = snap  // today shows before the week arrives; stale bars beat none
    phase = "Week"
    let week = await grab.weekly(now: now)
    let workoutsByDay = await grab.workoutsByDay(now: now)
    let failures = settle(grab, reason: reason, started: started, phase: "week")
    // Story 446: locked mid-week, today's fresh numbers stay and the week keeps its last good one.
    if !failures.isLocked {
      snap.weekly = week.series
      snap.sleepBundle = week.sleepBundle
      snap.workoutsByDay = workoutsByDay
      snapshot = snap
      todaySnapshot = snap
      publishToday()
      // Stories 1611-1613: the week, summed up, to Larry; never the fixture week (the hook pins the time).
      if fixedNow == nil { dailyPush.afterGrab(snap) }
      let stored = JSValue.object([
        ("timestamp", .string(snap.timestamp)), ("health", health.json), ("location", .null),
        ("locationHistory", .array([])),
      ])
      database.setSetting(Self.lastSnapshotKey, stored.stringify())
    }
    let ms = Int(Date().timeIntervalSince(started) * 1000)
    log.event(
      "mirror_grabbed",
      [
        "ms": ms, "steps": health.steps as Any, "sleep_hours": health.sleepHours as Any,
        "heart_rate": health.heartRate as Any, "workouts": health.workouts.count,
        "series": week.series.count,
        "days_with_steps": (week.series[.steps]?.daily ?? []).filter { $0.value != nil }.count,
        "failed_queries": failures.reported.count, "locked_queries": failures.locked,
      ])
  }

  private func prepareHealth(
    _ hk: HealthKitSource, requestAuthorization: Bool, reason: String, started: Date
  ) async -> Bool {
    let log = self.log
    guard HealthKitSource.isAvailable else {
      log.event("health_auth", ["ok": false, "message": "Health is not available on this device"])
      if ProcessInfo.processInfo.isMacCatalystApp || ProcessInfo.processInfo.isiOSAppOnMac {
        note = Self.macHealthNote
      } else {
        // Story 156: the device has no Health, which no fix changes, so it files no report.
        problem = .grabber("Health is not available on this device.", context: "Today.grab", autoFile: false)
      }
      return false
    }
    guard requestAuthorization else { return true }
    phase = "Health access"
    do {
      try await hk.requestAuthorization(share: Self.grabShareTypes)
      guard canReadHealth(reason: reason, started: started) else { return false }
      log.event("health_auth", ["ok": true])
    } catch {
      guard canReadHealth(reason: reason, started: started, error: error) else { return false }
      // Not fatal: every query then fails on its own and reads "—".
      log.event("health_auth", ["ok": false, "message": "\(error)"])
    }
    return true
  }

  private func canReadHealth(reason: String, started: Date, error: Error? = nil) -> Bool {
    let lockedError = error.map(MirrorFailures.isHealthLocked) ?? false
    if !lockedError && UIApplication.shared.isProtectedDataAvailable { return true }
    problem = nil
    healthLocked(questions: lockedError ? 1 : 0, reason: reason, started: started, phase: "before")
    return false
  }

  /// The grab's failures to the log and the problem line. Story 446: the questions the locked phone turned away
  /// are one `health_locked` event, no problem and no report; every other failure shows and files as before.
  private func settle(_ grab: MirrorGrab, reason: String, started: Date, phase: String) -> MirrorFailures {
    let log = self.log
    let failures = MirrorFailures(grab.takeFailures())
    for f in failures.reported { log.event("health_query_failed", ["query": f.query, "message": f.message]) }
    // The phone's own cache, not Health: logged, never counted in the problem line below.
    for f in grab.takeCacheFailures() {
      log.event("error", ["where": "health_cache", "query": f.query, "message": f.message])
    }
    if failures.isLocked {
      healthLocked(questions: failures.locked, reason: reason, started: started, phase: phase)
    } else {
      unlockWait.answered()
    }
    if !failures.reported.isEmpty {
      let reported = failures.reported
      problem = .grabber(
        "Health did not answer \(reported.count) of the grab's questions; those read \u{2014}.", context: "Today.grab",
        extra: Dictionary(reported.map { ($0.query, JSONValue.string($0.message)) }, uniquingKeysWith: { a, _ in a }))
    } else {
      problem = nil
    }
    return failures
  }

  /// Story 446: the locked phone turned the grab away. One event, and the grab again once the phone is unlocked;
  /// if it already is (the lock lifted while the grab ran), once at once, never twice in a row.
  private func healthLocked(questions: Int, reason: String, started: Date, phase: String) {
    let available = UIApplication.shared.isProtectedDataAvailable
    log.event(
      "health_locked",
      [
        "questions": questions, "reason": reason, "phase": phase, "protected_data": available,
        "ms": Int(Date().timeIntervalSince(started) * 1000),
      ])
    unlockWait.lockedOut()
    if available && reason != "unlock_retry" { grabAfterUnlock(reason: "unlock_retry") }
  }

  // MARK: - exports

  func accessoryEntries() -> [AccessoryLogEntry]? {
    if let fixtureAccessory { return fixtureAccessory }
    guard let log = database.accessoryLog else { return nil }
    do {
      return try log.entries(since: jsDate(now() - Double(AccessoryLog.windowDays) * 24 * 3600 * 1000))
    } catch {
      self.log.event("error", ["where": "accessory_history", "message": "\(error)"])
      return nil
    }
  }

  /// Story 037: the last week's finished activities. Nil under the fixture hook, so its export stays the current
  /// app's byte for byte.
  func activityEntries() -> [ActivityEntry]? {
    if fixedNow != nil { return nil }
    guard let log = database.activityLog else { return nil }
    do {
      return try log.entries(since: jsDate(now() - Double(ActivityLog.windowDays) * 24 * 3600 * 1000))
    } catch {
      self.log.event("error", ["where": "activity_history", "message": "\(error)"])
      return nil
    }
  }

  /// Story 022: where this week and last went, from the trail. Nil under the fixture hook (its export stays the
  /// current app's byte for byte) and when the trail has no stays.
  func placesSummary() -> PlacesSummary? {
    if fixedNow != nil { return nil }
    guard let store = database.locations else { return nil }
    let started = Date()
    let now = Geo.ms(started)
    do {
      // ponytail: clusters two weeks of trail on the main actor at share time (about 35K points, ~40 ms on the
      // Mac); move it off the main actor if the share ever feels slow.
      let points = try store.points(since: PlacesSummaryText.readFrom(now: now))
      let clusters = StayClustering.cluster(points, knownPlaces: try store.knownPlaces())
      let summary = PlacesSummaryText.summary(clusters, now: now)
      log.event(
        "export_places",
        [
          "points": points.count, "stays": clusters.stays.count, "empty": summary == nil,
          "ms": Int(Date().timeIntervalSince(started) * 1000),
        ])
      return summary
    } catch {
      log.event("error", ["where": "export_places", "message": "\(error)"])
      return nil
    }
  }

  /// The summary (single line) or the raw share (indented), written to Documents/exports/ as well so a report or
  /// the simulator check can read exactly what went out.
  func export(_ kind: ExportKind) -> String? {
    guard let snap = snapshot else { return nil }
    let text: String
    if kind == .summary {
      text = MirrorGrab.summaryJSON(
        snap, accessory: accessoryEntries(), activities: activityEntries(), places: placesSummary(), clock: clock)
    } else {
      text = MirrorGrab.rawJSON(snap)
    }
    let file = Self.exportsDir.appendingPathComponent("\(kind.rawValue).json")
    do {
      try FileManager.default.createDirectory(at: Self.exportsDir, withIntermediateDirectories: true)
      try text.write(to: file, atomically: true, encoding: .utf8)
    } catch {
      log.event("error", ["where": "export_file", "kind": kind.rawValue, "message": "\(error)"])
    }
    log.event("export", ["kind": kind.rawValue, "bytes": text.utf8.count, "grabbed": snap.timestamp])
    return text
  }

  static var exportsDir: URL {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("exports")
  }

  // MARK: - the simulator's fixture hook

  /// GRABBER_MIRROR=fixture: the bundled week, moved to this week, answered without HealthKit.
  /// GRABBER_MIRROR=healthkit: the same week saved into this device's Health store, then grabbed from HealthKit.
  /// Either way the fixture as grabbed goes to Documents/exports/fixture.json and both exports are written, for the
  /// smoke to check and a person to diff.
  func runFixtureHook(_ mode: String) async {
    hookStatus = "running"
    await run(mode)
    if hookStatus == "running" { hookStatus = "failed" }
  }

  private func run(_ mode: String) async {
    let log = self.log
    let parsed = await Task.detached { () -> HealthFixture? in
      guard let url = Bundle.main.url(forResource: "mirror-fixture", withExtension: "json"),
        let text = try? String(contentsOf: url, encoding: .utf8)
      else { return nil }
      return HealthFixture(json: text)
    }.value
    guard let base = parsed else {
      log.event("error", ["where": "mirror_fixture", "message": "mirror-fixture.json missing from the bundle"])
      return
    }
    let day = 86_400_000.0
    let days = ((jsMillis(Date()) - base.now) / day).rounded(.down)
    var fx = base.shifted(by: days * day, clock: clock)
    fx.timeZone = TimeZone.current.identifier
    if mode == "healthkit" {
      var writer = HealthFixtureWriter()
      writer.note = { name, fields in log.event(name, fields) }
      do {
        let saved = try await writer.save(fx)
        fx = saved.fixture
        log.event("mirror_fixture_saved", ["samples": saved.count, "source": saved.source, "dropped": saved.dropped])
      } catch {
        log.event("error", ["where": "mirror_fixture_save", "message": "\(error)"])
        return
      }
    } else {
      source = FixtureHealthSource(fx)
    }
    fixedNow = fx.now
    fixtureCache = try? HealthCache(db: SQLiteDatabase())
    let db = try? SQLiteDatabase()
    if let db, let acc = try? AccessoryLog(db: db) {
      for a in fx.accessory {
        _ = try? db.run(
          "INSERT INTO accessory_log (item_id, item_name, logged_at, date_key) VALUES (?, ?, ?, ?)",
          [.text(a.itemId), .text(a.itemName), .int(a.loggedAt), .text(a.dateKey)])
      }
      fixtureAccessory = try? acc.entries(since: jsDate(fx.now - Double(AccessoryLog.windowDays) * day))
    }
    do {
      try FileManager.default.createDirectory(at: Self.exportsDir, withIntermediateDirectories: true)
      try (fx.json.stringify() + "\n").write(
        to: Self.exportsDir.appendingPathComponent("fixture.json"), atomically: true, encoding: .utf8)
    } catch {
      log.event("error", ["where": "mirror_fixture_file", "message": "\(error)"])
    }
    let grabTask = Task { await runGrab(reason: "hook", requestAuthorization: true) }
    self.grabTask = grabTask
    await grabTask.value
    self.grabTask = nil
    _ = export(.summary)
    _ = export(.raw)
    log.event("mirror_fixture_done", ["mode": mode, "now": isoString(fx.now), "time_zone": fx.timeZone])
    hookStatus = "done"
  }
}

enum ExportKind: String {
  case summary, raw
}

extension BugProblem {
  /// A failure on screen, BugKit's copyable problem, with CG's build line (the sha and the branch). It files an
  /// automatic report when it shows (story 155); `autoFile: false` for one that is no bug (story 156).
  static func grabber(
    _ message: String, context: String, extra: [String: JSONValue] = [:], autoFile: Bool = true
  ) -> BugProblem {
    BugProblem(
      message: message, context: context, build: "\(BuildInfo.sha) \(BuildInfo.branch)", extra: extra,
      autoFile: autoFile)
  }
}
