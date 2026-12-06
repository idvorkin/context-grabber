//  Bead context-grabber-utv3, stories 2041–2043 (spec 2026-12-02-watch-app-design.md, *Snoozing a decision*): the
//  phone's side of a wrist snooze. It goes through the phone's own snooze (`ChatDecisionsModel.run`, from "watch"),
//  the same `/snooze` and presets as the Inbox's menu; never queued. What it came to is `WatchSnooze.reply`'s.

#if os(iOS) && !targetEnvironment(macCatalyst)

  import ContextCore
  import Foundation
  import WatchRelayKit

  extension WatchBridge {
    func snooze(_ id: String, preset key: String, by deadline: ContinuousClock.Instant) async -> Answer {
      guard let preset = ChatDecisions.Snooze(rawValue: key) else {
        return Answer(reply: .answered(ask: id, .refused("that snooze isn't offered")), failure: "unknown_preset")
      }
      // Phone offline: not sent, as for an answer.
      if let unread = await readAsks(by: deadline) {
        guard case .failed(let why) = unread.reply else { return unread }
        return Answer(reply: .answered(ask: id, .refused("\(why) — not sent")), failure: unread.failure)
      }
      let decisions = chat.decisions
      guard let ask = decisions.asks.first(where: { $0.id == id }) else {
        return Answer(reply: .answered(ask: id, .alreadyAnswered))
      }
      let post = WatchAnswerPost(deadline: deadline)
      let outcome = await decisions.run(.snooze(preset), on: ask, from: "watch", transport: { try await post.send($0) })
      let sent: WatchSnooze.Post =
        switch post.state {
        case .unused: .unused
        case .notSent: .notSent
        case .unsettled: .unsettled
        case .settled: .settled
        }
      return Answer(reply: WatchSnooze.reply(ask: id, preset: preset, outcome: outcome, post: sent))
    }
  }

#endif
