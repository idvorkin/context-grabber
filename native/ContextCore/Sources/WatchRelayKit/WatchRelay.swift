//  #1599, stories 1717, 1721 and 1737 (spec 2026-12-02-watch-app-design.md, plan 2026-12-02-watch-app-plan.md): what
//  the Apple Watch app asks and what comes back, the same shapes whichever way they travel (`WatchRoute`). Over the
//  relay they ride WatchConnectivity as one JSON body under one key, so both sides decode one type.

import ChatWireKit
import Foundation

/// Why a way gave no Cockpit answer (plan 2026-12-02-watch-app-plan.md).
public enum WatchUnavailable: String, Codable, Sendable {
  /// Never left the watch: the phone out of reach, the session not active, no endpoint, the key rejected.
  case notSent
  /// Sent, but nothing certain came back: a timeout, a dropped connection, a gateway error.
  case noReply
  /// The phone answered, but it can't reach the Cockpit itself.
  case phoneOffCockpit
}

/// A request from the watch.
public enum WatchRequest: Codable, Equatable, Sendable {
  /// The chat threads the phone lists (story 1717).
  case threads

  /// What kind of request, for the log (never its content).
  public var kind: String {
    switch self {
    case .threads: "threads"
    }
  }
}

/// The answer, the same whichever way it came.
public enum WatchReply: Codable, Equatable, Sendable {
  case threads([WatchThread])
  /// The far end was reached and said no (the Cockpit's own error, an ask already answered); `reason` is said on the
  /// wrist. Never a reason to try the other way.
  case failed(reason: String)
  /// This way couldn't get a Cockpit answer (no phone, no endpoint, no reply, the phone off the Cockpit): the other
  /// way may still work (plan: *one transport, two ways*).
  case unavailable(WatchUnavailable)
}

/// One row of the watch's Chats list: only what the wrist shows.
public struct WatchThread: Codable, Equatable, Sendable, Identifiable {
  public let key: String
  public let title: String
  /// Who spoke last: "Larry", "You", or a skill's or voice's name.
  public let speaker: String?
  public let lastAt: Date?
  public let unread: Bool
  public let done: Bool
  public var id: String { key }

  public init(key: String, title: String, speaker: String?, lastAt: Date?, unread: Bool, done: Bool) {
    self.key = key
    self.title = title
    self.speaker = speaker
    self.lastAt = lastAt
    self.unread = unread
    self.done = done
  }

  public init(_ summary: ChatSummary) {
    self.init(
      key: summary.key, title: summary.title, speaker: summary.count > 0 ? summary.lastSpeaker : nil,
      lastAt: summary.count > 0 ? summary.lastAt : nil, unread: summary.unread > 0, done: summary.done)
  }
}

public enum WatchRelay {
  /// The one key a WatchConnectivity message carries its JSON body under.
  private static let bodyKey = "body"

  /// The threads the watch lists, in the phone's order.
  public static func threads(_ list: [ChatSummary]) -> [WatchThread] {
    list.map(WatchThread.init)
  }

  public static func message(_ request: WatchRequest) throws -> [String: Any] {
    [bodyKey: try encoder.encode(request)]
  }

  public static func message(_ reply: WatchReply) throws -> [String: Any] {
    [bodyKey: try encoder.encode(reply)]
  }

  public static func request(from message: [String: Any]) throws -> WatchRequest {
    try decoder.decode(WatchRequest.self, from: body(message))
  }

  public static func reply(from message: [String: Any]) throws -> WatchReply {
    try decoder.decode(WatchReply.self, from: body(message))
  }

  public struct MissingBody: Error, Equatable { public init() {} }

  private static func body(_ message: [String: Any]) throws -> Data {
    guard let data = message[bodyKey] as? Data else { throw MissingBody() }
    return data
  }

  private static let encoder: JSONEncoder = {
    let e = JSONEncoder()
    e.dateEncodingStrategy = .secondsSince1970
    return e
  }()

  private static let decoder: JSONDecoder = {
    let d = JSONDecoder()
    d.dateDecodingStrategy = .secondsSince1970
    return d
  }()
}
