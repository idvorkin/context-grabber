//  #1599, story 1718: a thread on the wrist, its last messages oldest at the top and scrolled to the newest, each
//  saying who wrote it. With neither way to the Cockpit working it keeps what it showed and says why (story 1738).

import SwiftUI
import os
import WatchRelayKit

struct ThreadView: View {
  let title: String
  let state: WatchThreadView
  var pending: [WatchOutgoing] = []
  let refresh: () async -> Void
  var openReply: () -> Void = {}
  var retry: (String) async -> Void = { _ in }
  /// Something is over the thread, so nothing in it is being read.
  var covered = false
  var sawEnd: (WatchMessage) -> Void = { _ in }
  @Environment(\.scenePhase) var scenePhase

  var body: some View {
    ScrollViewReader { scroller in
      List {
        if state.messages.isEmpty && state.problem == nil {
          Text(state.loading ? "Loading…" : "No messages yet").foregroundStyle(.secondary)
        }
        ForEach(state.messages) { message in
          MessageRow(message: message, looking: state.fresh && scenePhase == .active && !covered, sawEnd: sawEnd)
            .id(message.id)
        }
        ForEach(pending) { outgoing in
          OutgoingRow(reply: outgoing, retry: { await retry(outgoing.id) }).id(outgoing.id)
        }
        Button("Reply", systemImage: "mic.fill") { openReply() }
          .accessibilityIdentifier("watch-reply")
          .id("reply")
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
      .onChange(of: state.messages.count + pending.count, initial: true) { _, _ in
        scroller.scrollTo("reply", anchor: .bottom)
      }
    }
    .navigationTitle(title)
  }
}

/// The input for a reply or a new chat: the watch's own dictation and scribble first, then the quick replies
/// (stories 1719, 1725, 1749).
struct ReplySheet: View {
  var prompt = "Reply to Larry"
  let send: (String) -> Void

  var body: some View {
    List {
      TextFieldLink(prompt: Text(prompt)) {
        Label("Speak or scribble", systemImage: "mic.fill")
      } onSubmit: { text in
        send(text)
      }
      .accessibilityIdentifier("watch-reply-input")
      ForEach(WatchOutbox.quickReplies, id: \.self) { quick in
        Button(quick) { send(quick) }.accessibilityIdentifier("watch-quick-\(quick)")
      }
    }
  }
}

/// A reply made here, until the thread shows it: sending, sent, waiting on the iPhone, or couldn't send with *Retry*.
struct OutgoingRow: View {
  let reply: WatchOutgoing
  let retry: () async -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("You").font(.caption2.weight(.semibold)).foregroundStyle(.blue)
      Text(reply.text).font(.footnote).fixedSize(horizontal: false, vertical: true)
      Text(reply.label).font(.caption2).foregroundStyle(reply.canRetry ? .orange : .secondary)
      if case .couldntSend(let reason) = reply.state {
        Text(reason).font(.caption2).foregroundStyle(.secondary)
      }
      if reply.canRetry {
        Button("Retry") { Task { await retry() } }.accessibilityIdentifier("watch-retry-\(reply.id)")
      }
    }
    .accessibilityIdentifier("watch-outgoing-\(reply.id)")
  }
}

struct MessageRow: View {
  let message: WatchMessage
  /// The app is in front and nothing covers the thread.
  var looking = false
  var sawEnd: (WatchMessage) -> Void = { _ in }
  @State private var endShows = false
  /// Long enough that a scroll passing over it doesn't count.
  private static let dwell: Duration = .milliseconds(600)

  var body: some View {
    let eligible = endShows && looking && message.canMarkSeen ? message : nil
    VStack(alignment: .leading, spacing: 2) {
      Text(message.speaker).font(.caption2.weight(.semibold))
        .foregroundStyle(message.fromIgor ? Color.blue : Color.green)
      Text(message.text).font(.footnote).fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .bottom) {
          if message.cut != true {
            Color.clear.frame(height: 1)
              .onScrollVisibilityChange(threshold: 0.9) { endShows = $0 }
              .allowsHitTesting(false)
          }
        }
      if message.cut == true {
        Text("… more on phone").font(.footnote.italic()).foregroundStyle(.secondary)
          .accessibilityIdentifier("watch-more-\(message.id)")
          .onScrollVisibilityChange(threshold: 0.9) { endShows = $0 }
      }
      if let at = message.at {
        Text(at, style: .relative).font(.caption2).foregroundStyle(.tertiary)
      }
    }
    .task(id: eligible) {
      guard let eligible else { return }
      do { try await Task.sleep(for: Self.dwell) } catch { return }
      guard !Task.isCancelled else { return }
      sawEnd(eligible)
    }
    .accessibilityIdentifier("watch-message-\(message.id)")
  }
}

#if DEBUG
  /// Launch hook (stories 2027, 2030): a thread of long unread replies, opened at the newest. Each reply whose end is on
  /// screen logs "seen-check end <id>", so a simulator run shows which ends count without the iPhone.
  struct SeenCheck: View {
    private let log = os.Logger(subsystem: "com.idvorkin.grabbernative.watchkitapp", category: "seen-check")
    private let messages = (1...6).map { n in
      WatchMessage(
        id: "r\(n)", speaker: "Larry", fromIgor: false,
        text: String(repeating: "Reply \(n) goes on. ", count: n == 6 ? 40 : 12), at: Date(), unread: true,
        cut: n == 6 ? true : nil)
    }

    var body: some View {
      NavigationStack {
        ThreadView(
          title: "Seen check", state: WatchThreadView(messages: messages, updatedAt: Date(), fresh: true), refresh: {},
          sawEnd: { log.info("seen-check end \($0.id, privacy: .public)") })
      }
    }
  }
#endif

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

  #Preview("Replies on their way") {
    NavigationStack {
      ThreadView(
        title: "Grabber watch app", state: WatchThreadView(messages: WatchPreviewFixtures.messages, updatedAt: Date()),
        pending: [
          WatchOutgoing(id: "a", thread: "t", text: "On my way", state: .sending),
          WatchOutgoing(id: "b", thread: "t", text: "Later", state: .waiting),
          WatchOutgoing(id: "c", thread: "t", text: "Thanks", state: .couldntSend(reason: "Can't reach your iPhone")),
        ],
        refresh: {})
    }
  }

  #Preview("Reply input") {
    ReplySheet { _ in }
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
