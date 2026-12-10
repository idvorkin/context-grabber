//  Story 3000 (bead context-grabber-r1s9): iOS hands the trail a fix every 15 s while the phone sits still; the trail
//  keeps one per two minutes, and every fix more than 25 m on (`LocationStillThin`). Only kept fixes are stored, handed
//  to the live context and counted toward an archive run (story 2052). One `location_thin` line per still stretch,
//  when the phone moves on or tracking stops, says what was dropped. Spec: the native Places design, "A still phone does not go quiet".

import ContextCore
import Foundation

extension LocationTracker {
  /// The fixes of one delivery worth keeping.
  func thinWhileStill(_ points: [LocationPoint]) -> [LocationPoint] {
    let (kept, ended) = stillThin.keep(points)
    if let ended { logThin(ended) }
    return kept
  }

  /// Tracking stopped or started: the open still stretch is logged and the next fix starts afresh.
  func endStillStretch() {
    if let ended = stillThin.end(at: Date().timeIntervalSince1970 * 1000) { logThin(ended) }
  }

  private func logThin(_ stretch: LocationStillThin.Stretch) {
    log.event(
      "location_thin",
      ["dropped": stretch.dropped, "kept": stretch.kept, "minutes": Int((stretch.durationMs / 60_000).rounded())])
  }
}
