//  #1599, stories 1721 and 1737 (plan 2026-12-02-watch-app-plan.md, *one transport, two ways*): the watch reaches the
//  Cockpit through the iPhone (the relay) or straight to a public endpoint (direct), behind one protocol, so the screens
//  never know which one answered. Igor, 2026-12-02: "Can we design it so it either relays or goes direct?"

/// Which way a request went, for the log.
public enum WatchPath: String, Sendable {
  case relay, direct
}

/// One way to the Cockpit.
public protocol WatchTransport: Sendable {
  var path: WatchPath { get }
  func send(_ request: WatchRequest) async -> WatchReply
}

/// What a routed request came to: the reply, the way that gave it, and, when no way gave a Cockpit answer, the line
/// the screen shows (spec *Neither way*).
public struct WatchRouted: Equatable, Sendable {
  public let reply: WatchReply
  public let path: WatchPath
  /// Every way tried, in order, with what it said when it gave no Cockpit answer; for the log and the line.
  public let tried: [WatchPath]
  public let misses: [WatchPath: WatchUnavailable]

  /// Nil when a way answered. The iPhone reached but off the Cockpit says so; otherwise which ways were out of reach.
  public var line: String? {
    guard case .unavailable = reply else { return nil }
    if misses[.relay] == .phoneOffCockpit { return "Can't reach the Cockpit" }
    return tried.contains(.direct) ? "Can't reach the Cockpit or your iPhone" : "Can't reach your iPhone"
  }
}

/// The selection for reads and replies: direct first when it's configured, then the relay; with no direct endpoint,
/// the relay alone. Any `.unavailable` tries the next way; a Cockpit answer, `.failed` included, ends it. (Answers
/// have their own rule, `answer(_:lastRead:)`.)
public struct WatchRoute: Sendable {
  private let relay: any WatchTransport
  private let direct: (any WatchTransport)?

  public init(relay: any WatchTransport, direct: (any WatchTransport)?) {
    self.relay = relay
    self.direct = direct
  }

  public func send(_ request: WatchRequest) async -> WatchRouted {
    var tried: [WatchPath] = []
    var misses: [WatchPath: WatchUnavailable] = [:]
    if let direct {
      tried.append(direct.path)
      let reply = await direct.send(request)
      guard case .unavailable(let why) = reply else {
        return WatchRouted(reply: reply, path: direct.path, tried: tried, misses: misses)
      }
      misses[direct.path] = why
    }
    tried.append(relay.path)
    let reply = await relay.send(request)
    if case .unavailable(let why) = reply { misses[relay.path] = why }
    return WatchRouted(reply: reply, path: relay.path, tried: tried, misses: misses)
  }
}

extension WatchRoute {
  /// An answer's own rule (plan, *one transport, two ways*): it starts on the way that last served a read (direct
  /// before any read has landed), and tries the other way only when it clearly wasn't sent (`.notSent`). Sent with
  /// nothing certain back (`.noReply`) is `unconfirmed`: the screen reads the ask again and never resends (story 1741).
  public func answer(_ request: WatchRequest, lastRead: WatchPath?) async -> WatchRouted {
    let ways: [any WatchTransport] =
      lastRead == .relay ? [relay] + [direct].compactMap { $0 } : [direct].compactMap { $0 } + [relay]
    var tried: [WatchPath] = []
    var misses: [WatchPath: WatchUnavailable] = [:]
    for way in ways {
      tried.append(way.path)
      let reply = await way.send(request)
      guard case .unavailable(let why) = reply else {
        return WatchRouted(reply: reply, path: way.path, tried: tried, misses: misses)
      }
      misses[way.path] = why
      if why == .noReply, case .answer(let ask, _, _) = request {
        return WatchRouted(reply: .answered(ask: ask, .unconfirmed), path: way.path, tried: tried, misses: misses)
      }
      if why != .notSent { return WatchRouted(reply: reply, path: way.path, tried: tried, misses: misses) }
    }
    let last = tried.last ?? .relay
    return WatchRouted(reply: .unavailable(misses[last] ?? .notSent), path: last, tried: tried, misses: misses)
  }
}
