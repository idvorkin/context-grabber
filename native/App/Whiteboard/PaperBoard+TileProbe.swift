//  EXPERIMENT (bead context-grabber-7un4), simulator only, not for merge: when a kept mark's look finds no tile of the
//  canvas over the ink, try each way of making PaperKit draw that patch, in a shuffled order, and log after each whether a
//  tile came. The one that works becomes the heal (PaperBoard+TileHeal.swift); this file then goes.

import PaperKit
import UIKit

extension PaperBoardController {
  /// Whether PaperKit's tiles cover `spot`: every pass has two unnamed layers with contents there, failures 0 or 1.
  func tileCovers(_ spot: CGRect) -> Bool { tileLayers(over: spot) >= 2 }

  /// How many of PaperKit's tile layers (unnamed, with contents, not its Metal layer) cover `spot`.
  func tileLayers(over spot: CGRect) -> Int {
    guard let root = paper.viewIfLoaded?.layer else { return 0 }
    var count = 0
    var queue = root.sublayers ?? []
    while let next = queue.first {
      queue.removeFirst()
      queue += next.sublayers ?? []
      guard next.contents != nil, next.delegate == nil, !(next is CAMetalLayer) else { continue }
      if next.convert(next.bounds, to: view.layer).intersects(spot) { count += 1 }
    }
    return count
  }

  /// Tries each way in turn until a tile covers `spot`, logging `paper_tile_try` after each.
  func probeTile(at spot: CGRect) async {
    #if targetEnvironment(simulator)
      let ways = ["resize", "reattach", "scale", "style"].shuffled()
      var order = 0
      for how in ways {
        order += 1
        let started = Date()
        await tryTile(how)
        try? await Task.sleep(for: .seconds(0.3))
        let tiles = tileLayers(over: spot)
        let shown = shownPixels(in: spot)
        let tile = tiles >= 2 || shown > 0
        log.event(
          "whiteboard",
          [
            "action": "paper_tile_try", "board": model.board.id, "how": how, "order": order, "tile_after": tile,
            "tiles": tiles, "ms": Int(Date().timeIntervalSince(started) * 1000), "shown_px": shown,
          ])
        if tile { return }
      }
    #endif
  }

  private func tryTile(_ how: String) async {
    guard let paperView = paper.viewIfLoaded else { return }
    var all: [UIView] = []
    var queue = paperView.subviews
    while let next = queue.first {
      queue.removeFirst()
      all.append(next)
      queue += next.subviews
    }
    let place = paper.contentVisibleFrame
    switch how {
    case "layout":
      for each in all { each.setNeedsLayout() }
      paperView.setNeedsLayout()
      paperView.layoutIfNeeded()
    case "display":
      for each in all {
        each.setNeedsDisplay()
        each.layer.setNeedsDisplay()
      }
    case "offset":
      _ = await nudgeFrame(from: place, step: 1)
    case "hide":
      let tiled = all.filter { "\(type(of: $0))" == "PKTiledView" }
      for each in tiled { each.isHidden = true }
      try? await Task.sleep(for: .seconds(0.05))
      for each in tiled { each.isHidden = false }
    case "markup":
      if let markup = paper.markup { paper.markup = markup }
    case "scroll":
      paper.contentVisibleFrame = place.offsetBy(dx: 0, dy: place.height)
      try? await Task.sleep(for: .seconds(0.1))
      paper.contentVisibleFrame = place
    case "resize":
      let frame = paperView.frame
      paperView.frame = frame.insetBy(dx: 0.5, dy: 0)
      paperView.layoutIfNeeded()
      try? await Task.sleep(for: .seconds(0.05))
      paperView.frame = frame
      paperView.layoutIfNeeded()
    case "reattach":
      guard let parent = paperView.superview, let at = parent.subviews.firstIndex(of: paperView) else { return }
      paperView.removeFromSuperview()
      parent.insertSubview(paperView, at: at)
      parent.layoutIfNeeded()
    case "scale":
      let tiled = all.filter { "\(type(of: $0))" == "PKTiledView" }
      for each in tiled {
        let scale = each.contentScaleFactor
        each.contentScaleFactor = scale == 1 ? 2 : 1
        each.layoutIfNeeded()
        each.contentScaleFactor = scale
        each.layoutIfNeeded()
      }
    case "style":
      let style = paperView.overrideUserInterfaceStyle
      paperView.overrideUserInterfaceStyle = traitCollection.userInterfaceStyle == .dark ? .light : .dark
      paperView.layoutIfNeeded()
      paperView.overrideUserInterfaceStyle = style
      paperView.layoutIfNeeded()
    default:
      break
    }
  }
}
