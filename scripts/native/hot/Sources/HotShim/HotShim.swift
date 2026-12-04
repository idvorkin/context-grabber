import Foundation
import HotBoot
@testable import InjectionImpl
@testable import InjectionLite
import SwiftUI
import UIKit

/// One JSON line per step on stdout, which `just hot` sends to a file. Never the app's own data: file names and times.
private func emit(_ event: String, _ extra: [String: Any] = [:]) {
  var line = extra
  line["hot"] = event
  guard let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]),
    let text = String(data: data, encoding: .utf8)
  else { return }
  print("HOT " + text)
  fflush(stdout)
}

/// InjectionLite's own injector loads a refused layout change again when it retries a cached command, and reports files
/// by base name. This one loads each save once, and nothing more once a layout change is refused. Its Objective-C name is
/// the one InjectionLite's loader leaves alone, so no second injector starts.
@objc(InjectionNext)
final class HotInjector: InjectionLite {
  private var attempts = 0
  private var layoutChanged = false

  override func inject(source: String) {
    attempts += 1
    let id = attempts
    var info = stat()
    stat(source, &info)
    let mtime = Int(info.st_mtimespec.tv_sec) * 1_000_000_000 + info.st_mtimespec.tv_nsec
    emit("compiling", ["id": id, "file": source, "mtime": mtime])
    func refuse(_ why: String) { emit("refused", ["id": id, "why": why]) }
    guard !layoutChanged else { return refuse("a type's layout changed earlier in this session") }
    var broken = false
    Recompiler.onCompilationEvent = { _, status, _ in broken = status == "failed" }
    guard let dylib = recompiler.recompile(source: source, dylink: true) else {
      return broken ? emit("broken", ["id": id]) : refuse("the running build can't compile or link this file alone")
    }
    guard let loaded = reloader.loadAndPatch(in: dylib) else {
      layoutChanged = Reloader.sizeChanged
      return refuse(layoutChanged ? "a type's layout changed" : "the running app couldn't load the new code")
    }
    reloader.sweeper.sweepAndRunTests(image: loaded.image, classes: loaded.classes)
    DispatchQueue.main.async { Screen.redraw(for: id) }
  }
}

private protocol Redrawable { func hotCopy() -> HotController }

private protocol HotController: UIViewController { var appeared: Bool { get } }

private final class HotHost<Content: View>: UIHostingController<Content>, HotController {
  private(set) var appeared = false
  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    appeared = true
  }
}

extension UIHostingController: Redrawable {
  /// SwiftUI keeps a body it has already drawn until something it read changes, and a swapped function is not that.
  /// A new controller with the same root draws every body again: state in the views starts over and sheets close, the
  /// app's models stay.
  fileprivate func hotCopy() -> HotController { HotHost(rootView: rootView) }
}

@MainActor private enum Screen {
  static var waiting: [Int] = []
  static var links: [UIUpdateLink] = []

  static func redraw(for id: Int) {
    waiting.append(id)
    links.forEach { $0.isEnabled = false }
    links = []
    var undisplayed = 0
    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
      guard scene.activationState == .foregroundActive || scene.activationState == .foregroundInactive else { continue }
      for window in scene.windows where !window.isHidden {
        guard let host = window.rootViewController as? Redrawable else { continue }
        let copy = host.hotCopy()
        window.rootViewController = copy
        undisplayed += 1
        links.append(
          whenDisplayed(copy, in: window) {
            undisplayed -= 1
            if undisplayed == 0 { finish("drawn", ["t": Date().timeIntervalSince1970]) }
          })
      }
    }
    if undisplayed == 0 { finish("refused", ["why": "no screen was there to show it"]) }
  }

  private static func finish(_ event: String, _ extra: [String: Any]) {
    for id in waiting { emit(event, extra.merging(["id": id]) { $1 }) }
    waiting = []
  }

  /// Calls `done` once a frame committed after the controller appeared has reached its presentation time.
  private static func whenDisplayed(_ copy: HotController, in window: UIWindow, done: @escaping () -> Void) -> UIUpdateLink {
    let link = UIUpdateLink(view: window)
    var presented: TimeInterval?
    link.addAction(to: .afterCATransactionCommit) { [weak copy, weak window] link, info in
      guard let copy, let window, copy.appeared, window.rootViewController === copy else { return }
      guard let time = presented else {
        presented = info.estimatedPresentationTime
        return
      }
      guard CACurrentMediaTime() >= time else { return }
      link.isEnabled = false
      done()
    }
    link.requiresContinuousUpdates = true
    link.isEnabled = true
    return link
  }
}

@_cdecl("hot_start")
public func hotStart() {
  setvbuf(stdout, nil, _IOLBF, 0)
  // Each run's compile commands are its own: another build's would build the edit with other settings.
  Reloader.tmpbase = NSTemporaryDirectory() + "eval-\(getpid())"
  injector = HotInjector()
  emit("ready")
}

private var injector: HotInjector?
