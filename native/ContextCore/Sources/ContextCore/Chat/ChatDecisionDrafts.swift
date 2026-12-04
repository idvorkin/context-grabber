//  What Igor typed on a decision card and hasn't sent (stories 2015-2018, context-grabber-rr2y): each draft belongs to
//  one ask, so words typed for one decision can't become another's answer, and they outlive the card's view.

import Foundation
import Observation

/// One ask's draft, read and written by every card of that ask. `ask` is the decision it was typed on, for the card to
/// check before it sends.
@Observable
public final class ChatDecisionDraft {
  public let ask: String
  public var otherOpen = false
  public var otherWords = ""
  public var closeReason = ""

  public init(ask: String) { self.ask = ask }

  /// Whether these words may be sent as `ask`'s: only for the decision they were typed on (story 2017).
  public func belongs(to ask: String) -> Bool { self.ask == ask }
}

/// Each ask's draft while the app runs.
public struct ChatDecisionDrafts {
  private var drafts: [String: ChatDecisionDraft] = [:]
  /// Finished here: a card still on its way out can't bring its words back.
  private var finished: Set<String> = []

  public init() {}

  /// The ask's one draft; a finished ask's is a blank that isn't kept.
  public mutating func draft(for ask: String) -> ChatDecisionDraft {
    if let draft = drafts[ask] { return draft }
    let draft = ChatDecisionDraft(ask: ask)
    if !finished.contains(ask) { drafts[ask] = draft }
    return draft
  }

  /// A verb on the ask here: its words go when that finishes it or finds it finished. A snooze clears nothing.
  public mutating func ran(_ verb: ChatDecisions.Verb, on ask: String, _ outcome: ChatDecisions.Outcome) {
    switch (outcome, verb) {
    case (.changed, _), (.refused, _), (.done, .snooze): return
    case (.alreadyAnswered, _), (.done, _):
      drafts[ask] = nil
      finished.insert(ask)
    }
  }

  /// The Cockpit's open asks: one open again may have new words. An ask missing from them keeps its words.
  public mutating func read(open: Set<String>) { finished.subtract(open) }
}

/// Story 1763: a card's buttons ignore taps for a moment after its decision appears, so a tap aimed at the card that
/// was there can't answer the one an alert or a link just put in its place.
public enum ChatDecisionTapGuard {
  /// Long enough to cover a tap already on its way, short enough not to feel dead.
  public static let window: TimeInterval = 0.6

  public static func accepts(
    shownAt: ContinuousClock.Instant, now: ContinuousClock.Instant, window: TimeInterval = window
  ) -> Bool {
    let elapsed = shownAt.duration(to: now).components
    return Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18 >= window
  }

  /// Each card place's decision and when it took that place. The same decision's card coming back (Back from its chat,
  /// a scroll, an unfold) starts no new window; a new place, or another decision in it, does (Larry, 2026-12-03).
  public struct Places {
    private var shown: [String: (ask: String, since: ContinuousClock.Instant)] = [:]

    public init() {}

    public mutating func appeared(_ ask: String, in place: String, at now: ContinuousClock.Instant) {
      if shown[place]?.ask == ask { return }
      shown[place] = (ask, now)
    }

    public func accepts(
      _ ask: String, in place: String, at now: ContinuousClock.Instant, window: TimeInterval = window
    ) -> Bool {
      let since = shown[place].flatMap { $0.ask == ask ? $0.since : nil } ?? now
      return ChatDecisionTapGuard.accepts(shownAt: since, now: now, window: window)
    }
  }

  public static func simulatorWindow(_ raw: String?) -> TimeInterval? {
    guard let raw, let seconds = TimeInterval(raw), seconds.isFinite, seconds == 0 || seconds >= window else {
      return nil
    }
    return seconds
  }
}
