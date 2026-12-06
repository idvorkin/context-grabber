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
  /// The newest read or tap asked of the phone: an older one's answer lands on nothing.
  var request = 0

  private enum CodingKeys: String, CodingKey { case habits }
}

/// The five habits in one line: a drawing and a note each, tap to check or count. Only the phone's answer for today is
/// drawn; before one, or with a kept one from an earlier day, each habit reads "?".
struct HabitLine: View {
  let state: WatchHabitsState
  let tap: (String) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 0) {
        ForEach(cells) { cell in
          Button {
            tap(cell.item)
          } label: {
            VStack(spacing: 2) {
              HabitGlyph(item: cell.item).frame(height: 18)
              Text(cell.habit?.note ?? "?").font(.system(size: 12, weight: .semibold)).monospacedDigit()
                .foregroundStyle(noteColor(cell.habit))
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(noteColor(cell.habit))
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(label(cell))
          .accessibilityIdentifier("habit-\(cell.item)")
        }
      }
      .opacity(state.fresh ? 1 : 0.5)
      if let problem = state.problem {
        Text(problem).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("habit-problem")
      }
    }
    .accessibilityIdentifier("habit-line")
  }

  private struct Cell: Identifiable {
    let item: String
    let habit: WatchHabit?
    var id: String { item }
  }

  private var cells: [Cell] {
    guard let today = state.habits, today.isToday() else { return Self.items.map { Cell(item: $0, habit: nil) } }
    return today.habits.map { Cell(item: $0.item, habit: $0) }
  }

  private func noteColor(_ habit: WatchHabit?) -> Color {
    guard let habit, habit.counts else { return .secondary }
    return habit.isCounter ? Self.counterColor(habit.item) : .green
  }

  private static func counterColor(_ item: String) -> Color { item == "balloons" ? .pink : .purple }

  private func label(_ cell: Cell) -> String {
    let name = Self.names[cell.item] ?? cell.item
    guard let habit = cell.habit else { return "\(name), unknown" }
    if habit.isCounter, habit.value > 0 { return "\(name), \(habit.value) today" }
    if habit.counts { return "\(name), done today" }
    guard let days = habit.daysSince else { return "\(name), never" }
    return "\(name), \(days) days since"
  }

  static let names = [
    "gym": "Gym", "meditation": "Meditation", "journal": "Journal", "balloons": "Balloons", "magic": "Magic",
  ]

  /// The phone strip's five habits in its order, drawn before its first answer.
  static let items = ["gym", "meditation", "journal", "balloons", "magic"]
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
    static var habits: WatchHabits {
      WatchHabits(
        day: WatchHabits.day(of: Date()),
        habits: [
          WatchHabit(item: "gym", isCounter: false, value: 1, daysSince: 0, fixed: true),
          WatchHabit(item: "meditation", isCounter: false, value: 0, daysSince: 1, fixed: false),
          WatchHabit(item: "journal", isCounter: false, value: 0, daysSince: 3, fixed: false),
          WatchHabit(item: "balloons", isCounter: true, value: 2, daysSince: 0, fixed: false),
          WatchHabit(item: "magic", isCounter: true, value: 0, daysSince: nil, fixed: false),
        ])
    }
  }

  #Preview("Today's habits") {
    NavigationStack {
      ThreadsView(
        threads: WatchPreviewFixtures.threads, problem: nil, updatedAt: Date(), loading: false, refresh: {},
        habits: WatchHabitsState(habits: WatchPreviewFixtures.habits, fresh: true))
    }
  }

  /// Launch hook `GRABBER_WATCH_HABITS=1` (or `away`): Chats with the habit line from fixtures, for a simulator
  /// screenshot. The watch simulator has no paired iPhone (bead context-grabber-16dt), so a tap here does nothing;
  /// the phone's real handler is smoked on the iPhone simulator (`GRABBER_WATCH_REQUEST=habits` or `habit:<item>`).
  struct HabitsCheck: View {
    let away: Bool

    var body: some View {
      NavigationStack {
        ThreadsView(
          threads: WatchPreviewFixtures.threads, problem: away ? "Can't reach your iPhone" : nil,
          updatedAt: Date(timeIntervalSinceNow: -900), loading: false, refresh: {},
          habits: WatchHabitsState(
            habits: WatchPreviewFixtures.habits, fresh: !away, problem: away ? "Can't reach your iPhone" : nil))
      }
      // The line is the last thing on Chats: open scrolled to it, as the command line can't scroll the simulator.
      .defaultScrollAnchor(.bottom)
    }
  }
#endif
