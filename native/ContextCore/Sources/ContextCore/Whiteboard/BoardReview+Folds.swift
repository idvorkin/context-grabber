//  Check 5 (spec 2026-11-23-board-interaction-review-design.md, *The checks*; story 1254): a fold hides its section and
//  nothing else. Ink written under a header while it was folded stays out when it folds again (story 1231), ink written
//  into the open section joins it, and a fold again hides nothing older that the last one didn't (story 1232). By place
//  (bead context-grabber-8ao5.5): a section runs from its header down to where it ends (story 856), so a fold never
//  hides ink that starts below ink it leaves showing; judged only when the fold step names the header's own strokes.

#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

extension BoardReview {
  static func foldSwallowed(_ pass: Pass) -> [Finding] {
    var out: [Finding] = []
    for (i, step) in pass.steps.enumerated() where step.kind == "fold" {
      guard let fold = step.fold, fold.folded ?? true else { continue }
      let before = pass.states[i]
      let after = pass.states[i + 1]
      guard let last = before.folds[fold.header] else { continue }
      let extra = Set(fold.held).subtracting(last.held)
      guard !extra.isEmpty else { continue }
      let writtenFolded = Set(
        (0..<i).flatMap { j in
          pass.states[j].folds[fold.header]?.folded == true
            ? (pass.steps[j].changes ?? []).filter { $0.before == nil && $0.after != nil }.map(\.id) : []
        })
      let newer = extra.filter { writtenFolded.contains($0) }
      let older = extra.filter { id in
        guard let added = after.units[id]?.added else { return true }
        return last.at.map { added <= $0 } ?? false
      }
      let ids = Array(newer.isEmpty ? older : newer)
      if let past = pastSectionEnd(pass, step: i, fold: fold, extra: extra.subtracting(ids)) { out.append(past) }
      guard !ids.isEmpty else { continue }
      let boxes = ids.compactMap { after.units[$0]?.box }
      let times = ids.compactMap { after.units[$0]?.added }
      var evidence = [
        Evidence("header", fold.header),
        Evidence(
          "held", "\(strokes(Array(last.held), in: before)) at its last fold, \(strokes(fold.held, in: after)) now"),
        Evidence("extra", "\(many(strokes(ids, in: after))): \(list(ids))"),
        Evidence("box", union(boxes).map(box) ?? "none"),
      ]
      if let first = times.min(), let lastT = times.max() {
        evidence.append(Evidence("written", "\(num(first))..\(num(lastT))"))
      }
      out.append(
        pass.finding(
          5, .bug, step: i, story: newer.isEmpty ? 1232 : 1231, ids: ids,
          newer.isEmpty
            ? "folding \(fold.header) again hid \(many(strokes(ids, in: after))) its last fold didn't"
            : "folding \(fold.header) hid \(many(strokes(ids, in: after))) written while it was folded", evidence))
    }
    return out
  }

  /// Ink of Igor's written this session while the header was open, hidden by the fold though it starts at or below the
  /// bottom of ink under the header that the fold left showing: past where the section ends. The boxes are the board's
  /// before the step, since a fold slides what is after the section up. Nil without the header's own strokes, which
  /// would otherwise read as ink under it.
  static func pastSectionEnd(
    _ pass: Pass, step i: Int, fold: BoardSessionRecord.Fold, extra: Set<String>
  ) -> Finding? {
    guard let row = fold.row, !row.isEmpty else { return nil }
    let before = pass.states[i]
    let after = pass.states[i + 1]
    let own = Set(row).union([fold.header])
    guard let headerBox = union(own.compactMap { before.units[$0]?.box }) else { return nil }
    let header = rect(headerBox)
    let held = Set(fold.held)
    let showing = before.units.filter { id, unit in
      !unit.hidden && !own.contains(id) && !held.contains(id) && after.showing(id)
        && BoardOutline.below(rect(unit.box), header)
    }
    var past: [(id: String, below: String)] = []
    for id in extra.sorted() {
      guard let ink = before.units[id], ink.owner == "igor", ink.added != nil, !ink.hidden else { continue }
      let above = showing.filter { $0.value.box.maxY <= ink.box.y + tolerance }
      guard let nearest = above.max(by: { ($0.value.box.maxY, $1.key) < ($1.value.box.maxY, $0.key) }) else {
        continue
      }
      past.append((id, nearest.key))
    }
    guard !past.isEmpty else { return nil }
    let ids = past.map(\.id)
    let lines = Array(Set(past.map(\.below))).sorted()
    let evidence = [
      Evidence("header", fold.header),
      Evidence("past", "\(many(strokes(ids, in: before))): \(list(ids))"),
      Evidence("box", union(ids.compactMap { before.units[$0]?.box }).map(box) ?? "none"),
      Evidence("showing", "\(list(lines)) at \(union(lines.compactMap { before.units[$0]?.box }).map(box) ?? "none")"),
    ]
    return pass.finding(
      5, .bug, step: i, story: 856, ids: ids,
      "folding \(fold.header) hid \(many(strokes(ids, in: before))) written past the section's end, below ink it left showing",
      evidence)
  }
}
