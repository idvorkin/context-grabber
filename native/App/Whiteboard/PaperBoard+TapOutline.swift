//  A board on paper: as a finger lands, a faint dashed outline round what its tap will pick (story 1370, #1386). What
//  a tap selects doesn't change; the outline only names it beforehand. Drawn over the board, never into it.

import ContextCore
import PaperKit
import UIKit

/// Story 1370: the outline showing, and the finger it is for.
@MainActor
final class BoardTapOutline {
  var layer: CAShapeLayer?
  var touch: ObjectIdentifier?
  var box: CGRect = .null
  var start: CGPoint = .zero
  var expiry: Task<Void, Never>?
}

extension PaperBoardController {
  typealias TapPick = WhiteboardTapPick<TappedGroup, TextGlyphs>

  var tapOnSelectionMenu: Bool { PaperProbe.isSelectionMenu(run?.startView ?? "") }

  func tapPick(at: CGPoint, onMenu: Bool) -> TapPick {
    let reach = WhiteboardTurn.tapReach / max(screenScale, 0.01)
    let markup = paper.markup
    var strokes: [BoardOps.Stroke]?
    func boardStrokes(_ markup: PaperMarkup) -> [BoardOps.Stroke] {
      if let strokes { return strokes }
      let converted = opStrokes(markup).strokes
      strokes = converted
      return converted
    }

    return TapPick.choose(
      onMenu: onMenu, inMargin: at.x < BoardMargin.width, marksShowing: !model.ghosts.isEmpty,
      controlsShowing: !model.overlays.list.isEmpty,
      onControl: model.overlays.hit(at, tolerance: 4 / max(screenScale, 0.01)) != nil,
      editing: reword.editing != nil,
      insideSelection: WhiteboardMarkChoice.onSelection(selectionBox, at: at, reach: reach, onMark: false),
      ink: {
        guard model.editable, let markup else { return nil }
        let moments = model.opLedger.theirs(board: model.board.id)
        guard !model.strokeMeta.groups.isEmpty || !moments.isEmpty else { return nil }
        if model.texts.isEmpty {
          let nearInk = markup.subelements.strokes.contains {
            let frame = $0.renderFrame
            return !frame.isNull && at.x >= frame.minX - reach && at.x <= frame.maxX + reach
              && at.y >= frame.minY - reach && at.y <= frame.maxY + reach
          }
          guard nearInk else { return nil }
        }
        return tappedInk(at: at, slop: reach, strokes: boardStrokes(markup), in: markup, moments: moments)
      },
      text: {
        guard let markup, let glyphs = keptTextGlyphs(at: at, in: markup) else { return nil }
        return .init(glyphs: glyphs, selected: glyphs.keys == Set(paper.selection.map(Self.key)))
      },
      selectText: { glyphs in
        guard let markup else { return nil }
        return tappedText(glyphs, in: markup, strokes: boardStrokes(markup))
      },
      reachesMark: { model.reachesMark(at: at, zoom: screenScale) })
  }

  func tapOutlineDown(_ touch: UITouch) {
    guard touch.type == .direct else { return }
    hideTapOutline()
    guard fingersDown == 1, model.editable else { return }
    let at = lines.columnPoint(of: touch.location(in: lines))
    guard let outline = tapPick(at: at, onMenu: tapOnSelectionMenu).outline else { return }
    let box: CGRect
    switch outline {
    case .selection:
      box = selectionBox
    case .ink(let group):
      box = group.ids.map(Self.key).compactMap { inkFrames[$0] }.reduce(CGRect.null) { $0.union($1) }
    }
    guard !box.isNull else { return }
    showTapOutline(box, for: touch)
  }

  /// Story 1370: the finger moved farther than a tap may: it pans or draws now, so the outline goes.
  func tapOutlineMoved(_ touch: UITouch) {
    guard tapOutline.touch == ObjectIdentifier(touch) else { return }
    let at = touch.location(in: view)
    let travel = hypot(at.x - tapOutline.start.x, at.y - tapOutline.start.y)
    if !PaperProbe.isFingerTap(travel: travel, seconds: 0, fingers: 1) { hideTapOutline() }
  }

  func tapOutlineConfirmed(_ pick: TapPick, at: CGPoint) {
    let box = tapOutline.box
    if model.editable {
      log.event(
        "whiteboard",
        [
          "action": "tap_outline", "board": model.board.id, "pick": pick.name, "outlined": !box.isNull,
          "at": point(at), "box": rect(box),
        ])
    }
    guard !box.isNull, LaunchHooks.current.whiteboard.tapOutlineLinger else {
      hideTapOutline()
      return
    }
    tapOutline.expiry?.cancel()
    tapOutline.touch = nil
    tapOutline.expiry = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(3))
      guard !Task.isCancelled else { return }
      self?.hideTapOutline()
    }
  }

  func tapOutlineEnded(_ touch: UITouch) {
    if tapOutline.touch == ObjectIdentifier(touch) { hideTapOutline() }
  }

  private func showTapOutline(_ box: CGRect, for touch: UITouch) {
    let pad: CGFloat = 4 / max(screenScale, 0.01)
    let padded = box.insetBy(dx: -pad, dy: -pad)
    let topLeft = lines.convert(lines.spot(of: padded.origin), to: view)
    let bottomRight = lines.convert(lines.spot(of: CGPoint(x: padded.maxX, y: padded.maxY)), to: view)
    let frame = CGRect(
      x: topLeft.x, y: topLeft.y, width: bottomRight.x - topLeft.x, height: bottomRight.y - topLeft.y)
    let layer = CAShapeLayer()
    layer.path = UIBezierPath(roundedRect: frame, cornerRadius: 6).cgPath
    layer.fillColor = nil
    layer.strokeColor =
      UIColor.secondaryLabel.withAlphaComponent(0.45).resolvedColor(with: view.traitCollection).cgColor
    layer.lineWidth = 1.5
    layer.lineDashPattern = [5, 4]
    view.layer.addSublayer(layer)
    tapOutline.layer = layer
    tapOutline.box = box
    tapOutline.touch = ObjectIdentifier(touch)
    tapOutline.start = touch.location(in: view)
    // Held longer than a tap, it's a hold (the hold menu's): the outline goes then too.
    tapOutline.expiry = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(0.5))
      guard !Task.isCancelled else { return }
      self?.hideTapOutline()
    }
  }

  private func hideTapOutline() {
    tapOutline.expiry?.cancel()
    tapOutline.expiry = nil
    tapOutline.layer?.removeFromSuperlayer()
    tapOutline.layer = nil
    tapOutline.box = .null
    tapOutline.touch = nil
  }
}
