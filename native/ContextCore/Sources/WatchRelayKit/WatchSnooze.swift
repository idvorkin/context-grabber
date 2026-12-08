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

  /// How the phone's post to the Cockpit went, as for an answer.
  public typealias Post = WatchTapPost

  /// The phone's answer to a wrist snooze (`outcome` nil: a change to this ask was already on its way); the rest is an
  /// answer's (`WatchTap.reply`), with "Snoozed until …" for a taken one.
  public static func reply(
    ask id: String, preset: ChatDecisions.Snooze, outcome: ChatDecisions.Outcome?, post: Post,
    timeZone: TimeZone = .current
  ) -> WatchReply {
    guard let outcome else { return .answered(ask: id, .refused("a change to this ask is already on its way")) }
    return WatchTap.reply(ask: id, outcome: outcome, post: post) { until in
      .snoozed(ChatDecisions.doneLine(.snooze(preset), snoozedUntil: until, timeZone: timeZone))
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
    landTap(id, routed, unconfirmed: WatchSnooze.unconfirmedLine) { answer, screen in
      guard case .snoozed(let line) = answer else { return false }
      screen.snoozed = line
      return true
    }
  }
}
