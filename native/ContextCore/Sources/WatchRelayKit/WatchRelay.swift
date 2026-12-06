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
  /// A thread's last messages (story 1718).
  case thread(key: String)
  /// A reply to a thread (story 1719). `id` is made once on the watch and sent again on *Retry*, so the phone posts
  /// it once (story 1728); asking again is also how a waiting reply's progress is read (story 1726).
  case reply(thread: String, id: String, text: String)
  /// A new chat whose first message is `text` (stories 1749, 1750). `id` is made once on the watch and sent again on *Retry*,
  /// so the phone adds it once and the Cockpit makes one thread; asking again is how a waiting one's progress is read.
  case newChat(id: String, text: String)
  /// The thread is read up to this message ID, its end having been on screen (story 2027). Safe to repeat.
  case seen(thread: String, upToID: String)
  /// The open asks, in the Cockpit's order (story 1729).
  case asks
  /// One ask by id, for a tapped alert or after an unconfirmed answer (stories 1722, 1741).
  case ask(id: String)
  /// One tap's answer, with the version the watch showed (stories 1720, 1732).
  case answer(ask: String, option: String, updatedAt: String)
  /// One snooze, with the phone's preset key (stories 2041–2043, `WatchSnooze`).
  case snooze(ask: String, preset: String)
  /// The phone's daily strip for today (story 1799).
  case habits
  /// One tap on a habit: a check flips, a counter adds one, on the phone's strip (story 2039). Never sent again by
  /// itself (story 2040).
  case habit(item: String)

  /// What kind of request, for the log (never its content).
  public var kind: String {
    switch self {
    case .threads: "threads"
    case .thread: "thread"
    case .reply: "reply"
    case .newChat: "new_chat"
    case .seen: "seen"
    case .asks: "asks"
    case .ask: "ask"
    case .answer: "answer"
    case .snooze: "snooze"
    case .habits: "habits"
    case .habit: "habit"
    }
  }
}

/// The answer, the same whichever way it came.
public enum WatchReply: Codable, Equatable, Sendable {
  case threads([WatchThread])
  /// A thread's last messages, oldest first (story 1718).
  case messages(key: String, [WatchMessage])
  /// Where a reply is (story 1719).
  case delivery(id: String, WatchDelivery)
  /// Where a new chat is (story 1749).
  case started(id: String, WatchStart)
  case asks([WatchAsk])
  case ask(id: String, WatchAskState)
  case answered(ask: String, WatchAnswer)
  /// The Cockpit has the thread read up to this message ID (story 2027).
  case seen(thread: String, upToID: String)
  /// The phone's daily strip, after a tap when there was one (stories 1799, 2039).
  case habits(WatchHabits)
  /// The far end was reached and said no (the Cockpit's own error, an ask already answered); `reason` is said on the
  /// wrist. Never a reason to try the other way.
  case failed(reason: String)
  /// This way couldn't get a Cockpit answer (no phone, no endpoint, no reply, the phone off the Cockpit): the other
  /// way may still work (plan: *one transport, two ways*).
  case unavailable(WatchUnavailable)
}

/// One row of the watch's Chats list: only what the wrist shows.
public struct WatchThread: Codable, Hashable, Sendable, Identifiable {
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

/// Where a reply is on the phone.
public enum WatchDelivery: Codable, Equatable, Sendable {
  /// The Cockpit has it.
  case sent
  /// The phone has it and sends it by itself once it reaches the Cockpit (story 1726).
  case waiting
  /// The Cockpit said the reply itself is wrong.
  case refused(reason: String)
}

/// Where a new chat's first message is on the phone (stories 1749, 1751, 1752).
public enum WatchStart: Codable, Equatable, Sendable {
  /// The Cockpit made the thread `thread`, with the message in it.
  case landed(thread: String)
  /// The phone has it and sends it by itself once it reaches the Cockpit.
  case waiting
  /// The Cockpit said the message itself is wrong.
  case refused(reason: String)
  /// The phone no longer holds it and never saw which thread it made: sent while the watch wasn't asking, or deleted
  /// on the phone. Chats will say which.
  case unknown
}

/// One message as the wrist shows it: who wrote it, its text (wrapped, links as text), when.
public struct WatchMessage: Codable, Equatable, Sendable, Identifiable {
  public let id: String
  public let speaker: String
  public let fromIgor: Bool
  public let text: String
  public let at: Date?
  /// A reply later than where Igor stopped reading; nil when that isn't known, so it marks nothing.
  public let unread: Bool?
  /// Cut short on the wrist: its end is the line "… more on phone" (story 2030).
  public let cut: Bool?
  public let attachmentOnly: Bool?

  public var canMarkSeen: Bool {
    unread == true && attachmentOnly != true && !id.isEmpty && at != nil && text.contains { !$0.isWhitespace }
  }

  /// Long enough to read on the wrist; the rest waits for the iPhone.
  public static let textLimit = 600

  public init(
    id: String, speaker: String, fromIgor: Bool, text: String, at: Date?, unread: Bool? = nil,
    cut: Bool? = nil, attachmentOnly: Bool? = nil
  ) {
    self.id = id
    self.speaker = speaker
    self.fromIgor = fromIgor
    self.text = text
    self.at = at
    self.unread = unread
    self.cut = cut
    self.attachmentOnly = attachmentOnly
  }

  public init(_ message: ChatMessage, unread: Bool? = nil) {
    let attachmentOnly = !message.attachments.isEmpty && !message.text.contains { !$0.isWhitespace }
    let text = attachmentOnly ? "📎 Attachment" : message.text
    let shown = WatchRelay.clip(text, to: Self.textLimit)
    self.init(
      id: message.id, speaker: ChatSpeaker.of(message).label, fromIgor: message.fromIgor, text: shown, at: message.at,
      unread: unread, cut: shown == text ? nil : true, attachmentOnly: attachmentOnly ? true : nil)
  }
}

public enum WatchRelay {
  /// How many of a thread's messages the wrist shows (spec: about ten).
  public static let messageLimit = 10

  /// How long the watch waits for the iPhone's answer, in seconds.
  public static let replyTimeout: TimeInterval = 12

  /// How long the iPhone waits for the Cockpit on the watch's behalf: under `replyTimeout`, so its answer still arrives.
  public static let cockpitTimeout: TimeInterval = 9

  /// How far back from the limit `clip` looks for a word's end.
  private static let clipSlack = 60

  /// A thread's last messages, oldest first, without the system rows (moved, opened) the phone shows as dividers.
  /// `seen`: where Igor stopped reading. When an unread reply doesn't fit, or it isn't known, none says it is unread,
  /// so nothing is marked read (story 2028).
  public static func lastMessages(
    _ messages: [ChatMessage], seen: String? = nil, limit: Int = messageLimit
  ) -> [WatchMessage] {
    let rows = messages.filter { !$0.isSystem && !ChatSpeaker.isOpener($0) }
    let shown = rows.suffix(limit)
    guard let seen, !rows.dropLast(limit).contains(where: { WatchSeen.isUnread($0, after: seen) }) else {
      return shown.map { WatchMessage($0) }
    }
    return shown.map { WatchMessage($0, unread: WatchSeen.isUnread($0, after: seen)) }
  }

  /// Cut at a word near `limit`, or at `limit` itself when no word ends near it, keeping line breaks.
  public static func clip(_ text: String, to limit: Int) -> String {
    guard text.count > limit else { return text }
    let head = text.prefix(limit)
    let cut = head.suffix(clipSlack).lastIndex(where: { $0 == " " || $0 == "\n" }).map { head[..<$0] } ?? head
    return cut.trimmingCharacters(in: .whitespacesAndNewlines) + "…"
  }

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
