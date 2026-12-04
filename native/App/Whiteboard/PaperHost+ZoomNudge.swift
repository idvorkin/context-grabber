//  Story 1371 (context-grabber-hxzv): a touch's zoom is read past the app's own redraw nudge, and the log says when the
//  nudge ran during a touch, so a Pencil stroke landing in it isn't logged `zoomed`.

import ContextCore
import UIKit

extension PaperHost {
  /// The board's zoom as a touch reads it: the nudge's base while the nudge has it set off.
  var settledZoom: CGFloat { PaperProbe.settledZoom(paper.scrollConfiguration.zoomScale, nudge: zoomNudge) }

  /// The redraw nudge begins (`base` and `nudged` equal when it moves the view instead): the touch going is marked.
  func nudgeBegan(base: CGFloat, nudged: CGFloat) {
    zoomNudge = PaperProbe.ZoomNudge(base: base, nudged: nudged)
    run?.appNudged = true
  }

  /// The nudge is over and the zoom is back.
  func nudgeEnded() { zoomNudge = nil }
}
