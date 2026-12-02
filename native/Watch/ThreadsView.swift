//  #1599, stories 1717 and 1721: the watch's first screen, the phone's chat threads newest first. With the phone out
//  of reach it keeps the last list and says so, with when it last updated.

import SwiftUI
import WatchRelayKit

struct ThreadsView: View {
  let threads: [WatchThread]
  let problem: String?
  let updatedAt: Date?
  let loading: Bool
  let refresh: () async -> Void

  var body: some View {
    List {
      if let problem {
        Section {
          VStack(alignment: .leading, spacing: 2) {
            Text(problem).font(.footnote).foregroundStyle(.orange)
            if let updatedAt {
              Text("Updated \(updatedAt, style: .relative) ago").font(.caption2).foregroundStyle(.secondary)
            }
          }
          .accessibilityIdentifier("watch-problem")
        }
      }
      if threads.isEmpty && problem == nil {
        Text(loading ? "Loading…" : "No chats yet").foregroundStyle(.secondary)
      }
      ForEach(threads) { thread in
        ThreadRow(thread: thread)
      }
    }
    .navigationTitle("Chats")
    .refreshable { await refresh() }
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
      Text("\(thread.speaker): \(thread.lastText)").font(.footnote).foregroundStyle(.secondary).lineLimit(2)
      if let lastAt = thread.lastAt {
        Text(lastAt, style: .relative).font(.caption2).foregroundStyle(.tertiary)
      }
    }
    .accessibilityIdentifier("watch-thread-\(thread.key)")
  }
}

#if DEBUG
  enum WatchPreviewFixtures {
    static let threads: [WatchThread] = [
      WatchThread(
        key: "igor2-88g.1", title: "Tuesday's plan", speaker: "Larry",
        lastText: "Here's the plan for Tuesday: gym at 7, then the board review.", lastAt: Date(timeIntervalSinceNow: -240),
        unread: true),
      WatchThread(
        key: "igor2-88g.2", title: "Grabber watch app", speaker: "You", lastText: "Yeah build it.",
        lastAt: Date(timeIntervalSinceNow: -3600), unread: false),
    ]
  }

  #Preview("Chats") {
    NavigationStack {
      ThreadsView(threads: WatchPreviewFixtures.threads, problem: nil, updatedAt: Date(), loading: false, refresh: {})
    }
  }

  #Preview("iPhone out of reach") {
    NavigationStack {
      ThreadsView(
        threads: WatchPreviewFixtures.threads, problem: "Can't reach your iPhone",
        updatedAt: Date(timeIntervalSinceNow: -900), loading: false, refresh: {})
    }
  }
#endif
