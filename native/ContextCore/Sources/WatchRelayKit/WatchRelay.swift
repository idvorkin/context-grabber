//  #1599, stories 1717, 1721 and 1737 (spec 2026-12-02-watch-app-design.md, plan 2026-12-02-watch-app-plan.md): what
//  the Apple Watch app asks and what comes back, the same shapes whichever way they travel (`WatchRoute`). Over the
//  relay they ride WatchConnectivity as one JSON body under one key, so both sides decode one type.

import ChatWireKit
import Foundation

/// A request from the watch.
public enum WatchRequest: Codable, Equatable, Sendable {
  /// The chat threads the phone lists, newest first (story 1717).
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
  /// This way couldn't be reached at all (no phone, no endpoint, a timeout): the other way may still work.
  case unavailable(reason: String)

  var isUnavailable: Bool {
    if case .unavailable = self { return true }
    return false
  }
}

/// One row of the watch's Chats list: only what the wrist shows.
public struct WatchThread: Codable, Equatable, Sendable, Identifiable {
  public let key: String
  public let title: String
  /// Who spoke last: "Larry", "You", or a skill's or voice's name.
  public let speaker: String
  /// The last message, cut to what a watch row shows.
  public let lastText: String
  public let lastAt: Date?
  public let unread: Bool
  public var id: String { key }

  /// A watch row shows about two lines.
  public static let textLimit = 120

  public init(key: String, title: String, speaker: String, lastText: String, lastAt: Date?, unread: Bool) {
    self.key = key
    self.title = title
    self.speaker = speaker
    self.lastText = lastText
    self.lastAt = lastAt
    self.unread = unread
  }

  public init(_ summary: ChatSummary) {
    self.init(
      key: summary.key, title: summary.title, speaker: summary.lastSpeaker,
      lastText: WatchRelay.trim(summary.lastText, to: Self.textLimit), lastAt: summary.lastAt,
      unread: summary.unread > 0)
  }
}

public enum WatchRelay {
  /// The one key a WatchConnectivity message carries its JSON body under.
  public static let bodyKey = "body"

  /// The threads the watch lists: the phone's own list, in its own order, archived ones left out.
  public static func threads(_ list: [ChatSummary], limit: Int = 30) -> [WatchThread] {
    list.filter { !$0.archived }.prefix(limit).map(WatchThread.init)
  }

  /// `text` on one line, cut at a word to at most `limit` characters with an ellipsis.
  public static func trim(_ text: String, to limit: Int) -> String {
    let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ")
    guard flat.count > limit else { return flat }
    let cut = flat.prefix(limit - 1)
    let atWord = cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut
    return String(atWord) + "…"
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
