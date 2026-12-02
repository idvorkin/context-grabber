//  #1599, stories 1719 and 1725–1728: the replies the watch has made, from the tap until the thread shows them. Kept
//  in memory only (spec: a reply that couldn't send stays while Grabber stays running on the watch).

import Foundation

/// One reply as its thread shows it, under the messages.
public struct WatchOutgoing: Equatable, Sendable, Identifiable {
  public enum State: Equatable, Sendable {
    case sending
    case sent
    /// On the phone, waiting for the Cockpit.
    case waiting
    /// Neither way reached; *Retry* sends it again under the same id.
    case couldntSend(reason: String)
    case refused(reason: String)
  }

  public let id: String
  public let thread: String
  public let text: String
  public var state: State
  /// When it was sent, so a thread read that lands afterwards takes its place.
  public var sentAt: Date?

  public init(id: String, thread: String, text: String, state: State, sentAt: Date? = nil) {
    self.id = id
    self.thread = thread
    self.text = text
    self.state = state
    self.sentAt = sentAt
  }

  public var canRetry: Bool {
    if case .couldntSend = state { return true }
    return false
  }

  public var label: String {
    switch state {
    case .sending: "Sending…"
    case .sent: "Sent"
    case .waiting: "Waiting on your iPhone"
    case .couldntSend: "Couldn't send"
    case .refused(let reason): "Not sent: \(reason)"
    }
  }
}

/// The watch's replies, by thread.
public struct WatchOutbox: Equatable, Sendable {
  public private(set) var replies: [WatchOutgoing] = []

  public init() {}

  public static let quickReplies = ["Yes", "No", "Later", "Thanks"]

  /// A new reply, sending; nil for blank text. The id is lowercase, as the phone's Inbox ids are.
  public mutating func add(_ text: String, to thread: String, id: String = UUID().uuidString.lowercased())
    -> WatchOutgoing?
  {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    let reply = WatchOutgoing(id: id, thread: thread, text: text, state: .sending)
    replies.append(reply)
    return reply
  }

  /// *Retry*: the same reply, same id, sending again; nil unless it couldn't send.
  public mutating func retry(_ id: String) -> WatchOutgoing? {
    guard let at = replies.firstIndex(where: { $0.id == id }), replies[at].canRetry else { return nil }
    replies[at].state = .sending
    return replies[at]
  }

  /// What came back for a reply, routed: no way gave a delivery result is "Couldn't send", with the route's line.
  public mutating func apply(_ routed: WatchRouted, to id: String, at now: Date = Date()) {
    apply(routed.reply, to: id, line: routed.line, at: now)
  }

  /// What came back for a reply; `line` says why it couldn't send when no way answered.
  public mutating func apply(_ reply: WatchReply, to id: String, line: String? = nil, at now: Date = Date()) {
    guard let at = replies.firstIndex(where: { $0.id == id }) else { return }
    switch reply {
    case .delivery(_, .sent):
      replies[at].state = .sent
      replies[at].sentAt = now
    case .delivery(_, .waiting): replies[at].state = .waiting
    case .delivery(_, .refused(let reason)): replies[at].state = .refused(reason: reason)
    case .unavailable: replies[at].state = .couldntSend(reason: line ?? "Can't reach your iPhone")
    case .failed(let reason): replies[at].state = .refused(reason: reason)
    case .threads, .messages: replies[at].state = .couldntSend(reason: "The iPhone answered the wrong question")
    }
  }

  /// A thread's replies still to show: a sent one goes once a thread read that landed after it shows it.
  public func pending(in thread: String, readAt: Date?) -> [WatchOutgoing] {
    replies.filter { reply in
      guard reply.thread == thread else { return false }
      guard reply.state == .sent, let sentAt = reply.sentAt, let readAt else { return true }
      return readAt < sentAt
    }
  }

  /// Waiting replies, asked about again when their thread refreshes (story 1726).
  public func waiting(in thread: String) -> [WatchOutgoing] {
    replies.filter { $0.thread == thread && $0.state == .waiting }
  }
}
