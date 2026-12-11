//  #808: the home window's screens under one name each, and the steps that put one in front. Pure; the state they
//  change is `HomeStack.State` (HomeStackState.swift), which AppModel holds and nothing else writes.
//
//  A screen is spelled several ways, and each spelling is seen outside the app: a link and the log's `open_url` say
//  `timer`, a report and `report_problem` say `gym_timer`, its home tile (and so its window's title) is `gym_timer`,
//  an iPad window of its own is a `WindowScreen` (its raw value is the route's name). This table is the only place that
//  knows they are one screen.

import Foundation

public enum HomeStack {
  public enum Screen: Hashable, Sendable {
    case home
    case timer, breathe, card, places, cockpit, whiteboard, call, today, chat
    /// Sheets and pushed screens over home, which no link names.
    case eulogySong, whatsNew, homeSettings
    /// The card screen's drill, and one metric's week over Today: a report names them, nothing else does.
    case drill
    case metric(MetricKey)

    /// Every screen but the metrics' weeks.
    public static let fixed: [Screen] = [
      .home, .timer, .breathe, .card, .places, .cockpit, .whiteboard, .call, .today, .chat, .eulogySong, .whatsNew,
      .homeSettings, .drill,
    ]

    /// What a report and the log's `screen` field call it.
    public var reportName: String {
      switch self {
      case .home: return "home"
      case .timer: return "gym_timer"
      case .breathe: return "breathe"
      case .card: return "card"
      case .places: return "places"
      case .cockpit: return "cockpit"
      case .whiteboard: return "whiteboard"
      case .call: return "call"
      case .today: return "today"
      case .chat: return "chat"
      case .eulogySong: return "eulogy_song"
      case .whatsNew: return "whats_new"
      case .homeSettings: return "home_settings"
      case .drill: return "drill"
      case .metric(let key): return "metric_\(key.rawValue)"
      }
    }

    /// `AppRoute.name` for the route that lands here: the link's first word and the log's `route`. Nil for a screen
    /// no link names.
    public var routeName: String? {
      switch self {
      case .home: return "home"
      case .timer: return "timer"
      case .breathe: return "breathe"
      case .card: return "card"
      case .places: return "places"
      case .cockpit: return "cockpit"
      case .whiteboard: return "whiteboard"
      case .call: return "call"
      case .today: return "today"
      case .chat: return "chat"
      case .eulogySong, .whatsNew, .homeSettings, .drill, .metric: return nil
      }
    }

    public init?(routeName: String) {
      guard let screen = Self.fixed.first(where: { $0.routeName == routeName }) else { return nil }
      self = screen
    }

    /// The screen a route lands on; nil for the supermix, which opens another app. The call's card lands on the call
    /// screen (stories 1803, 1804).
    public init?(route: AppRoute) {
      if route == .callCard {
        self = .call
        return
      }
      self.init(routeName: route.name)
    }

    /// Its home tile's id, which gives the home window its title. Nil where there is no tile.
    public var tile: String? {
      switch self {
      case .timer: return "gym_timer"
      case .breathe: return "breathe"
      case .card: return "think_a_card"
      case .places: return "places"
      case .cockpit: return "cockpit"
      case .whiteboard: return "whiteboard"
      case .call: return "call"
      case .today: return "today"
      case .chat: return "inbox"
      case .eulogySong: return "eulogy_song"
      case .homeSettings: return "settings"
      case .home, .whatsNew, .drill, .metric: return nil
      }
    }
  }

  /// Top first: the covers, as they sit over everything in the home window's stack, then what sits on home itself.
  /// The order `front`, `named` and a link's closing all go in.
  public static let order: [Screen] = [
    .timer, .breathe, .card, .places, .cockpit, .whiteboard, .call, .eulogySong, .whatsNew, .homeSettings, .today,
    .chat,
  ]

  /// The screen in front as a link sees it: the topmost one a route names. A sheet over home is still home here.
  public static func front(of up: Set<Screen>) -> Screen {
    order.first { up.contains($0) && $0.routeName != nil } ?? .home
  }

  /// What the home window is showing, which names it: the topmost screen of all.
  public static func named(of up: Set<Screen>) -> Screen {
    order.first(where: up.contains) ?? .home
  }

  /// SwiftUI drops a cover asked for while another is still going down, so what comes next waits for what it closed to
  /// say it has gone, and never longer than this (bead context-grabber-mzdf: a cover's dismissal that never reports).
  public static let coverSettles = 700

  public enum Step: Equatable, Sendable {
    /// The home window is there and in sight: what follows shows in it.
    case showHomeWindow
    case close(Screen)
    case wait(milliseconds: Int)
    case present(AppRoute)
  }

  /// What a link, a Shortcut or a tile's choice does to show `route`, in order. `up`: every screen showing in the
  /// home window. `ownWindow`: the route's screen is in a window of its own.
  ///
  /// Most routes dismiss other screens before presenting. A named chat or Larry widget route presents first so
  /// Chat is ready when the cover goes away. A home route only dismisses screens, with no wait (#818).
  /// `reporting` suppresses those dismissals for a named chat or Larry widget route (stories 737, 2013–2014).
  /// `holdingInk`: Settings has its PaperKit board open, so a chat link or a widget's tap leaves Settings up (story
  /// 739); every other route leaves it up anyway.
  public static func go(
    to route: AppRoute, up: Set<Screen>, ownWindow: Bool, reporting: Bool = false, holdingInk: Bool = false
  ) -> [Step] {
    // The supermix is another app: nothing here needs to move.
    guard let screen = Screen(route: route) else { return [.present(route)] }
    // #634: its own window comes forward, and whatever the home window shows stays.
    if ownWindow { return [.present(route)] }
    // Stories 1782–1785, 2012: a widget's tap puts Chat up under what is in front, then takes that away, so home
    // never shows. Story 739 (context-grabber-urvl): never Settings while its PaperKit board holds ink.
    if case .larryWidget = route {
      return widgetSteps(route, up: holdingInk ? up.subtracting([.homeSettings]) : up, reporting: reporting)
    }
    // context-grabber-km22: a link to one chat goes the same way: Chat up on that chat, never closed and reopened, and
    // whatever covered it taken away after.
    // Story 738: it closes Settings too, which saves as it goes. Story 739: unlike a widget's tap (story 2012), it
    // leaves the song's sheet up, and Settings while its PaperKit board holds ink.
    if case .chat(let thread?) = route, !thread.isEmpty {
      let closing = up.filter { $0.routeName != nil || ($0 == .homeSettings && !holdingInk) }
      return widgetSteps(route, up: closing, reporting: reporting)
    }
    if front(of: up) == screen {
      if screen == .call { return [.showHomeWindow, .present(route)] }
      // #1578, story 577: no multi-hop. Chat opens a new chat where it is, rather than closing and opening again.
      if route == .newChat { return [.showHomeWindow, .present(route)] }
      // Story 1714: an alert's ask opens its card in place too.
      if case .ask = route { return [.showHomeWindow, .present(route)] }
      if !route.starts { return [.showHomeWindow] }
    }
    // What a link closes: the screens a route names. A sheet over home stays up.
    let closing = order.filter { up.contains($0) && $0.routeName != nil }
    guard !closing.isEmpty else { return [.showHomeWindow, .present(route)] }
    if screen == .home { return [.showHomeWindow] + closing.map(Step.close) }
    return [.showHomeWindow] + closing.map(Step.close) + [.wait(milliseconds: coverSettles), .present(route)]
  }

  /// Stories 1782–1785, 2012: Chat comes up under what is in front, then that is taken away, so home never shows and
  /// Chat never closes; `reporting` closes nothing.
  static func widgetSteps(_ route: AppRoute, up: Set<Screen>, reporting: Bool) -> [Step] {
    let over = reporting ? [] : order.filter { up.contains($0) && $0 != .chat }
    return [.showHomeWindow, .present(route)] + over.map(Step.close)
  }
}
