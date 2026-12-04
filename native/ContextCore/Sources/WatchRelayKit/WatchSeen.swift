//  Stories 2027–2030 (spec 2026-12-02-watch-app-design.md, *A thread*; bead context-grabber-7mlv): a reply counts as read
//  on the watch once its end was on screen. The Cockpit marks everything up to a message, so the watch names the newest
//  one before which no unread reply's end is still unseen.

import ChatWireKit
import Foundation

public enum WatchSeen {
  /// Where Igor stopped reading, from the Cockpit's thread answer; nil when it doesn't say (an older Cockpit).
  public static func mark(in body: Data) -> String? {
    (try? JSONSerialization.jsonObject(with: body) as? [String: Any])?["seen"] as? String
  }

  /// Whether a reply is later than `mark`, the Cockpit's own rule: the stamp `mark` names is read. A reply that lands
  /// with the stamp of the one last marked therefore counts read here and on the Cockpit alike; that sub-second race
  /// costs one reply and keeps watch and phone agreeing (Larry, 2026-12-03). The same millisecond under a different
  /// stamp, or a stamp that can't be read, is unread: dates here keep milliseconds, the Cockpit's stamps finer.
  static func isUnread(_ message: ChatMessage, after mark: String) -> Bool {
    guard message.who == "larry" else { return false }
    if mark.isEmpty { return true }
    if message.ts == mark { return false }
    guard let at = message.at, let seenAt = ChatWire.date(mark) else { return true }
    return at >= seenAt
  }

  /// The message ID to mark the thread read up to, given the messages whose ends were on screen; nil for nothing new.
  public static func upToID(_ messages: [WatchMessage], ended: Set<String>) -> String? {
    var newest: String?
    for message in messages {
      guard let unread = message.unread else { break }
      if !unread { continue }
      guard message.canMarkSeen, ended.contains(message.id) else { break }
      newest = message.id
    }
    return newest
  }
}

/// A thread's reading on the watch: the ends seen, and the mark still to reach the Cockpit. In memory only: after a
/// restart the Cockpit still has the replies unread.
public struct WatchReading: Equatable, Sendable {
  private var ended: Set<String> = []
  /// The mark last taken by the Cockpit.
  private var taken: String?
  private var sending = false

  public init() {}

  /// This message's end was on screen.
  public mutating func sawEnd(of id: String) { ended.insert(id) }

  /// The mark to send now, nil for none: one at a time, and never one the Cockpit has taken. One that failed is
  /// offered again by the next call; the Cockpit never moves it back, so sending twice is safe (story 2029).
  public mutating func next(_ messages: [WatchMessage]) -> String? {
    guard !sending, let mark = WatchSeen.upToID(messages, ended: ended), mark != taken else { return nil }
    sending = true
    return mark
  }

  public mutating func sent(_ mark: String, ok: Bool) {
    sending = false
    if ok { taken = mark }
  }
}
