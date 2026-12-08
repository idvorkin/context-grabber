//  Story 2052: location points stored while Grabber isn't on screen start an archive run, at most one per 15 minutes
//  (`LocationArchiveTrigger`), so places reach the Cockpit without waiting for a Health wake or the four-hourly run,
//  which iOS may never give. The run is the archive's ordinary one, short, under a background assertion. Each run or
//  delivery during a run logs `location_archive` with the deliveries skipped since and the battery, to read a day's drain beside it.
//  Spec: the stats archive design, "Places as they come".

import ContextCore
import UIKit

@MainActor
final class LocationArchiveUploads {
  /// The pages one run sends: a quarter hour of points is a page or two; the rest waits for the next.
  static let maxPages = 5

  private let log: SessionLog
  private let archive: ArchiveModel
  private var trigger = LocationArchiveTrigger()
  private var assertion = UIBackgroundTaskIdentifier.invalid
  private var sending = 0

  init(log: SessionLog, archive: ArchiveModel) {
    self.log = log
    self.archive = archive
  }

  /// Points were just stored.
  func pointsStored() {
    let decision = trigger.points(
      nowMs: Int64(Date().timeIntervalSince1970 * 1000),
      onScreen: UIApplication.shared.applicationState == .active, running: archive.isRunning,
      lastRunStartedMs: archive.lastRunStarted.map { Int64($0.timeIntervalSince1970 * 1000) })
    switch decision {
    case .onScreen, .tooSoon: return
    case .duringRun:
      log.event("location_archive", fields(decision))
      archive.noteSkipped("location")  // story 2054: the run passes once more before it ends
    case .run:
      log.event("location_archive", fields(decision))
      send()
    }
  }

  /// The decision, the deliveries skipped since the last line, and the battery's level (0–100, -1 unknown) and state.
  private func fields(_ decision: LocationArchiveTrigger.Decision) -> [String: Any] {
    let device = UIDevice.current
    device.isBatteryMonitoringEnabled = true
    let level = device.batteryLevel
    return [
      "decision": decision.rawValue, "skipped": trigger.takeSkipped(),
      "battery": level < 0 ? -1 : Int((level * 100).rounded()), "charging": Self.name(device.batteryState),
      "locked": !UIApplication.shared.isProtectedDataAvailable,
    ]
  }

  private static func name(_ state: UIDevice.BatteryState) -> String {
    switch state {
    case .charging: "charging"
    case .full: "full"
    case .unplugged: "unplugged"
    case .unknown: "unknown"
    @unknown default: "unknown"
    }
  }

  /// A short run under a background assertion; if the time runs out the run stops where its last page left it.
  private func send() {
    end(sending)
    sending += 1
    let mine = sending
    let run = archive.run(reason: "location", maxPages: Self.maxPages)
    assertion = UIApplication.shared.beginBackgroundTask(withName: "location_archive") { [weak self] in
      MainActor.assumeIsolated {
        self?.log.event("location_archive", ["action": "background_time_up"])
        self?.archive.cancel()
        self?.end(mine)
      }
    }
    Task {
      await run.value
      end(mine)
    }
  }

  private func end(_ mine: Int) {
    guard mine == sending, assertion != .invalid else { return }
    UIApplication.shared.endBackgroundTask(assertion)
    assertion = .invalid
  }
}
