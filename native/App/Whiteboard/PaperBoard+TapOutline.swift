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
  var start: CGPoint = .zero
  var expiry: Task<Void, Never>?
}

extension PaperBoardController {
  /// Story 1370: what a tap at `at` (board points) will pick, asking the board's own hit tests in the tap's own order
  /// (`WhiteboardTapPick`), and stopping at the first that answers.
  func tapPick(at: CGPoint) -> (pick: WhiteboardTapPick, names: Set<String>) {
    var under = WhiteboardTapPick.Under()
    under.inMargin = at.x < BoardMargin.width
    under.marksShowing = model.ghosts.count > 0
    under.onControl = model.overlays.hit(at, tolerance: 4 / max(screenScale, 0.01)) != nil
    under.wordsOpen = reword.editing != nil
    guard WhiteboardTapPick.choose(under) == .paperKit else { return (WhiteboardTapPick.choose(under), []) }
    if selectionKeeps(at: at) != nil { return (.selection, []) }
    if let group = tappedGroup(at: at) { return (.group, group.names) }
    if let theirs = tappedTheirs(at: at) { return (.theirs, theirs.names) }
    if let text = tappedText(at: at) { return (.text, text.names) }
    return (.paperKit, [])
  }

  /// Story 1370: a finger landed: outline what its tap will pick. A second finger, or the Pencil, takes it away.
  func tapOutlineDown(_ touch: UITouch) {
    guard touch.type == .direct, touchesDown == 0, tapOutline.touch == nil else {
      hideTapOutline()
      return
    }
    guard model.editable, let markup = paper.markup else { return }
    let at = lines.columnPoint(of: touch.location(in: lines))
    let (pick, names) = tapPick(at: at)
    guard pick != .nothing else { return }
    let box: CGRect
    switch pick {
    case .selection:
      box = selectionBox
    case .group, .theirs, .text:
      box = groupElements(names, in: markup).map(Self.key).compactMap { inkFrames[$0] }
        .reduce(CGRect.null) { $0.union($1) }
    case .nothing, .paperKit:
      box = .null
    }
    log.event(
      "whiteboard",
      [
        "action": "tap_outline", "board": model.board.id, "pick": "\(pick)", "outlined": pick.outlined && !box.isNull,
        "at": point(at), "box": rect(box),
      ])
    guard pick.outlined, !box.isNull else { return }
    showTapOutline(box, for: touch)
  }

  /// Story 1370: the finger moved farther than a tap may: it pans or draws now, so the outline goes.
  func tapOutlineMoved(_ touch: UITouch) {
    guard tapOutline.touch == ObjectIdentifier(touch) else { return }
    let at = touch.location(in: view)
    let travel = hypot(at.x - tapOutline.start.x, at.y - tapOutline.start.y)
    if !PaperProbe.isFingerTap(travel: travel, seconds: 0, fingers: 1) { hideTapOutline() }
  }

  /// Story 1370: the finger lifted or the touch was called off.
  func tapOutlineEnded(_ touch: UITouch) {
    guard tapOutline.touch == ObjectIdentifier(touch) else { return }
    // `GRABBER_WHITEBOARD_TAP_OUTLINE_LINGER`: a UI test sees it after the lift; nothing else keeps it.
    guard let linger = LaunchHooks.current.whiteboard.tapOutlineLinger else {
      hideTapOutline()
      return
    }
    tapOutline.expiry?.cancel()
    tapOutline.touch = nil
    tapOutline.expiry = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(linger))
      guard !Task.isCancelled else { return }
      self?.hideTapOutline()
    }
  }

  private func showTapOutline(_ box: CGRect, for touch: UITouch) {
    hideTapOutline()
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
    tapOutline.touch = ObjectIdentifier(touch)
    tapOutline.start = touch.location(in: view)
    // Held longer than a tap, it's a hold (the hold menu's): the outline goes then too.
    tapOutline.expiry = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(0.5))
      guard !Task.isCancelled else { return }
      self?.hideTapOutline()
    }
  }

  func hideTapOutline() {
    tapOutline.expiry?.cancel()
    tapOutline.expiry = nil
    tapOutline.layer?.removeFromSuperlayer()
    tapOutline.layer = nil
    tapOutline.touch = nil
  }
}
