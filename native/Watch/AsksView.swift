//  #1599, stories 1720, 1722, 1729–1734, 1736, 1741: the Inbox's open asks on the wrist (spec *Decisions*). Thin views:
//  the order and the marks come from WatchAsk, what a tap came to from WatchAskBook.

import SwiftUI
import WatchRelayKit

/// The screens over Chats.
enum WatchScreen: Hashable {
  case thread(WatchThread)
  case decisions
  case ask(String)
}

/// What the open input is for.
enum WatchCompose: Hashable, Identifiable {
  case newChat
  case reply(thread: String)

  var id: Self { self }
}

/// The open asks by title, in the Cockpit's order.
struct AsksView: View {
  let asks: [WatchAsk]
  let loaded: Bool
  let problem: String?
  let refresh: () async -> Void

  var body: some View {
    List {
      if let problem {
        Text(problem).font(.footnote).foregroundStyle(.orange).accessibilityIdentifier("watch-asks-problem")
      }
      if asks.isEmpty && problem == nil {
        Text(loaded ? "No decisions waiting" : "Loading…").foregroundStyle(.secondary)
      }
      ForEach(asks) { ask in
        NavigationLink(value: WatchScreen.ask(ask.id)) {
          Text(ask.title).font(.headline).lineLimit(3)
        }
        .accessibilityIdentifier("watch-ask-\(ask.id)")
      }
      // watchOS doesn't offer pull to refresh on a list, so the list has a button.
      Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }
        .accessibilityIdentifier("watch-asks-refresh")
    }
    .navigationTitle("Decisions")
  }
}

/// One ask: its question, its context shortened, one button per option; or that it's finished.
struct AskView: View {
  let screen: WatchAskScreen
  let answer: (WatchAsk, WatchOption) async -> Void
  let retry: () async -> Void
  var decisions: () -> Void = {}
  /// Story 1766: the screen shows this ask's options, and whether a tap on one may answer it now.
  var shown: (String) -> Void = { _ in }
  var acceptsTap: (String) -> Bool = { _ in true }
  /// Stories 2041–2043: *Snooze* under the options; nil hides it.
  var snooze: ((WatchAsk, WatchSnoozeChoice) async -> Void)?
  /// Taps ignored on this screen: each dims the options briefly and taps the wrist.
  @State private var refusals = 0
  @State private var dimmed = false

  var body: some View {
    List {
      if let note = screen.note {
        Text(note).font(.footnote).foregroundStyle(.yellow).accessibilityIdentifier("watch-ask-note")
      }
      if let problem = screen.problem {
        Text(problem).font(.footnote).foregroundStyle(.orange).accessibilityIdentifier("watch-ask-problem")
      }
      if let problem = screen.readProblem {
        Text(problem).font(.footnote).foregroundStyle(.orange).accessibilityIdentifier("watch-ask-read-problem")
        Button("Retry") { Task { await retry() } }.accessibilityIdentifier("watch-ask-retry")
      }
      if screen.finished {
        Text(screen.snoozed ?? "No longer open").font(.headline)
        if let recorded = screen.recorded {
          Text("Answer: \(recorded)").font(.footnote).accessibilityIdentifier("watch-ask-recorded")
        }
        Button("Decisions", action: decisions).accessibilityIdentifier("watch-ask-decisions")
      } else if let ask = screen.ask {
        VStack(alignment: .leading, spacing: 4) {
          Text(ask.title).font(.headline)
          if !ask.context.isEmpty { Text(ask.context).font(.footnote).foregroundStyle(.secondary) }
        }
        ForEach(ask.options) { option in
          Button {
            guard acceptsTap(ask.id) else {
              dimmed = true
              refusals += 1
              return
            }
            Task { await answer(ask, option) }
          } label: {
            VStack(alignment: .leading, spacing: 1) {
              Text(option.label)
              if let mark = option.mark { Text(mark).font(.caption2).foregroundStyle(.green) }
            }
          }
          .disabled(screen.sending)
          .opacity(dimmed ? 0.4 : 1)
          .accessibilityIdentifier("watch-option-\(option.key)")
        }
        if let snooze {
          SnoozeButton(disabled: screen.sending) { choice in Task { await snooze(ask, choice) } }
        }
        if ask.hasOwnAnswer {
          Text("Your own answer: on the iPhone").font(.caption2).foregroundStyle(.secondary)
        }
        if screen.sending { Text("Sending…").font(.caption2).foregroundStyle(.secondary) }
      } else if screen.loading {
        Text("Loading…").foregroundStyle(.secondary)
      }
    }
    .navigationTitle("Decision")
    // Story 1766: the moment starts when a decision's options appear, here or when a read swaps them in.
    .onChange(of: screen.ask?.id, initial: true) { _, id in
      if let id { shown(id) }
    }
    .sensoryFeedback(.impact(weight: .light), trigger: refusals)
    .task(id: refusals) {
      guard dimmed else { return }
      try? await Task.sleep(for: .milliseconds(300))
      if !Task.isCancelled { dimmed = false }
    }
  }
}

#if DEBUG
  extension WatchPreviewFixtures {
    static let ask = WatchAsk(
      id: "igor2-88g.2001", title: "Ship the watch app with the next OTA?",
      context: "Slices 1–4 are merged; the archive carries the watch app at the phone's build number.",
      options: [
        WatchOption(key: "ship", label: "Ship it", mark: "Recommended"),
        WatchOption(key: "wait", label: "Wait a day", mark: nil),
        WatchOption(key: "hold", label: "Hold", mark: "Default"),
      ], hasOwnAnswer: true, updatedAt: "v1")
  }

  #Preview("Decisions") {
    NavigationStack { AsksView(asks: [WatchPreviewFixtures.ask], loaded: true, problem: nil, refresh: {}) }
  }

  #Preview("A decision") {
    NavigationStack { AskView(screen: WatchAskScreen(ask: WatchPreviewFixtures.ask), answer: { _, _ in }, retry: {}) }
  }

  #Preview("Changed since it loaded") {
    NavigationStack {
      AskView(
        screen: WatchAskScreen(ask: WatchPreviewFixtures.ask, note: WatchAnswer.changedLine), answer: { _, _ in },
        retry: {})
    }
  }

  #Preview("Finished") {
    NavigationStack {
      AskView(screen: WatchAskScreen(finished: true, recorded: "Ship it"), answer: { _, _ in }, retry: {})
    }
  }

  #Preview("Can't be read") {
    NavigationStack {
      AskView(screen: WatchAskScreen(readProblem: "Can't reach your iPhone"), answer: { _, _ in }, retry: {})
    }
  }
#endif
