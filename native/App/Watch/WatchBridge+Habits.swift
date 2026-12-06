//  Stories 1799 and 2039 (bead context-grabber-m6fn, spec 2026-12-02-watch-app-design.md, "Today's habits"): the
//  phone's side of the watch's habit line. A tap from the watch is the strip's own change(), logged via watch, so the
//  iPad follows through the strip's iCloud sync; the answer is the strip as the phone now shows it.

#if os(iOS) && !targetEnvironment(macCatalyst)

  import ContextCore
  import Foundation
  import WatchRelayKit

  extension WatchBridge {
    /// The phone's strip for the watch, after applying `tap` (an item's name) when there is one. The strip is answered
    /// only once it was read, and after a tap only once the tap was saved or was a check that stays.
    func habitsReply(tap: String?) -> WatchReply {
      guard let strip else { return .failed(reason: "No daily strip on this phone") }
      if let tap {
        guard let item = DailyItem(rawValue: tap) else { return .failed(reason: "Unknown habit") }
        if case .failed(let reason) = strip.change(item, from: "watch") { return .failed(reason: reason) }
      } else if !strip.refresh() {
        return .failed(reason: "Couldn't read the daily strip on the iPhone")
      }
      var values: [String: Int] = [:]
      for item in DailyItem.allCases { values[item.rawValue] = strip.value(item) }
      // Gym and Meditation also count from the timer, breathing or Health, as the strip draws them.
      values[DailyItem.gym.rawValue] = strip.gymToday ? 1 : 0
      values[DailyItem.meditation.rawValue] = strip.meditationToday ? 1 : 0
      return .habits(
        WatchHabits(
          day: strip.today, items: DailyItem.allCases.map { ($0.rawValue, $0.isCounter) }, values: values,
          daysSince: Dictionary(uniqueKeysWithValues: strip.daysSince.map { ($0.key.rawValue, $0.value) }),
          fixed: Set(DailyItem.allCases.filter(strip.isFixed).map(\.rawValue))))
    }
  }

#endif
