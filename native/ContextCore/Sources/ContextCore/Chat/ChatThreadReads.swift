//  What a thread's read does once it lands, and what an open thread's polls add up to ("Chats load slow",
//  2026-11-25; #809; story 2050): the outbox items the Cockpit now holds, a failed reply to log, whether the read
//  marks the thread seen, and the quiet polls logged when the thread closes. The app's model reads and logs.

import Foundation

public enum ChatThreadLanding {
  /// What a landed read means beyond its rows.
  public struct Landed: Equatable, Sendable {
    /// Sent messages the Cockpit's thread now holds: done with the outbox.
    public let delivered: [InboxItem]
    /// The newest message is an error that wasn't there before: logged as a failed reply.
    public let failedReply: ChatMessage?
    /// The read marks the thread seen: the open's first read, or a new reply from Larry on screen.
    public let marksSeen: Bool
  }

  /// `before`: the newest message id the thread showed before this read, nil when it showed none.
  public static func landed(
    _ key: String, rows: [ChatMessage], before: String?, opening: Bool, items: [InboxItem]
  ) -> Landed {
    let failed = rows.last.flatMap { $0.isError && $0.id != before ? $0 : nil }
    let known = Set(rows.map(\.id))
    let delivered = items.filter { $0.status == .sent && $0.chatThread == key && known.contains($0.id) }
    let reply = rows.last.map { $0.id != before && !$0.fromIgor && !$0.isSystem } ?? false
    return Landed(delivered: delivered, failedReply: failed, marksSeen: opening || (before != nil && reply))
  }
}

/// Each open thread's polls: "no change" answers counted, and the bytes every read brought, logged when it closes.
public struct ChatPollTally: Equatable, Sendable {
  public struct Tally: Equatable, Sendable {
    public var unchanged = 0
    public var bytes = 0

    public init(unchanged: Int = 0, bytes: Int = 0) {
      self.unchanged = unchanged
      self.bytes = bytes
    }
  }

  private var tallies: [String: Tally] = [:]

  public init() {}

  /// A read's outcome and size. A failed read counts nothing (its failure is logged where it failed).
  public mutating func read(_ key: String, _ outcome: ChatThreadPoll.Outcome, bytes: Int) {
    switch outcome {
    case .unchanged: tallies[key, default: Tally()].unchanged += 1
    case .whole, .changed: tallies[key, default: Tally()].bytes += bytes
    case .failed: break
    }
  }

  /// The thread closed: its tally, when any poll came back unchanged, and forgotten either way.
  public mutating func closed(_ key: String) -> Tally? {
    guard let tally = tallies.removeValue(forKey: key), tally.unchanged > 0 else { return nil }
    return tally
  }
}

/// A pull request's state on its chip (#736, option C): what the Cockpit last said of each ref, and a Cockpit that
/// stays down logged once until a check succeeds.
public struct ChatPRWatch: Equatable, Sendable {
  public private(set) var states: [String: ChatLink.PullRequestState] = [:]
  private var failing = false

  public init() {}

  /// An answer for `refs`: true when a chip's state changed. A ref the answer leaves out goes back to its number alone.
  public mutating func answered(_ refs: [String], _ answer: ChatPRStates.Answer) -> Bool {
    failing = false
    var next = states
    for ref in refs { next[ref] = answer.states[ref] }
    guard next != states else { return false }
    states = next
    return true
  }

  /// A check failed: true when it is the first since one succeeded, to log. The chips keep what they showed.
  public mutating func failed() -> Bool {
    guard !failing else { return false }
    failing = true
    return true
  }
}

/// Links in a thread (#736): the threads whose strip Igor folded away, remembered across launches, and each thread's
/// links from its last read, for the open thread's strip and a wide list's rows.
public struct ChatThreadLinks: Equatable, Sendable {
  public static let settingKey = "chat_links_folded"

  public private(set) var folded: Set<String>
  public private(set) var links: [String: [ChatLink]] = [:]
  /// The row's last activity each thread's links were read for: read again only when it changes.
  private var readFor: [String: String] = [:]

  /// What the views read: the folds and the links, not when each row's links were read.
  public struct Shown: Equatable, Sendable {
    let folded: Set<String>
    let links: [String: [ChatLink]]
  }

  public var shown: Shown { Shown(folded: folded, links: links) }

  /// From the saved setting; nothing folded when there is none or it can't be read.
  public init(saved: String?) {
    folded = saved.flatMap { try? JSONDecoder().decode(Set<String>.self, from: Data($0.utf8)) } ?? []
  }

  /// The setting to keep, sorted so the same folds save the same.
  public var saved: String? {
    (try? JSONEncoder().encode(folded.sorted())).map { String(decoding: $0, as: UTF8.self) }
  }

  public mutating func setFolded(_ key: String, _ isFolded: Bool) {
    if isFolded { folded.insert(key) } else { folded.remove(key) }
  }

  /// A wide list's row reads its thread's links once per new activity, and only for a thread with messages.
  public func rowNeedsRead(_ thread: ChatSummary) -> Bool { thread.count > 0 && readFor[thread.key] != thread.lastTs }

  /// A row's read of its thread landed.
  public mutating func rowRead(_ thread: ChatSummary, _ rows: [ChatMessage]) {
    readFor[thread.key] = thread.lastTs
    links[thread.key] = ChatLinks.inThread(rows)
  }

  /// A row's read failed: not tried again until the thread's next activity. The row shows none.
  public mutating func rowFailed(_ thread: ChatSummary) { readFor[thread.key] = thread.lastTs }

  /// The open thread's read landed.
  public mutating func threadRead(_ key: String, _ rows: [ChatMessage]) { links[key] = ChatLinks.inThread(rows) }

  /// Story 1135: the Cockpit's site names changed: every chip reads them.
  public mutating func relabel() { links = links.mapValues { $0.map(ChatLinks.relabeled) } }
}
