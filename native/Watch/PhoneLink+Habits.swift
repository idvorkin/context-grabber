//  Stories 1799, 2039 and 2040 (bead context-grabber-m6fn, spec 2026-12-02-watch-app-design.md, "Today's habits"):
//  the watch's side of the habit line. It reads the phone's strip and sends taps through the relay; the line draws only
//  what the phone answered, and keeps the last read on disk, greyed, until a fresh one lands.

import Foundation
import WatchKit
import WatchRelayKit

extension PhoneLink {
  /// Reads the phone's strip (story 1799). Phone-only: a direct Cockpit endpoint has no strip.
  func loadHabits() async {
    let routed = await send(.habits)
    land(routed, tapped: nil)
  }

  /// One tap on a habit (story 2039). Out of reach, nothing changes and nothing is sent later (story 2040).
  func tapHabit(_ habit: WatchHabit) async {
    let routed = await send(.habit(item: habit.item))
    land(routed, tapped: habit)
  }

  private func land(_ routed: WatchRouted, tapped: WatchHabit?) {
    var state = habits
    switch routed.reply {
    case .habits(let fresh):
      state = WatchHabitsState(habits: fresh, fresh: true, problem: nil)
      // A check the timer, breathing or Health supplied stays: the tap changed nothing, and the wrist says so.
      if let tapped, fresh.habits.first(where: { $0.item == tapped.item })?.fixed == true {
        WKInterfaceDevice.current().play(.failure)
      } else if tapped != nil {
        WKInterfaceDevice.current().play(.click)
      }
      saveHabits(state)
    case .failed(let reason):
      state.problem = reason
    case .unavailable:
      state.fresh = false
      state.problem = (routed.line ?? "Can't reach your iPhone") + (tapped == nil ? "" : " — not sent")
      if tapped != nil { WKInterfaceDevice.current().play(.failure) }
    default:
      state.problem = "The iPhone answered the wrong question"
    }
    habits = state
  }

  private static var habitsCache: URL { URL.cachesDirectory.appending(path: "watch-habits.json") }

  /// The last read, drawn greyed until a fresh one lands (story 2040).
  static func cachedHabits() -> WatchHabitsState {
    guard let data = try? Data(contentsOf: habitsCache),
      let kept = try? JSONDecoder().decode(WatchHabitsState.self, from: data)
    else { return WatchHabitsState() }
    return WatchHabitsState(habits: kept.habits)
  }

  private func saveHabits(_ state: WatchHabitsState) {
    if let data = try? JSONEncoder().encode(state) {
      try? data.write(to: Self.habitsCache, options: [.atomic, .completeFileProtection])
    }
  }
}
