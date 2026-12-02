//  #1599, stories 1721 and 1737 (plan 2026-12-02-watch-app-plan.md, *one transport, two ways*): the watch reaches the
//  Cockpit through the iPhone (the relay) or straight to a public endpoint (direct), behind one protocol, so the screens
//  never know which one answered. Igor, 2026-12-02: "Can we design it so it either relays or goes direct?"

import Foundation

/// Which way a request went, for the log.
public enum WatchPath: String, Codable, Equatable, Sendable {
  case relay, direct
}

/// One way to the Cockpit.
public protocol WatchTransport: Sendable {
  var path: WatchPath { get }
  func send(_ request: WatchRequest) async -> WatchReply
}

/// A direct endpoint the phone hands the watch (application context); nil until Igor has one.
public struct WatchDirectConfig: Codable, Equatable, Sendable {
  public let url: URL
  public let key: String

  public init(url: URL, key: String) {
    self.url = url
    self.key = key
  }

  /// The application-context key it travels under.
  public static let contextKey = "direct"
}

/// What a routed request came to: the reply, the way that gave it, and, when no way gave a Cockpit answer, the line
/// the screen shows (spec *Neither way*).
public struct WatchRouted: Equatable, Sendable {
  public let reply: WatchReply
  public let path: WatchPath
  /// Every way tried, in order, with what it said when it gave no Cockpit answer; for the log and the line.
  public let tried: [WatchPath]
  public let misses: [WatchPath: WatchUnavailable]

  public static let noPhone = "Can't reach your iPhone"
  public static let noCockpitNoPhone = "Can't reach the Cockpit or your iPhone"
  public static let noCockpit = "Can't reach the Cockpit"

  /// Nil when a way answered. The iPhone reached but off the Cockpit says so; otherwise which ways were out of reach.
  public var line: String? {
    guard case .unavailable = reply else { return nil }
    if misses[.relay]?.kind == .phoneOffCockpit { return Self.noCockpit }
    return tried.contains(.direct) ? Self.noCockpitNoPhone : Self.noPhone
  }
}

/// The selection for reads and replies: direct first when it's configured, then the relay; with no direct endpoint,
/// the relay alone. Any `.unavailable` tries the next way; a Cockpit answer, `.failed` included, ends it. (Answers
/// have their own rule, slice 4.)
public struct WatchRoute: Sendable {
  public let relay: any WatchTransport
  public let direct: (any WatchTransport)?

  public init(relay: any WatchTransport, direct: (any WatchTransport)?) {
    self.relay = relay
    self.direct = direct
  }

  public var order: [any WatchTransport] { [direct, relay].compactMap { $0 } }

  public func send(_ request: WatchRequest) async -> WatchRouted {
    var tried: [WatchPath] = []
    var misses: [WatchPath: WatchUnavailable] = [:]
    var last = WatchReply.unavailable(WatchUnavailable(.notSent, "no way to the Cockpit"))
    var lastPath = WatchPath.relay
    for way in order {
      tried.append(way.path)
      let reply = await way.send(request)
      last = reply
      lastPath = way.path
      guard case .unavailable(let why) = reply else {
        return WatchRouted(reply: reply, path: way.path, tried: tried, misses: misses)
      }
      misses[way.path] = why
    }
    return WatchRouted(reply: last, path: lastPath, tried: tried, misses: misses)
  }
}
