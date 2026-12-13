//  Story 3000 (bead context-grabber-r1s9): iOS hands the trail a fix every 15 s while the phone sits still; the trail
//  keeps one per two minutes, and every fix more than 25 m on (`LocationStillThin`). Only kept fixes are stored, handed
//  to the live context and counted toward an archive run (story 2052). A still stretch of 10 minutes or more gets a
//  `location_thin` line when the phone moves on or tracking stops; shorter ones, mostly one jittery fix ending a
//  stretch, are counted on the next `location_point` line (bead context-grabber-8oei). Spec: the native Places design,
//  "A still phone does not go quiet".

import ContextCore
import Foundation

extension LocationTracker {
  /// The fixes of one delivery worth keeping.
  func thinWhileStill(_ points: [LocationPoint]) -> [LocationPoint] {
    let (kept, ended) = stillThin.keep(points)
    thinLog.fold(ended).forEach(logThin)
    return kept
  }

  /// Tracking stopped or started: the open still stretch is logged and the next fix starts afresh.
  func endStillStretch() {
    if let ended = stillThin.end(at: Date().timeIntervalSince1970 * 1000) { thinLog.fold([ended]).forEach(logThin) }
  }

  private func logThin(_ stretch: LocationStillThin.Stretch) {
    log.event(
      "location_thin",
      ["dropped": stretch.dropped, "kept": stretch.kept, "minutes": Int((stretch.durationMs / 60_000).rounded())])
  }
}
