//  Story 2066 (spec 2026-12-16-larry-today-widget-design.md): a Cockpit page that reaches the app as a link, such as
//  the priorities page a Larry today widget's row opens. The app can't draw it, so it goes on to Safari, as a web
//  board's link does (story 569); no screen changes.

import BugKit
import ContextCore
import UIKit

extension AppModel {
  func openCockpitPage(_ url: URL) async -> BugProblem? {
    log.event("ui", ["action": "open_cockpit_page", "link": url.absoluteString])
    // A link that launches or wakes the app can arrive before it is active; the open waits until it is.
    let active = NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification)
    if UIApplication.shared.applicationState != .active {
      for await _ in active { break }
    }
    let ok = await UIApplication.shared.open(url)
    log.event("ui", ["action": "opened_cockpit_page", "ok": ok])
    guard !ok else { return nil }
    log.event("error", ["where": "open_cockpit_page", "reason": "not_opened", "link": url.absoluteString])
    return .grabber(
      "The Cockpit page \(url.absoluteString) would not open in the browser.", context: "AppModel.open_cockpit_page",
      extra: ["link": .string(url.absoluteString)])
  }
}
