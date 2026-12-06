//  Bead context-grabber-utv3, stories 2041–2043 (spec 2026-12-02-watch-app-design.md, *Snoozing a decision*): a
//  decision put off from the wrist with the phone's own three snoozes, through the phone's own snooze. Never queued:
//  out of reach it says "not sent", and a snooze that may have gone is read again, never sent twice.

import ChatWireKit
import Foundation

/// One snooze the wrist offers: the Cockpit's preset and the phone's words for it.
public struct WatchSnoozeChoice: Codable, Equatable, Hashable, Sendable, Identifiable {
  public let key: String
  public let label: String
  public var id: String { key }

  public init(key: String, label: String) {
    self.key = key
    self.label = label
  }
}

public enum WatchSnooze {
  /// The phone's snoozes, in its order and with its words (*Later today*, *Tomorrow morning*, *Next week*).
  public static let choices = ChatDecisions.Snooze.allCases.map { WatchSnoozeChoice(key: $0.rawValue, label: $0.label) }

  public static let unconfirmedLine = "Couldn't confirm your snooze"

  /// How the phone's post to the Cockpit went: never started, never left, left with nothing certain back, settled.
  public enum Post: Sendable {
    case unused, notSent, unsettled, settled
  }

  /// The phone's answer to a wrist snooze, from what its own decision rules came to (`outcome` nil: a change to this
  /// ask was already on its way). A refusal after a post that may have landed is unconfirmed; one that never left is
  /// the phone off the Cockpit, which the watch says as not sent.
  public static func reply(
    ask id: String, preset: ChatDecisions.Snooze, outcome: ChatDecisions.Outcome?, post: Post,
    timeZone: TimeZone = .current
  ) -> WatchReply {
    guard let outcome else { return .answered(ask: id, .refused("a change to this ask is already on its way")) }
    switch outcome {
    case .done(let until, _):
      return .answered(
        ask: id, .snoozed(ChatDecisions.doneLine(.snooze(preset), snoozedUntil: until, timeZone: timeZone)))
    case .alreadyAnswered:
      return .answered(ask: id, .alreadyAnswered)
    case .changed(let fresh):
      return .answered(ask: id, .changed(fresh.map(WatchAsk.init)))
    case .refused(let why):
      switch post {
      case .unsettled: return .answered(ask: id, .unconfirmed)
      case .notSent: return .unavailable(.phoneOffCockpit)
      case .unused, .settled: return .answered(ask: id, .refused(why))
      }
    }
  }
}

extension WatchRequest {
  /// The ask a tap acts on (an answer or a snooze): sent once, never again by itself, and read again when nothing
  /// certain came back. Nil for a read or a reply.
  public var tappedAsk: String? {
    switch self {
    case .answer(let ask, _, _), .snooze(let ask, _): ask
    default: nil
    }
  }
}

extension WatchAskBook {
  /// What a snooze came to, on the ask's screen and the list; true when the ask has to be read again (a snooze that
  /// may have gone, or a changed ask that came back without itself). Begin it with `startAnswer`: one tap at a time.
  public mutating func landSnooze(_ id: String, _ routed: WatchRouted) -> Bool {
    reads[id, default: 0] += 1
    listRead += 1
    var screen = screen(id)
    screen.sending = false
    screen.loading = false
    var again = false
    switch routed.reply {
    case .answered(_, .snoozed(let line)):
      screen.snoozed = line
      finish(id, &screen)
    case .answered(_, .alreadyAnswered):
      screen.note = WatchAnswer.alreadyAnsweredLine
      finish(id, &screen)
    case .answered(_, .changed(let fresh)):
      screen.note = WatchAnswer.changedLine
      if let fresh {
        screen.ask = fresh
        screen.finished = false
        if let at = asks.firstIndex(where: { $0.id == id }) { asks[at] = fresh }
      } else {
        again = true
      }
    case .answered(_, .refused(let why)), .failed(let why):
      screen.problem = why
    case .unavailable(.noReply):
      screen.note = WatchSnooze.unconfirmedLine
      again = true
    case .unavailable:
      screen.problem = (routed.line ?? "Can't reach your iPhone") + " — not sent"
    default:
      screen.note = WatchSnooze.unconfirmedLine
      again = true
    }
    screens[id] = screen
    return again
  }
}
