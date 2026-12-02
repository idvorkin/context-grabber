//  #1599, story 1718: a thread on the wrist, its last messages oldest at the top and scrolled to the newest, each
//  saying who wrote it. With neither way to the Cockpit working it keeps what it showed and says why (story 1721).

import SwiftUI
import WatchRelayKit

struct ThreadView: View {
  let title: String
  let state: WatchThreadView
  let refresh: () async -> Void

  var body: some View {
    ScrollViewReader { scroller in
      List {
        if state.messages.isEmpty && state.problem == nil {
          Text(state.loading ? "Loading…" : "No messages yet").foregroundStyle(.secondary)
        }
        ForEach(state.messages) { message in
          MessageRow(message: message).id(message.id)
        }
        // watchOS doesn't offer pull to refresh on a list, so the thread has a button.
        Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }
          .disabled(state.loading)
          .accessibilityIdentifier("watch-thread-refresh")
      }
      .safeAreaInset(edge: .top) {
        if let problem = state.problem {
          VStack(alignment: .leading, spacing: 2) {
            Text(problem).font(.footnote).foregroundStyle(.orange)
            if let updatedAt = state.updatedAt {
              Text("Updated \(updatedAt, style: .relative) ago").font(.caption2).foregroundStyle(.secondary)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal)
          .background(.black)
          .accessibilityIdentifier("watch-thread-problem")
        }
      }
      .onChange(of: state.messages.last?.id, initial: true) { _, last in
        if let last { scroller.scrollTo(last, anchor: .bottom) }
      }
    }
    .navigationTitle(title)
  }
}

struct MessageRow: View {
  let message: WatchMessage

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(message.speaker).font(.caption2.weight(.semibold))
        .foregroundStyle(message.fromIgor ? Color.blue : Color.green)
      Text(message.text).font(.footnote).fixedSize(horizontal: false, vertical: true)
      if let at = message.at {
        Text(at, style: .relative).font(.caption2).foregroundStyle(.tertiary)
      }
    }
    .accessibilityIdentifier("watch-message-\(message.id)")
  }
}

#if DEBUG
  extension WatchPreviewFixtures {
    static let messages: [WatchMessage] = [
      WatchMessage(
        id: "1", speaker: "You", fromIgor: true, text: "Does Grabber have a watch app?",
        at: Date(timeIntervalSinceNow: -3900)),
      WatchMessage(
        id: "2", speaker: "Larry", fromIgor: false,
        text: "Not yet. It'd be mostly the chat: the threads, a thread's last messages, a dictated reply, and the "
          + "Inbox asks with one-tap options.", at: Date(timeIntervalSinceNow: -3700)),
      WatchMessage(
        id: "3", speaker: "You", fromIgor: true, text: "Yeah build it.", at: Date(timeIntervalSinceNow: -3600)),
    ]
  }

  #Preview("A thread") {
    NavigationStack {
      ThreadView(
        title: "Grabber watch app", state: WatchThreadView(messages: WatchPreviewFixtures.messages, updatedAt: Date()),
        refresh: {})
    }
  }

  #Preview("iPhone out of reach") {
    NavigationStack {
      ThreadView(
        title: "Grabber watch app",
        state: WatchThreadView(
          messages: WatchPreviewFixtures.messages, updatedAt: Date(timeIntervalSinceNow: -900),
          problem: "Can't reach your iPhone"),
        refresh: {})
    }
  }
#endif
