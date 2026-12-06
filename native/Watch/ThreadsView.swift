//  #1599, stories 1717 and 1721: the watch's first screen, the phone's live and Done threads. With the phone out
//  of reach it keeps the last list and says so, with when it last updated.

import SwiftUI
import WatchRelayKit

struct ThreadsView: View {
  let threads: [WatchThread]
  let problem: String?
  let loading: Bool
  let refresh: () async -> Void
  /// The open asks' count, for the row into *Decisions*; nil before the first read.
  var asksCount: Int?
  /// The new chat under way, its line under *New chat* (stories 1749–1753).
  var newChat: WatchNewChat?
  var openNewChat: () -> Void = {}
  var retryNewChat: () async -> Void = {}
  /// The phone's daily strip, the last line on Chats (stories 1799, 2039, 2040); nil hides it.
  var habits: WatchHabitsState?
  var tapHabit: (WatchHabit) -> Void = { _ in }
  @State private var doneOpen = false

  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 8) {
        if loading {
          ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Refreshing chats")
        }
        Button("New chat", systemImage: "square.and.pencil") { openNewChat() }
          .disabled(newChat?.blocksAnother == true)
          .accessibilityIdentifier("watch-new-chat")
        if let newChat {
          VStack(alignment: .leading, spacing: 2) {
            Text(newChat.text).font(.footnote).lineLimit(2)
            Text(newChat.label).font(.caption2).foregroundStyle(newChat.canRetry ? .orange : .secondary)
            if newChat.canRetry {
              Button("Retry") { Task { await retryNewChat() } }.accessibilityIdentifier("watch-new-chat-retry")
            }
          }
          .accessibilityIdentifier("watch-new-chat-state")
        }
        NavigationLink(value: WatchScreen.decisions) {
          HStack {
            Label("Decisions", systemImage: "checkmark.circle")
            Spacer()
            if let asksCount, asksCount > 0 { Text("\(asksCount)").foregroundStyle(.orange) }
          }
        }
        .accessibilityIdentifier("watch-decisions")
        if let problem {
          VStack(alignment: .leading, spacing: 2) {
            // No time since the list last updated (bead context-grabber-1c0o).
            Text(problem).font(.footnote).foregroundStyle(.orange)
          }
          .accessibilityIdentifier("watch-problem")
        }
        if threads.isEmpty && problem == nil && !loading {
          Text("No chats yet").foregroundStyle(.secondary)
        }
        ForEach(threads.filter { !$0.done }) { thread in
          NavigationLink(value: WatchScreen.thread(thread)) { ThreadRow(thread: thread) }
        }
        let done = threads.filter(\.done)
        if !done.isEmpty {
          Button {
            doneOpen.toggle()
          } label: {
            Label("Done (\(done.count))", systemImage: doneOpen ? "chevron.down" : "chevron.right")
          }
          .accessibilityValue(doneOpen ? "Expanded" : "Collapsed")
          if doneOpen {
            ForEach(done) { thread in
              NavigationLink(value: WatchScreen.thread(thread)) { ThreadRow(thread: thread) }
            }
          }
        }
        if let habits {
          HabitLine(state: habits, tap: tapHabit).padding(.top, 6)
        }
      }
      .padding(.horizontal)
    }
    .navigationTitle("Chats")
    .scrollBounceBehavior(.always)
    .onScrollPhaseChange { oldPhase, newPhase, context in
      let geometry = context.geometry
      guard oldPhase == .interacting, newPhase == .idle || newPhase == .decelerating,
        geometry.contentOffset.y + geometry.contentInsets.top < -24, !loading
      else { return }
      Task { await refresh() }
    }
  }
}

struct ThreadRow: View {
  let thread: WatchThread

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 4) {
        if thread.unread {
          Circle().fill(.blue).frame(width: 6, height: 6).accessibilityLabel("Unread")
        }
        Text(thread.title).font(.headline).lineLimit(1)
      }
      if let speaker = thread.speaker {
        Text(speaker).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
      }
    }
    .padding(8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.regularMaterial, in: .rect(cornerRadius: 12))
    .accessibilityIdentifier("watch-thread-\(thread.key)")
  }
}

#if DEBUG
  enum WatchPreviewFixtures {
    static let threads: [WatchThread] = [
      WatchThread(
        key: "igor2-88g.1", title: "Tuesday's plan", speaker: "Larry", lastAt: Date(timeIntervalSinceNow: -240),
        unread: true, done: false),
      WatchThread(
        key: "igor2-88g.2", title: "Grabber watch app", speaker: "You", lastAt: Date(timeIntervalSinceNow: -3600),
        unread: false, done: true),
    ]

    static let newChat = WatchNewChat("Can we plan Saturday's ride?", id: "preview")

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

  #Preview("Chats") {
    NavigationStack {
      ThreadsView(threads: WatchPreviewFixtures.threads, problem: nil, loading: false, refresh: {})
    }
  }

  #Preview("A new chat starting") {
    NavigationStack {
      ThreadsView(
        threads: WatchPreviewFixtures.threads, problem: nil, loading: false, refresh: {},
        newChat: WatchPreviewFixtures.newChat)
    }
  }

  #Preview("iPhone out of reach") {
    NavigationStack {
      ThreadsView(
        threads: WatchPreviewFixtures.threads, problem: "Can't reach your iPhone",
        loading: false, refresh: {})
    }
  }
#endif
