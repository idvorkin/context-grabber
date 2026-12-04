//  Story 1371 (context-grabber-hxzv): a touch is logged `zoomed` only when the zoom really changed. The app's own redraw
//  nudge (story 650) sets the zoom a hair off and back; a touch landing in it read the nudged zoom at one end, and the log
//  called a Pencil stroke a zoom.

#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

#if canImport(CoreGraphics)
  import CoreGraphics
#endif

extension PaperProbe {
  /// The app's redraw nudge while it runs: the zoom it set the board to, and the zoom it comes back to.
  public struct ZoomNudge: Sendable {
    public var base: CGFloat
    public var nudged: CGFloat

    public init(base: CGFloat, nudged: CGFloat) {
      self.base = base
      self.nudged = nudged
    }
  }

  /// The zoom a touch reads: while the board shows the nudge's zoom, the zoom it comes back to.
  public static func settledZoom(_ zoom: CGFloat, nudge: ZoomNudge?) -> CGFloat {
    zoomToRestore(current: zoom, nudge: nudge) ?? zoom
  }

  public static func zoomToRestore(current: CGFloat, nudge: ZoomNudge?) -> CGFloat? {
    guard let nudge, abs(current - nudge.nudged) < 0.000_1 else { return nil }
    return nudge.base
  }

  public static func restoresView(current: CGRect, nudged: CGRect) -> Bool { current == nudged }

  /// How far the zoom went, in thousandths: the log rounds `zoom_from` and `zoom_to` to hundredths.
  public static func zoomChange(from: CGFloat, to: CGFloat) -> Int {
    Int(((to - from) * 1000).rounded())
  }

  /// A touch zoomed when its settled zoom moved at all: a pinch of a hundredth counts, the nudge never does.
  public static func zoomed(from: CGFloat, to: CGFloat) -> Bool { abs(to - from) > 0.001 }
}
