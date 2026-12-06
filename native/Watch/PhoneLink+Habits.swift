//  Stories 1799, 2039 and 2040 (bead context-grabber-m6fn, spec 2026-12-02-watch-app-design.md, "Today's habits"):
//  the watch's side of the habit line. It reads the phone's strip and sends taps through the relay; the line draws only
//  what the phone answered, and keeps the last read on disk, greyed, until a fresh one lands.

import Foundation
import WatchConnectivity
import WatchKit
import WatchRelayKit

extension PhoneLink {
  /// Reads the phone's strip (story 1799). Phone-only: a direct Cockpit endpoint has no strip.
  func loadHabits() async {
    let id = nextHabitsRequest()
    let routed = await send(.habits)
    land(routed, tapped: nil, id: id)
  }

  /// One tap on a habit (story 2039). Out of reach, nothing changes and nothing is sent later (story 2040).
  func tapHabit(_ item: String) async {
    let id = nextHabitsRequest()
    let routed = await send(.habit(item: item))
    land(routed, tapped: item, id: id)
  }

  /// The phone went out of reach: the line greys and says so without waiting for a request (story 2040).
  func habitsOutOfReach() {
    habits.fresh = false
    habits.problem = "Can't reach your iPhone"
  }

  private func nextHabitsRequest() -> Int {
    habits.request += 1
    return habits.request
  }

  /// A request's result, unless a newer one was asked since: an older answer never overwrites a newer one.
  private func land(_ routed: WatchRouted, tapped: String?, id: Int) {
    if let tapped { feel(routed.reply, tapped: tapped) }
    guard id == habits.request else { return }
    var state = habits
    switch routed.reply {
    case .habits(let fresh):
      state = WatchHabitsState(habits: fresh, fresh: true, problem: nil, request: id)
      saveHabits(state)
    case .failed(let reason):
      state.problem = reason
    case .unavailable(let why):
      state.fresh = false
      let line = routed.line ?? "Can't reach your iPhone"
      // Sent with nothing certain back, the tap may have landed: never sent again, and read again once in reach.
      state.problem =
        tapped == nil ? line : why == .notSent ? line + " — not sent" : "Not confirmed — check the phone"
      if tapped != nil, why != .notSent { rereadAfterUnconfirmed(id) }
    default:
      state.problem = "The iPhone answered the wrong question"
    }
    habits = state
  }

  /// After a tap with no certain answer, the strip is read again shortly, never the tap; out of reach, `catchUp` reads
  /// it once the phone is back (story 2040).
  private func rereadAfterUnconfirmed(_ id: Int) {
    Task {
      try? await Task.sleep(for: .seconds(2))
      guard id == habits.request, WCSession.default.isReachable else { return }
      await loadHabits()
    }
  }

  /// The wrist's answer to a tap: a click once the phone saved it, a failure tap for a check that stays or no save.
  private func feel(_ reply: WatchReply, tapped: String) {
    if case .habits(let fresh) = reply, fresh.habits.first(where: { $0.item == tapped })?.fixed != true {
      WKInterfaceDevice.current().play(.click)
    } else {
      WKInterfaceDevice.current().play(.failure)
    }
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
