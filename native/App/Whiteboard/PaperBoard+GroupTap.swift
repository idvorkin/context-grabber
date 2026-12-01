//  A board on paper: a finger tap on any stroke of a group selects the whole group, ready to drag (story 947, #947).

import ContextCore
import PaperKit
import UIKit

extension PaperBoardController {
  struct TappedGroup {
    var name: String
    var names: Set<String>
    var ids: Set<MarkupOrderedSet.ElementID>
  }

  func tappedInk(at: CGPoint, slop: CGFloat, strokes: [BoardOps.Stroke], in markup: PaperMarkup, moments: Set<Int64>)
    -> TapPick.InkHit?
  {
    guard let hit = model.outline(of: strokes).tap(at: at, slop: slop, moments: moments) else { return nil }
    let kind: TapPick.InkKind
    let name: String
    let names: Set<String>
    switch hit {
    case .group(let group, let members):
      (kind, name, names) = (.group, group, Set(members))
    case .theirs(let moment, let members):
      (kind, name, names) = (.theirs, "theirs-\(moment)", Set(members))
    }
    let ids = groupElements(names, in: markup, strokes: strokes)
    guard !ids.isEmpty else { return nil }
    return .init(kind: kind, target: TappedGroup(name: name, names: names, ids: ids), selected: ids == paper.selection)
  }

  /// The markup's elements for these strokes' names, found again each time: PaperKit's ids change as the ink does.
  func groupElements(_ names: Set<String>, in markup: PaperMarkup, strokes: [BoardOps.Stroke]? = nil)
    -> Set<MarkupOrderedSet.ElementID>
  {
    let strokes = strokes ?? opStrokes(markup).strokes
    let elements = markup.subelements.strokes
    return Set(
      strokes.indices.filter { strokes[$0].ids.contains(where: names.contains) }
        .compactMap { elements.indices.contains($0) ? elements[$0].elementID : nil })
  }

  /// The group selected, as a lasso round it would select it. PaperKit makes its own selection for the same tap after
  /// the lift, which goes back to the group (`reselectGroupTap`); a finger that draws leaves a dot, taken back as a
  /// ghost tap's is. A beat later the log says whether it held.
  func select(_ hit: TapPick.InkHit, tappedAt at: CGPoint, beganAt: Date) {
    let group = hit.target
    let now = CACurrentMediaTime()
    let isGroup = hit.kind == .group
    let hold = isGroup ? PaperProbe.groupTapSeconds : 1.0
    let until = now + hold
    groupTap = (group.names, until)
    if fingersDraw {
      ghostTap = TapDot(
        at: at, beganAt: beganAt, time: now, within: isGroup ? hold : PaperProbe.tapDotSeconds,
        selection: (until, isGroup))
    }
    let ids = group.ids
    paper.selection = ids
    // As PaperKit's own selection callback would: Larry hears what is selected, and To text shows beside it.
    model.selectionChanged(Set(ids.map(Self.key)))
    showToText()
    let event: [String: Any] = [
      "action": "group_tap", "board": model.board.id, "at": point(at), "group": group.name, "kind": hit.kind.rawValue,
      "strokes": ids.count, "controls": model.overlays.list.count,
      "touch_mode": name(paper.directTouchMode), "fingers_draw": fingersDraw, "selected": paper.selection.count,
    ]
    log.event("whiteboard", event)
    Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(hold + 0.2))
      guard let self else { return }
      let wanted = self.paper.markup.map { self.groupElements(group.names, in: $0) } ?? []
      let held = !wanted.isEmpty && self.paper.selection == wanted
      let ours = self.groupTap?.until == until
      self.log.event(
        "whiteboard",
        [
          "action": "group_tap_held", "board": self.model.board.id, "group": group.name, "kind": hit.kind.rawValue,
          "held": held,
          "selected": self.paper.selection.count, "strokes": wanted.count, "touched_since": !ours,
        ])
      if ours { self.groupTap = nil }
    }
  }

  /// Story 947: the group a tap selected, selected again with no touch since. Taking back the tap's dot left nothing
  /// selected on the simulator, with no selection callback (2026-11-22: `group_tap_held` held false, selected 0).
  func reselectGroupTap(until: Double, why: String) {
    guard let tap = groupTap, tap.until == until, CACurrentMediaTime() < until, let markup = paper.markup,
      paper.undoManager?.isUndoing != true, paper.undoManager?.isRedoing != true
    else { return }
    let wanted = groupElements(tap.names, in: markup)
    guard !wanted.isEmpty, paper.selection != wanted else { return }
    log.event(
      "whiteboard",
      [
        "action": "group_tap_put_back", "board": model.board.id, "why": why, "had": paper.selection.count,
        "to": wanted.count,
      ])
    paper.selection = wanted
    model.selectionChanged(Set(wanted.map(Self.key)))
    showToText()
  }
}
