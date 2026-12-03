//  Stories 1781–1787 (spec 2026-12-03-larry-widget-design.md): what the Larry widget shows. The app writes what it read
//  into the App Group; the widget only draws it, with its age. Each part keeps the time its read began, and an older
//  read never replaces a newer one.

import Foundation

public struct LarryWidgetSnapshot: Codable, Equatable, Sendable {
  public struct Decisions: Codable, Equatable, Sendable {
    public let count: Int
    /// The decision changed most recently; nil with none open.
    public let newestID: String?
    public let newestTitle: String?
    public var readAt: Date

    fileprivate init(count: Int, newestID: String?, newestTitle: String?, readAt: Date) {
      self.count = count
      self.newestID = newestID
      self.newestTitle = newestTitle
      self.readAt = readAt
    }

    public init(asks: [ChatAsk], readAt: Date) {
      let newest = asks.max {
        (ChatWire.date($0.updatedAt) ?? .distantPast) < (ChatWire.date($1.updatedAt) ?? .distantPast)
      }
      count = asks.count
      newestID = newest?.id
      newestTitle = newest?.title
      self.readAt = readAt
    }

  }

  public struct Chat: Codable, Equatable, Sendable, Identifiable {
    public let key: String
    public let title: String
    public let speaker: String?
    public let lastAt: Date?
    public let unread: Bool
    public var id: String { key }

    fileprivate init(key: String, title: String, speaker: String?, lastAt: Date?, unread: Bool) {
      self.key = key
      self.title = title
      self.speaker = speaker
      self.lastAt = lastAt
      self.unread = unread
    }

    public init(_ summary: ChatSummary) {
      key = summary.key
      title = summary.title
      speaker = summary.count > 0 ? summary.lastSpeaker : nil
      lastAt = summary.count > 0 ? summary.lastAt : nil
      unread = summary.unread > 0
    }

    /// The chat's link: straight to it (story 1782).
    public var link: String { AppLink.link(for: .larryWidget(.chat(thread: key))) }
  }

  public struct Chats: Codable, Equatable, Sendable {
    public let rows: [Chat]
    public var readAt: Date

    fileprivate init(rows: [Chat], readAt: Date) {
      self.rows = rows
      self.readAt = readAt
    }

    /// Live chats in the list's own order.
    public init(threads: [ChatSummary], readAt: Date) {
      let live = ChatListSelection.live(threads)
      rows = live.prefix(LarryWidgetSnapshot.rowLimit).map(Chat.init)
      self.readAt = readAt
    }
  }

  public static let rowLimit = 4
  /// A read this old is marked, and its 0 isn't shown (story 1786).
  public static let staleAfter: TimeInterval = 3600

  public private(set) var decisions: Decisions?
  public private(set) var chats: Chats?

  public init() {}

  /// True when the widget must be drawn again: a newer read, so its age too, or a change made since.
  public mutating func take(_ new: Decisions) -> Bool {
    if let held = decisions, held.readAt > new.readAt || held == new { return false }
    decisions = new
    return true
  }

  public mutating func take(_ new: Chats) -> Bool {
    if let held = chats, held.readAt > new.readAt || held == new { return false }
    chats = new
    return true
  }

  // MARK: As drawn

  /// The count: a dash before any read, for a 0 too old to trust, and in medium for any count that old.
  public func countText(now: Date, large: Bool = true) -> String {
    guard let decisions else { return "–" }
    if !large || decisions.count == 0, isStale(decisions.readAt, now: now) { return "–" }
    return String(decisions.count)
  }

  /// The newest decision, while one is known to wait.
  public var newest: (id: String, title: String)? {
    guard let id = decisions?.newestID, let title = decisions?.newestTitle else { return nil }
    return (id, title)
  }

  /// The age shown: the older of the two reads, nil before both.
  public var readAt: Date? { [decisions?.readAt, chats?.readAt].compactMap { $0 }.min() }

  public func isStale(_ date: Date, now: Date) -> Bool { now.timeIntervalSince(date) > Self.staleAfter }

  public func isOld(now: Date) -> Bool { readAt.map { isStale($0, now: now) } ?? false }

  /// When the widget next looks different with no new read: as each part turns stale.
  public func turnsStale(after now: Date) -> [Date] {
    Set([decisions?.readAt, chats?.readAt].compactMap { $0?.addingTimeInterval(Self.staleAfter + 1) })
      .filter { $0 > now }.sorted()
  }

  /// Made-up decisions and chats, for the widget gallery.
  public static func sample(at now: Date) -> LarryWidgetSnapshot {
    var sample = LarryWidgetSnapshot()
    sample.decisions = Decisions(count: 2, newestID: "sample", newestTitle: "Pick a day for the hike", readAt: now)
    let rows = [("Weekend plans", true), ("Trip ideas", false), ("Book list", false)].map { title, unread in
      Chat(key: title, title: title, speaker: "Larry", lastAt: now.addingTimeInterval(-300), unread: unread)
    }
    sample.chats = Chats(rows: rows, readAt: now)
    return sample
  }

  // MARK: Kept in the App Group

  public func encoded() -> Data? { try? JSONEncoder().encode(self) }

  public static func decode(_ data: Data?) -> LarryWidgetSnapshot? {
    data.flatMap { try? JSONDecoder().decode(LarryWidgetSnapshot.self, from: $0) }
  }
}
