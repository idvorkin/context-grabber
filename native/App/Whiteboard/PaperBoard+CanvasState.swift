//  A board on paper: the canvas's state where ink added in code should draw (bead context-grabber-7un4). Now and then on
//  the iPad simulator a kept label, or part of a paste, never draws: PaperKit holds every stroke in its colour and no view
//  inside it draws any, nor after a nudge or a scroll away and back. `paper_canvas` says, at the keep or the paste and
//  again at each look a second on, what each view over the ink was (its size, scale, window, whether hidden), the window
//  and the scene, the touch, and what of PaperKit's tree is hidden or off the screen, so a failed try's log can be set
//  beside a passing one's before anything is fixed. It also says when (`ms_since_step`, `media_ms`), where the spot was on
//  the screen (`spot_window`), which layers with contents are over the ink (`contents_layers`: a failed try lacked the
//  tile over it, 2026-12-06), and which of them took a new contents object since the step (`layers_drawn`).

import PaperKit
import QuartzCore
import UIKit

extension PaperBoardController {
  /// The step's moment and each drawn layer's contents then, carried to the looks after it.
  struct CanvasStep {
    let at: CFTimeInterval
    let layers: [ObjectIdentifier: ObjectIdentifier]
  }

  /// Logs `paper_canvas` for ink at `spot` (this view's points). `why`: the step (keep, paste) and `moment`: when (at the
  /// step, or a look's attempt). A look passes the step's snapshot as `step`; the step keeps the one this returns.
  @discardableResult
  func logCanvasState(at spot: CGRect, why: String, moment: String, since step: CanvasStep? = nil) -> CanvasStep? {
    guard let paperView = paper.viewIfLoaded else { return nil }
    let window = view.window
    var covering: [[String: Any]] = []
    for found in Self.subviews(of: paperView, covering: spot, in: view).prefix(12) {
      covering.append(Self.canvasViewState(found, in: view))
    }
    // The rest of PaperKit's tree: how many views, and which are hidden, clear, out of a window or off the screen.
    var all: [UIView] = []
    var queue = paperView.subviews
    while let next = queue.first {
      queue.removeFirst()
      all.append(next)
      queue += next.subviews
    }
    let screen = window?.bounds ?? view.bounds
    let offScreen = all.filter { !$0.convert($0.bounds, to: nil).intersects(screen) }
    let unseen = all.filter { $0.isHidden || $0.alpha < 0.01 || $0.window == nil }
    let names = { (views: [UIView]) in Array(Set(views.map { "\(type(of: $0))" })).sorted().prefix(20).map { $0 } }
    let scene = view.window?.windowScene
    // When and whether a draw ran: the step keeps which contents each drawn layer over the ink had; a look counts the ones
    // that changed since (a tile drawn again holds a new image), the ones that stayed, and the ones that are new.
    let now = CACurrentMediaTime()
    let drawn = Self.drawnLayers(under: paperView.layer, covering: spot, in: view.layer)
    var since: [String: Any] = [:]
    if let step {
      let kept = drawn.filter { step.layers[$0.key] == $0.value }.count
      let changed = drawn.filter { step.layers[$0.key] != nil && step.layers[$0.key] != $0.value }.count
      since = [
        "ms_since_step": Int((now - step.at) * 1000), "layers_drawn": changed, "layers_same": kept,
        "layers_new": drawn.keys.filter { step.layers[$0] == nil }.count,
        "layers_gone": step.layers.keys.filter { drawn[$0] == nil }.count,
      ]
    }
    log.event(
      "whiteboard",
      [
        "action": "paper_canvas", "why": why, "moment": moment, "board": model.board.id, "spot": rect(spot),
        "in_window": window != nil, "window": window.map { rect($0.bounds) } ?? [],
        "window_key": window?.isKeyWindow ?? false, "display_scale": Double(traitCollection.displayScale),
        "scene": Self.sceneName(scene?.activationState), "app": Self.appName(UIApplication.shared.applicationState),
        "view": rect(view.bounds), "paper_view": rect(paperView.convert(paperView.bounds, to: view)),
        "paper_scale": Double(paperView.layer.contentsScale), "zoom": Double(paper.scrollConfiguration.zoomScale),
        "visible": rect(paper.contentVisibleFrame), "tool_down": toolDown, "touches_down": touchesDown,
        "strokes": paper.markup?.inkDrawing.strokes.count ?? -1, "covering": covering,
        "tree": all.count, "unseen": unseen.count, "unseen_kinds": names(unseen),
        "off_screen": offScreen.count, "off_screen_kinds": names(offScreen),
        "media_ms": Int(now * 1000), "spot_window": rect(view.convert(spot, to: nil)),
        "layers_with_contents": drawn.count,
        "contents_layers": Self.contentsLayerNames(under: paperView.layer, covering: spot, in: view.layer),
      ].merging(since) { $1 })
    return CanvasStep(at: now, layers: drawn)
  }

  /// Each layer with contents over the spot, as `<layer class>/<its view's class or ->` with its frame in `space`, sorted, so
  /// a layer missing from a failed try's list is named (the first two failures had one fewer than every pass).
  private static func contentsLayerNames(under root: CALayer, covering spot: CGRect, in space: CALayer) -> [String] {
    var out: [String] = []
    var queue = root.sublayers ?? []
    while let next = queue.first, out.count < 60 {
      queue.removeFirst()
      queue += next.sublayers ?? []
      let frame = next.convert(next.bounds, to: space)
      guard next.contents != nil, frame.intersects(spot) else { continue }
      let owner = next.delegate.map { "\(type(of: $0))" } ?? "-"
      let box = [frame.minX, frame.minY, frame.width, frame.height].map { Int($0.rounded()) }
      out.append("\(type(of: next))/\(owner) \(box)")
    }
    return out.sorted()
  }

  /// Each layer under `root` with contents whose frame in `space` meets `spot`: the layer, and its contents' identity.
  private static func drawnLayers(under root: CALayer, covering spot: CGRect, in space: CALayer)
    -> [ObjectIdentifier: ObjectIdentifier]
  {
    var out: [ObjectIdentifier: ObjectIdentifier] = [:]
    var queue = root.sublayers ?? []
    while let next = queue.first, out.count < 400 {
      queue.removeFirst()
      queue += next.sublayers ?? []
      guard let contents = next.contents, next.convert(next.bounds, to: space).intersects(spot) else { continue }
      out[ObjectIdentifier(next)] = ObjectIdentifier(contents as AnyObject)
    }
    return out
  }

  /// One view over the ink: its class, frame in `space`, layer scale, how it shows, and a Metal layer's drawable.
  private static func canvasViewState(_ found: UIView, in space: UIView) -> [String: Any] {
    let frame = found.convert(found.bounds, to: space)
    var state: [String: Any] = [
      "kind": "\(type(of: found))", "frame": [frame.minX, frame.minY, frame.width, frame.height].map(Double.init),
      "scale": Double(found.layer.contentsScale), "hidden": found.isHidden, "alpha": Double(found.alpha),
      "in_window": found.window != nil, "needs_display": found.layer.needsDisplay(),
      "sublayers": found.layer.sublayers?.count ?? 0,
    ]
    if let metal = found.layer as? CAMetalLayer {
      state["drawable"] = [Double(metal.drawableSize.width), Double(metal.drawableSize.height)]
    }
    return state
  }

  private static func sceneName(_ state: UIScene.ActivationState?) -> String {
    switch state {
    case .foregroundActive: "active"
    case .foregroundInactive: "inactive"
    case .background: "background"
    case .unattached: "unattached"
    default: "none"
    }
  }

  private static func appName(_ state: UIApplication.State) -> String {
    switch state {
    case .active: "active"
    case .inactive: "inactive"
    case .background: "background"
    @unknown default: "unknown"
    }
  }
}
