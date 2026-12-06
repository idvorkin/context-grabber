//  Stories 1799, 2039 and 2040 (bead context-grabber-m6fn, spec 2026-12-02-watch-app-design.md, "Today's habits"):
//  the phone's daily strip as the watch shows it at the bottom of Chats. The phone's strip is the only store: the
//  watch reads it and sends taps, and draws only what the phone answered.

import Foundation

/// One habit on the line, as the phone's strip shows it today.
public struct WatchHabit: Codable, Hashable, Sendable, Identifiable {
  /// The strip's item: gym, meditation, journal, balloons or magic.
  public let item: String
  /// A counter (balloons, magic) rather than a check.
  public let isCounter: Bool
  /// Today's value: a check's 0 or 1, a counter's count.
  public let value: Int
  /// Days since its last day; 0 when today counts, nil before the first.
  public let daysSince: Int?
  /// A check the Gym Timer, breathing or Health supplied today: a tap can't take it back.
  public let fixed: Bool
  public var id: String { item }

  public init(item: String, isCounter: Bool, value: Int, daysSince: Int?, fixed: Bool) {
    self.item = item
    self.isCounter = isCounter
    self.value = value
    self.daysSince = daysSince
    self.fixed = fixed
  }

  /// Today counts: a check is done, a counter is above 0.
  public var counts: Bool { value > 0 || (!isCounter && daysSince == 0) }

  /// What the line says beside the drawing: ✓ for a done check, a counter's count, else the grey days since.
  public var note: String {
    if isCounter, value > 0 { return "\(value)" }
    if !isCounter, counts { return "✓" }
    guard let days = daysSince else { return "–" }
    return "\(days)d"
  }
}

/// The phone's whole strip for one local day.
public struct WatchHabits: Codable, Equatable, Sendable {
  /// The phone's local day, YYYY-MM-DD.
  public let day: String
  public let habits: [WatchHabit]

  public init(day: String, habits: [WatchHabit]) {
    self.day = day
    self.habits = habits
  }
}

extension WatchHabits {
  /// The phone's strip as the watch shows it (story 1799), from plain values so it is host-tested. `items`: each habit
  /// in the strip's order and whether it counts; `values`: today's value per item; `daysSince`: each item's days since
  /// its last day; `fixed`: the checks the Gym Timer, breathing or Health supplied today. A check is 1 when today counts
  /// by any source, as the phone's strip draws it.
  public init(
    day: String, items: [(name: String, isCounter: Bool)], values: [String: Int], daysSince: [String: Int],
    fixed: Set<String>
  ) {
    self.init(
      day: day,
      habits: items.map { item in
        let since = daysSince[item.name]
        let value =
          item.isCounter ? max(0, values[item.name] ?? 0) : ((values[item.name] ?? 0) > 0 || since == 0 ? 1 : 0)
        return WatchHabit(
          item: item.name, isCounter: item.isCounter, value: value, daysSince: since,
          fixed: !item.isCounter && fixed.contains(item.name))
      })
  }
}
