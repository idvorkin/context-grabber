//  Stories 1749–1753 (spec 2026-12-02-watch-app-design.md, *A new chat*): a new chat started on the wrist, from the dictated
//  first message until its thread opens. One attempt at a time, kept in memory; *Retry* sends the same message under
//  the same id, so the phone adds it once and the Cockpit makes one thread.

import Foundation

public struct WatchNewChat: Equatable, Sendable {
  public enum State: Equatable, Sendable {
    case starting
    /// On the phone, waiting for the Cockpit.
    case waiting
    /// No result came back; *Retry* sends it again under the same id.
    case couldntSend(reason: String)
    case refused(reason: String)
    /// The Cockpit made `thread`: the watch opens it.
    case landed(thread: String)
    /// The phone can't say which thread it made: Chats will.
    case unknown
  }

  public let id: String
  public let text: String
  public private(set) var state: State

  /// A new chat from `text`, starting; nil for blank text. The id is lowercase, as the phone's Inbox ids are.
  public init?(_ text: String, id: String = UUID().uuidString.lowercased()) {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    self.id = id
    self.text = text
    self.state = .starting
  }

  public var request: WatchRequest { .newChat(id: id, text: text) }

  public var canRetry: Bool {
    if case .couldntSend = state { return true }
    return false
  }

  /// Whether the watch alone holds the message: another new chat would lose it (story 1753).
  public var blocksAnother: Bool { state == .starting || canRetry }

  /// Whether asking the phone again may still change anything: while it is waiting there.
  public var isWaiting: Bool { state == .waiting }

  /// The thread to open, once the Cockpit made it.
  public var thread: String? {
    if case .landed(let thread) = state { return thread }
    return nil
  }

  /// *Retry*: starting again under the same id; false unless it couldn't send.
  public mutating func retry() -> Bool {
    guard canRetry else { return false }
    state = .starting
    return true
  }

  /// The line under *New chat*.
  public var label: String {
    switch state {
    case .starting: "Starting a chat…"
    case .waiting: "Waiting on your iPhone"
    case .couldntSend(let reason): "Couldn't send: \(reason)"
    case .refused(let reason): "Not sent: \(reason)"
    case .landed: "Started"
    case .unknown: "Look for it in Chats"
    }
  }

  /// What came back. A late or lost answer never undoes what the phone already said: once it has the message, only a
  /// later word from the phone moves it on.
  public mutating func apply(_ routed: WatchRouted) {
    switch routed.reply {
    case .started(let id, let start) where id == self.id:
      guard state == .starting || state == .waiting else { return }
      switch start {
      case .landed(let thread): state = .landed(thread: thread)
      case .waiting: state = .waiting
      case .refused(let reason): state = .refused(reason: reason)
      case .unknown: state = .unknown
      }
    case .started:
      // An earlier attempt's answer: not this one's.
      return
    case .unavailable:
      if state == .starting { state = .couldntSend(reason: routed.line ?? "Can't reach your iPhone") }
    case .failed(let reason):
      if state == .starting { state = .couldntSend(reason: reason) }
    default:
      if state == .starting { state = .couldntSend(reason: WatchAnswer.wrongLine) }
    }
  }
}
