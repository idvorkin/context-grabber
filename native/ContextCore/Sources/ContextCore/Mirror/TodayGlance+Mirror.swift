//  #404, story 226: the usage tile's numbers made from the Today cards and the strip, apart from `TodayGlance` so the
//  widgets read the glance through ExtensionCore without the Mirror (plan 2026-12-14-extension-core-plan.md).

extension TodayGlance {
  public init(cards: [MetricCard], day: String) {
    self.init(
      day: day,
      items: Self.keys.map { key in
        let value = cards.first { $0.key == key }?.value ?? MirrorText.none
        return Item(key: key.rawValue, value: Self.short(value, key: key))
      })
  }

  /// The app's displayed values, including meditation from breathing or Health and counts merged across peers.
  public init(day: String, values: [DailyItem: Int], meditationDone: Bool) {
    self.init(
      day: day,
      items: [DailyItem.meditation, .journal, .balloons, .magic].map { item in
        let count = max(0, values[item] ?? 0)
        let done = item == .meditation ? meditationDone : count > 0
        return Item(key: item.rawValue, value: item.isCounter ? String(count) : (done ? "✓" : "○"))
      })
  }

  /// The card's words, cut to fit a widget's line: "65.2 ms" is 65 ms, "38 min" 38m.
  static func short(_ value: String, key: MetricKey) -> String {
    guard value != MirrorText.none else { return value }
    switch key {
    case .hrv:
      let number = value.replacingOccurrences(of: " ms", with: "")
      return Double(number).map { "\(Int($0.rounded())) ms" } ?? value
    case .exerciseMinutes: return value.replacingOccurrences(of: " min", with: "m")
    default: return value
    }
  }
}
