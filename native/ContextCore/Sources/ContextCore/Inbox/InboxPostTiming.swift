//  Story 1112 (bead context-grabber-tadl): a board's *Send to Larry* goes through the outbox, and may wait there. Its
//  `post` event (spec 2026-11-16-whiteboard-board-ops-design.md, *What the board says about its own sending*) is begun
//  when the picture is taken (the build, the draw and encode times, its size) and finished as the outbox sends it:
//  when the message left and how long the image and strokes took to go up. Each try finishes its own; the item keeps
//  the begun one.

#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

/// How long this try's image and strokes took to go up.
struct InboxPostTook {
  var upload: Duration?
  var strokes: Duration?
}

extension InboxItem {
  /// The item as this try's message carries it: a board's picture with its send finished and added to its events, and
  /// the build named; any other item as it is.
  func sending(_ took: InboxPostTook, at t: Int64) -> InboxItem {
    guard var timing = post, var picture = whiteboard, picture.report != nil else { return self }
    timing.t = t
    timing.uploadMs = took.upload.flatMap(WhiteboardTimings.ms)
    timing.strokesMs = took.strokes.flatMap(WhiteboardTimings.ms)
    picture.report?.events.append(.post(timing))
    if picture.build?.isEmpty ?? true { picture.build = timing.build }
    var item = self
    item.whiteboard = picture
    return item
  }
}
