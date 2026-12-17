//  Stories 2061–2064 (spec 2026-12-16-larry-today-widget-design.md): the Larry today widget's reading, asked of the
//  Cockpit by the widget itself and kept in the App Group, so a failed read leaves the last good one on screen.

import ExtensionCore
import Foundation
import OSLog

enum LarryTodayStore {
  static let kind = "LarryToday"
  private static let key = "larry_today"
  private static var defaults: UserDefaults? { UserDefaults(suiteName: UsageTileStore.group) }
  /// The extension has no session log; these lines are read with `log show`.
  private static let log = Logger(subsystem: "com.idvorkin.grabbernative", category: "larry-today")

  static func read() -> LarryToday? { LarryToday.decode(defaults?.data(forKey: key)) }

  private static func write(_ today: LarryToday) {
    guard let data = today.encoded() else { return }
    defaults?.set(data, forKey: key)
  }

  /// Igor's Cockpit; on a simulator only the one the app's last launch was given.
  static var cockpit: URL? {
    #if targetEnvironment(simulator)
      LarryToday.cockpit(simulator: true, left: defaults?.string(forKey: LarryToday.simulatorCockpitKey))
    #else
      LarryToday.cockpit(simulator: false, left: nil)
    #endif
  }

  /// Asks the Cockpit and keeps a good answer. Returns what is kept afterwards: the new reading, or after a failed
  /// read the last good one (nil before any).
  static func refresh(from source: String, now: Date = Date()) async -> LarryToday? {
    guard let cockpit, let url = LarryToday.feedURL(cockpit: cockpit) else {
      log.notice("refresh from=\(source, privacy: .public) skipped: no Cockpit address")
      return read()
    }
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    do {
      let (data, response) = try await URLSession.shared.data(for: request)
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard status == 200 else {
        log.error("refresh from=\(source, privacy: .public) status=\(status, privacy: .public)")
        return read()
      }
      let today = try LarryToday.read(data, at: now, cockpit: cockpit)
      write(today)
      log.notice(
        "refresh from=\(source, privacy: .public) ok top=\(today.top.count, privacy: .public) asks=\(today.asks.count, privacy: .public)"
      )
      return today
    } catch {
      log.error("refresh from=\(source, privacy: .public) failed: \(String(describing: error), privacy: .public)")
      return read()
    }
  }
}
