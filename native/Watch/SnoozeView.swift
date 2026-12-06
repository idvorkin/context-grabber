//  Bead context-grabber-utv3, stories 2041–2043 (spec 2026-12-02-watch-app-design.md, *Snoozing a decision*): *Snooze*
//  under a decision's options, and the phone's three snoozes it opens. Two taps; the snooze itself is PhoneLink's.

import SwiftUI
import WatchRelayKit

/// *Snooze* under an ask's options: opens the three choices; one tap there snoozes.
struct SnoozeButton: View {
  let disabled: Bool
  let snooze: (WatchSnoozeChoice) -> Void
  @State private var choosing = false

  var body: some View {
    Button("Snooze", systemImage: "moon.zzz") { choosing = true }
      .disabled(disabled)
      .accessibilityIdentifier("watch-ask-snooze")
      .sheet(isPresented: $choosing) {
        SnoozeChoices { choice in
          choosing = false
          snooze(choice)
        }
      }
  }
}

/// The phone's snoozes, in its order and its words.
struct SnoozeChoices: View {
  let choose: (WatchSnoozeChoice) -> Void

  var body: some View {
    List {
      ForEach(WatchSnooze.choices) { choice in
        Button(choice.label) { choose(choice) }
          .accessibilityIdentifier("watch-snooze-\(choice.key)")
      }
    }
    .navigationTitle("Snooze until")
  }
}

extension PhoneLink {
  /// One snooze, as one tap answers: through the phone's own snooze, never queued (stories 2041–2043). A snooze that
  /// may have gone is read again, never resent.
  func snooze(_ ask: WatchAsk, until choice: WatchSnoozeChoice) async {
    guard decisions.startAnswer(ask.id) else { return }
    let routed = await send(.snooze(ask: ask.id, preset: choice.key))
    if decisions.landSnooze(ask.id, routed) { await loadAsk(ask.id) }
    await loadAsks()
  }
}

#if DEBUG
  /// Launch hook `GRABBER_WATCH_SNOOZE=ask|choose|snoozed|away|unconfirmed`: one state of a wrist snooze from
  /// fixtures, for a simulator screenshot. The watch simulator has no paired iPhone (bead context-grabber-16dt), and
  /// the command line can't tap it, so each state opens directly.
  struct SnoozeCheck: View {
    let hook: String

    var body: some View {
      NavigationStack {
        switch hook {
        case "choose":
          SnoozeChoices { _ in }
        default:
          AskView(screen: screen, answer: { _, _ in }, retry: {}, snooze: { _, _ in })
        }
      }
    }

    private var screen: WatchAskScreen {
      let ask = WatchPreviewFixtures.ask
      switch hook {
      case "snoozed":
        var screen = WatchAskScreen(finished: true)
        screen.snoozed = "Snoozed until Mon 9:00 AM"
        return screen
      case "away":
        return WatchAskScreen(ask: ask, problem: "Can't reach your iPhone — not sent")
      case "unconfirmed":
        return WatchAskScreen(ask: ask, note: WatchSnooze.unconfirmedLine)
      default:
        // Short, so *Snooze* is on the first screen: the command line can't scroll the simulator.
        return WatchAskScreen(
          ask: WatchAsk(
            id: ask.id, title: "Ship with the next OTA?", context: "",
            options: [WatchOption(key: "ship", label: "Ship it", mark: "Recommended")], updatedAt: "v1"))
      }
    }
  }

  #Preview("Snooze choices") {
    NavigationStack { SnoozeChoices { _ in } }
  }

  #Preview("Snoozed") {
    SnoozeCheck(hook: "snoozed")
  }
#endif
