//  Bead context-grabber-4gg7 (the 2026-12-14 review's fix #7): what a link does once `HomeStack.State` has answered,
//  carried out in order. The stack decides (`open`, `settle`, `gone`); this runs its effects one after another, keeps
//  when each link's wait began, and writes the `links` `settled` line. Transcribed from AppModel's apply, settled and
//  screenGone as of 27951d8ad; `LinkRunnerTests` pins it. The stack itself stays with the app, which publishes it to
//  its views: the runner reaches it only through `Ports`.

import Foundation

public final class LinkRunner {
  public struct Ports {
    /// The home window comes forward.
    public var showHomeWindow: () -> Void
    /// What a screen's going down does besides (a log line, a refresh); the stack already has it gone.
    public var dismissed: (HomeStack.Screen) -> Void
    /// The route's screen comes up through its opener.
    public var present: (_ route: AppRoute, _ from: String) -> Void
    /// Runs `fire` once `milliseconds` have passed, on the same actor.
    public var after: (_ milliseconds: Int, _ fire: @escaping () -> Void) -> Void
    /// The app's stack: the link waiting now, and its answers when a wait ends and when a screen has gone.
    public var pending: () -> HomeStack.Pending?
    public var settle: (_ wait: Int) -> [HomeStack.Effect]
    public var gone: (HomeStack.Screen) -> [HomeStack.Effect]
    /// Seconds on a clock that only goes forward (the app: the system's uptime).
    public var uptime: () -> TimeInterval
    /// A line in the session log.
    public var log: (_ type: String, _ fields: [String: Any]) -> Void

    public init(
      showHomeWindow: @escaping () -> Void, dismissed: @escaping (HomeStack.Screen) -> Void,
      present: @escaping (_ route: AppRoute, _ from: String) -> Void,
      after: @escaping (_ milliseconds: Int, _ fire: @escaping () -> Void) -> Void,
      pending: @escaping () -> HomeStack.Pending?, settle: @escaping (_ wait: Int) -> [HomeStack.Effect],
      gone: @escaping (HomeStack.Screen) -> [HomeStack.Effect], uptime: @escaping () -> TimeInterval,
      log: @escaping (_ type: String, _ fields: [String: Any]) -> Void
    ) {
      self.showHomeWindow = showHomeWindow
      self.dismissed = dismissed
      self.present = present
      self.after = after
      self.pending = pending
      self.settle = settle
      self.gone = gone
      self.uptime = uptime
      self.log = log
    }
  }

  private let ports: Ports
  /// When each link's wait began, to log how long its screen waited.
  public private(set) var waitStarted: [Int: TimeInterval] = [:]

  public init(ports: Ports) {
    self.ports = ports
  }

  /// The effects of a change to the stack, in order, and nothing else.
  public func apply(_ effects: [HomeStack.Effect]) {
    for effect in effects {
      switch effect {
      case .showHomeWindow: ports.showHomeWindow()
      case .dismissed(let shown): ports.dismissed(shown)
      case .present(let route, let source): ports.present(route, source)
      case .wait(let milliseconds, let id):
        waitStarted[id] = ports.uptime()
        // #818: a newer link replaces the one waiting here, so a settle for a dropped wait presents nothing. Bead
        // context-grabber-mzdf: this is the most it waits; `screenGone` brings the screen up sooner.
        ports.after(milliseconds) { [weak self] in
          guard let self else { return }
          let going = ports.pending().flatMap { $0.wait == id ? $0.going : nil } ?? []
          settled(ports.settle(id), wait: id, via: "ceiling", going: going)
        }
      }
    }
  }

  /// Bead context-grabber-mzdf: `screen` has finished going down. A link waiting on it brings its screen up now rather
  /// than at the end of its wait.
  public func screenGone(_ screen: HomeStack.Screen) {
    guard let waiting = ports.pending() else { return }
    settled(ports.gone(screen), wait: waiting.wait, via: "gone", last: screen)
  }

  /// A waiting link's screen comes up (or nothing, for a wait a newer link took over or dropped), logged with what
  /// let it: every screen it closed said it had gone, or the most it waits ran out first.
  private func settled(
    _ effects: [HomeStack.Effect], wait id: Int, via: String, last: HomeStack.Screen? = nil,
    going: Set<HomeStack.Screen> = []
  ) {
    let started = waitStarted[id]
    // The wait's own end always comes, so nothing is left behind.
    if via == "ceiling" || !effects.isEmpty { waitStarted[id] = nil }
    for case .present(let route, _) in effects {
      var fields: [String: Any] = [
        "action": "settled", "route": route.name, "via": via,
        "ms": started.map { Int((ports.uptime() - $0) * 1000) } ?? -1,
      ]
      if let last { fields["screen"] = last.reportName }
      if via == "ceiling" {
        fields["going"] = going.map(\.reportName).sorted().joined(separator: ",")
      }
      ports.log("links", fields)
    }
    apply(effects)
  }
}

/// What a URL handed to the app is, before any screen changes: a file to import (story 055), Exercise Analyzer's answer
/// to a live heart rate ask (stories 1088-1089), or a link to route (story 135). Each with its `open_url` line.
public enum LinkIntake: Equatable {
  case importFile
  case liveHeartRate(LiveHeartRateLink.Callback)
  case route(AppLink.Parsed)
  /// Story 2063: a Cockpit page that isn't a thread, such as the priorities page a Larry today widget's row links.
  /// The app can't draw it, so it goes on to Safari.
  case web(URL)

  public static func classify(_ url: URL) -> LinkIntake {
    if url.isFileURL { return .importFile }
    if let answer = LiveHeartRateLink.callback(url), AppLink.schemes.contains(url.scheme?.lowercased() ?? "") {
      return .liveHeartRate(answer)
    }
    if let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
      url.host?.lowercased() == CockpitPage.host, ChatCockpitLink.threadKey(url) == nil
    {
      return .web(url)
    }
    return .route(AppLink.parse(url))
  }

  /// The `open_url` line's fields for `url`, before the scene it arrived in is added.
  public func fields(_ url: URL) -> [String: Any] {
    switch self {
    case .importFile:
      return ["url": "file:" + url.lastPathComponent, "route": "import", "ok": true, "from": "file"]
    case .liveHeartRate:
      return ["url": url.absoluteString, "route": "live_heart_rate", "ok": true, "from": "link"]
    case .route(let parsed):
      return ["url": url.absoluteString, "route": parsed.route.name, "ok": parsed.understood, "from": "link"]
    case .web:
      return ["url": url.absoluteString, "route": "web", "ok": true, "from": "link"]
    }
  }
}
