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

/// What a routed request came to: the reply, and the way that gave it (or was tried last, when none could be reached).
public struct WatchRouted: Equatable, Sendable {
  public let reply: WatchReply
  public let path: WatchPath
  /// Every way tried, in order, for the log.
  public let tried: [WatchPath]
}

/// The selection: direct first when it's configured, falling back to the relay when direct can't be reached, and to
/// direct when the relay can't; with no direct endpoint, the relay alone. Only `.unavailable` falls back: an answer
/// the far end gave, `.failed` included, is final.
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
    var last = WatchReply.unavailable(reason: "No way to the Cockpit")
    var lastPath = WatchPath.relay
    for way in order {
      tried.append(way.path)
      let reply = await way.send(request)
      last = reply
      lastPath = way.path
      if !reply.isUnavailable { return WatchRouted(reply: reply, path: way.path, tried: tried) }
    }
    return WatchRouted(reply: last, path: lastPath, tried: tried)
  }
}
