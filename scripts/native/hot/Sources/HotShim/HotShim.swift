import Foundation
import HotBoot
import InjectionLite
import SwiftUI
import UIKit

/// One JSON line per step on stdout, which `just hot` sends to a file. Never the app's own data: file names and times.
private func emit(_ event: String, _ extra: [String: Any] = [:]) {
  var line = extra
  line["hot"] = event
  line["t"] = Date().timeIntervalSince1970
  guard let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]),
    let text = String(data: data, encoding: .utf8)
  else { return }
  print("HOT " + text)
  fflush(stdout)
}

private protocol Redrawable { func hotCopy() -> UIViewController }

extension UIHostingController: Redrawable {
  /// SwiftUI keeps a body it has already drawn until something it read changes, and a swapped function is not that.
  /// A new controller with the same root draws every body again: state in the views starts over and sheets close, the
  /// app's models stay.
  func hotCopy() -> UIViewController { UIHostingController(rootView: rootView) }
}

@_cdecl("hot_start")
public func hotStart() {
  setvbuf(stdout, nil, _IOLBF, 0)
  Recompiler.onCompilationEvent = { file, status, detail in
    emit(status, ["file": file, "detail": detail ?? ""])
  }
  NotificationCenter.default.addObserver(
    forName: Notification.Name("INJECTION_BUNDLE_NOTIFICATION"), object: nil, queue: .main
  ) { _ in
    emit("swapped")
    CATransaction.begin()
    CATransaction.setCompletionBlock { emit("drawn") }
    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
      for window in scene.windows {
        guard let host = window.rootViewController as? Redrawable else { continue }
        window.rootViewController = host.hotCopy()
      }
    }
    CATransaction.commit()
  }
  emit("ready", ["pid": getpid()])
}
