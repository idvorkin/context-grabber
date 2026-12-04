//  Story 1371 (context-grabber-hxzv): a touch's zoom is read past the app's own redraw nudge, and the log says when the
//  nudge ran during a touch, so a Pencil stroke landing in it isn't logged `zoomed`.

import ContextCore
import UIKit

extension PaperHost {
  enum RedrawNudge {
    case frame
    case zoom(PaperProbe.ZoomNudge)
  }

  /// The board's zoom as a touch reads it: the nudge's base while the nudge has it set off.
  var settledZoom: CGFloat {
    let zoom = paper.scrollConfiguration.zoomScale
    guard case .zoom(let nudge)? = redrawNudge else { return zoom }
    return PaperProbe.settledZoom(zoom, nudge: nudge)
  }

  private func nudgeBegan(_ nudge: RedrawNudge) {
    redrawNudge = nudge
    if touchesDown > 0 { run?.appNudged = true }
  }

  /// Whether the view went back to where it was.
  func nudgeFrame(from frame: CGRect, step: CGFloat) async -> Bool {
    nudgeBegan(.frame)
    defer { redrawNudge = nil }
    paper.contentVisibleFrame = frame.offsetBy(dx: 0, dy: step)
    let nudgedFrame = paper.contentVisibleFrame
    try? await Task.sleep(for: .seconds(0.05))
    guard touchesDown == 0, PaperProbe.restoresView(current: paper.contentVisibleFrame, nudged: nudgedFrame) else {
      return false
    }
    paper.contentVisibleFrame = frame
    return true
  }

  /// Whether the zoom and the view went back to where they were.
  func nudgeZoom(from zoom: CGFloat, to nudged: CGFloat, frame: CGRect) async -> Bool {
    let config = paper.scrollConfiguration
    config.zoomScale = nudged
    let nudge = PaperProbe.ZoomNudge(base: zoom, nudged: config.zoomScale)
    nudgeBegan(.zoom(nudge))
    defer { redrawNudge = nil }
    let nudgedFrame = paper.contentVisibleFrame
    try? await Task.sleep(for: .seconds(0.05))
    guard let restore = PaperProbe.zoomToRestore(current: config.zoomScale, nudge: nudge) else { return false }
    let restoreFrame =
      touchesDown == 0 && PaperProbe.restoresView(current: paper.contentVisibleFrame, nudged: nudgedFrame)
    config.zoomScale = restore
    if restoreFrame { paper.contentVisibleFrame = frame }
    return restoreFrame
  }
}
