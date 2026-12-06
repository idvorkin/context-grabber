//  Stories 1799, 2039 and 2040 (bead context-grabber-m6fn, spec 2026-12-02-watch-app-design.md, "Today's habits"):
//  the phone's daily strip as one line at the bottom of Chats. A tap goes to the phone, which records it as its own
//  strip's tap (so the iPad follows through the phone's iCloud sync); the line draws only what the phone answered.

import SwiftUI
import WatchKit
import WatchRelayKit

/// What the habit line shows: the phone's last answer, whether it is today's fresh read, and why not.
struct WatchHabitsState: Codable, Equatable {
  var habits: WatchHabits?
  /// Read from the phone since Chats opened; a kept copy from before is drawn greyed.
  var fresh = false
  /// Why the last read or tap didn't land, said under the line.
  var problem: String?

  private enum CodingKeys: String, CodingKey { case habits }
}

/// The five habits in one line: a drawing and a note each, tap to check or count.
struct HabitLine: View {
  let state: WatchHabitsState
  let tap: (WatchHabit) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 0) {
        ForEach(state.habits?.habits ?? Self.placeholder) { habit in
          Button {
            tap(habit)
          } label: {
            VStack(spacing: 2) {
              HabitGlyph(item: habit.item).frame(height: 18)
              Text(habit.note).font(.system(size: 12, weight: .semibold)).monospacedDigit()
                .foregroundStyle(noteColor(habit))
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(habit.counts ? noteColor(habit) : Color.secondary)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(label(habit))
          .accessibilityIdentifier("habit-\(habit.item)")
        }
      }
      .opacity(state.fresh ? 1 : 0.5)
      if let problem = state.problem {
        Text(problem).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("habit-problem")
      }
    }
    .accessibilityIdentifier("habit-line")
  }

  private func noteColor(_ habit: WatchHabit) -> Color {
    habit.counts ? (habit.isCounter ? Self.counterColor(habit.item) : .green) : .secondary
  }

  private static func counterColor(_ item: String) -> Color { item == "balloons" ? .pink : .purple }

  private func label(_ habit: WatchHabit) -> String {
    let name = Self.names[habit.item] ?? habit.item
    if habit.isCounter, habit.value > 0 { return "\(name), \(habit.value) today" }
    if habit.counts { return "\(name), done today" }
    guard let days = habit.daysSince else { return "\(name), never" }
    return "\(name), \(days) days since"
  }

  static let names = [
    "gym": "Gym", "meditation": "Meditation", "journal": "Journal", "balloons": "Balloons", "magic": "Magic",
  ]

  /// Before the first read: the five drawings with dashes.
  static let placeholder = ["gym", "meditation", "journal", "balloons", "magic"].map {
    WatchHabit(item: $0, isCounter: $0 == "balloons" || $0 == "magic", value: 0, daysSince: nil, fixed: false)
  }
}

/// The phone strip's drawings: a kettlebell, the mind-and-body figure, the quill, the balloon poodle and the wand.
struct HabitGlyph: View {
  let item: String

  var body: some View {
    switch item {
    case "gym": WatchKettlebell(size: 15)
    case "meditation": Image(systemName: "figure.mind.and.body").font(.system(size: 14))
    case "journal": Image("strip-quill").renderingMode(.template).resizable().scaledToFit().frame(width: 17)
    case "balloons": Image("strip-poodle").renderingMode(.template).resizable().scaledToFit().frame(width: 17)
    default: Image(systemName: "wand.and.sparkles").font(.system(size: 14))
    }
  }
}

/// The phone strip's kettlebell (no kettlebell in SF Symbols): a bell under a handle, in the current colour.
/// ponytail: a copy of the phone's KettlebellIcon; one shared drawing once the prototype is approved.
struct WatchKettlebell: View {
  let size: CGFloat

  var body: some View {
    ZStack(alignment: .top) {
      RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
        .stroke(lineWidth: size * 0.14)
        .frame(width: size * 0.56, height: size * 0.46)
        .offset(y: size * 0.05)
      Circle()
        .frame(width: size * 0.78, height: size * 0.78)
        .offset(y: size * 0.22)
    }
    .frame(width: size, height: size, alignment: .top)
    .accessibilityHidden(true)
  }
}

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
}

#if DEBUG
  /// Launch hook `GRABBER_WATCH_HABITS=1` (or `away`): Chats with the habit line from fixtures, for a simulator
  /// screenshot. The watch simulator has no paired iPhone (bead context-grabber-16dt), so a tap here changes the
  /// fixture the way the phone would answer: a check flips, a counter adds one, a timer's check stays.
  struct HabitsCheck: View {
    let away: Bool
    @State private var state: WatchHabitsState

    init(away: Bool) {
      self.away = away
      _state = State(
        initialValue: WatchHabitsState(
          habits: WatchPreviewFixtures.habits, fresh: !away, problem: away ? "Can't reach your iPhone" : nil))
    }

    var body: some View {
      NavigationStack {
        ThreadsView(
          threads: WatchPreviewFixtures.threads, problem: away ? "Can't reach your iPhone" : nil,
          updatedAt: Date(timeIntervalSinceNow: -900), loading: false, refresh: {}, habits: state,
          tapHabit: tap)
      }
      // The line is the last thing on Chats: open scrolled to it, as the command line can't scroll the simulator.
      .defaultScrollAnchor(.bottom)
    }

    private func tap(_ habit: WatchHabit) {
      guard !away, let habits = state.habits else {
        state.problem = "Can't reach your iPhone — not sent"
        return
      }
      let next = habits.habits.map { h -> WatchHabit in
        guard h.item == habit.item, !h.fixed else { return h }
        let value = h.isCounter ? h.value + 1 : (h.value > 0 ? 0 : 1)
        return WatchHabit(item: h.item, isCounter: h.isCounter, value: value, daysSince: value > 0 ? 0 : h.daysSince, fixed: false)
      }
      state = WatchHabitsState(habits: WatchHabits(day: habits.day, habits: next), fresh: true)
    }
  }
#endif
