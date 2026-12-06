//  Stories 1799, 2039 and 2040 (bead context-grabber-m6fn, spec 2026-12-02-watch-app-design.md, "Today's habits"):
//  the phone's daily strip as one line at the bottom of Chats. A tap goes to the phone, which records it as its own
//  strip's tap (so the iPad follows through the phone's iCloud sync); the line draws only what the phone answered.

import SwiftUI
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
    case "gym": KettlebellIcon(size: 15)
    case "meditation": Image(systemName: "figure.mind.and.body").font(.system(size: 14))
    case "journal": Image("strip-quill").renderingMode(.template).resizable().scaledToFit().frame(width: 17)
    case "balloons": Image("strip-poodle").renderingMode(.template).resizable().scaledToFit().frame(width: 17)
    default: Image(systemName: "wand.and.sparkles").font(.system(size: 14))
    }
  }
}

#if DEBUG
  extension WatchPreviewFixtures {
    /// Gym from the timer today, Journal three days ago, two balloons, Magic never (stories 1799, 2039).
    static let habits = WatchHabits(
      day: "2026-12-06",
      habits: [
        WatchHabit(item: "gym", isCounter: false, value: 1, daysSince: 0, fixed: true),
        WatchHabit(item: "meditation", isCounter: false, value: 0, daysSince: 1, fixed: false),
        WatchHabit(item: "journal", isCounter: false, value: 0, daysSince: 3, fixed: false),
        WatchHabit(item: "balloons", isCounter: true, value: 2, daysSince: 0, fixed: false),
        WatchHabit(item: "magic", isCounter: true, value: 0, daysSince: nil, fixed: false),
      ])
  }

  #Preview("Today's habits") {
    NavigationStack {
      ThreadsView(
        threads: WatchPreviewFixtures.threads, problem: nil, updatedAt: Date(), loading: false, refresh: {},
        habits: WatchHabitsState(habits: WatchPreviewFixtures.habits, fresh: true))
    }
  }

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
