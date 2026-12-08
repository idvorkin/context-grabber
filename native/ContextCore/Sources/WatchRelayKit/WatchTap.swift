//  Bead context-grabber-85wi: an answer and a snooze are each one tap on an ask, through the phone's own decision
//  rules (stories 1720, 1730–1732, 1741, 2041–2043). What the phone's rules came to is said to the watch one way for
//  both, so the two can't drift apart; only what a taken tap shows differs.

import ChatWireKit
import Foundation

/// How the phone's post to the Cockpit went: never started, never left, left with nothing certain back, settled.
public enum WatchTapPost: Sendable {
  case unused, notSent, unsettled, settled
}

public enum WatchTap {
  /// The phone's answer to a wrist tap, from what its own decision rules came to; `done` is what a taken tap says (the
  /// Cockpit's snoozed-until when it gave one). A refusal after a post that may have landed is unconfirmed; one that
  /// never left is the phone off the Cockpit, which the watch says as not sent.
  public static func reply(
    ask id: String, outcome: ChatDecisions.Outcome, post: WatchTapPost, done: (String?) -> WatchAnswer
  ) -> WatchReply {
    switch outcome {
    case .done(let until, _): return .answered(ask: id, done(until))
    case .alreadyAnswered: return .answered(ask: id, .alreadyAnswered)
    case .changed(let fresh): return .answered(ask: id, .changed(fresh.map(WatchAsk.init)))
    case .refused(let why):
      switch post {
      case .unsettled: return .answered(ask: id, .unconfirmed)
      case .notSent: return .unavailable(.phoneOffCockpit)
      case .unused, .settled: return .answered(ask: id, .refused(why))
      }
    }
  }
}
