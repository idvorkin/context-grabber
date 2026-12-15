//  #404, story 226: the daily strip and Health numbers for the usage tile, each dated independently so a strip
//  edit cannot make yesterday's Health current. The tile draws each only on the local day it was taken.

import Foundation

public struct TodayGlance: Codable, Equatable, Sendable {
  public struct Item: Codable, Equatable, Sendable {
    /// The metric, so the tile can put its symbol before it.
    public let key: String
    /// A check mark, counter, short Health number, or "—".
    public let value: String

    public init(key: String, value: String) {
      self.key = key
      self.value = value
    }

    /// #427: a strip item that is done or counted, so the tile colours it as the home page does.
    public var isLit: Bool {
      guard DailyItem(rawValue: key) != nil else { return false }
      return value == "✓" || (Int(value) ?? 0) > 0
    }
  }

  /// The local day it was taken, as the strip keys days.
  public let day: String
  public let items: [Item]

  /// #404: sleep gives way to the daily strip; keep the other Today card numbers.
  public static let keys: [MetricKey] = [.movement, .hrv, .exerciseMinutes]

  public init(day: String, items: [Item]) {
    self.day = day
    self.items = items
  }

  /// #404: drop sleep even from a reading written by the previous app version.
  public var healthItems: [Item] { items.filter { item in Self.keys.contains { $0.rawValue == item.key } } }

  /// Only today's numbers are drawn: after midnight the line goes until the app looks again.
  public func isToday(_ today: String) -> Bool { day == today }

  public func encoded() -> Data { (try? JSONEncoder().encode(self)) ?? Data() }

  public static func decode(_ data: Data?) -> TodayGlance? {
    data.flatMap { try? JSONDecoder().decode(TodayGlance.self, from: $0) }
  }
}
