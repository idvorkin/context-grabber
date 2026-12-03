//  What Igor typed on a decision card and hasn't sent (stories 2015-2018, context-grabber-rr2y): each draft belongs to
//  one ask, so words typed for one decision can't become another's answer, and they outlive the card's view.

import Foundation

/// One ask's draft. `ask` is the decision it was typed on, for the card to check before it sends.
public struct ChatDecisionDraft: Equatable, Sendable {
  /// Nil for a card that keeps no words of its own: the board's popup.
  public let ask: String?
  public var contextOpen = false
  public var otherOpen = false
  public var otherWords = ""
  public var closeReason = ""

  public init(ask: String? = nil) { self.ask = ask }

  /// Whether these words may be sent as `ask`'s: only for the decision they were typed on (story 2017).
  public func belongs(to ask: String) -> Bool { self.ask == ask }
}

/// Every open ask's draft while the app runs.
public struct ChatDecisionDrafts: Equatable, Sendable {
  private var drafts: [String: ChatDecisionDraft] = [:]
  /// Answered or closed here: a card still on its way out can't bring its words back.
  private var finished: Set<String> = []
  /// Snoozed here: off the list for now, its words kept for when it returns.
  private var snoozed: Set<String> = []

  public init() {}

  public func draft(for ask: String) -> ChatDecisionDraft { drafts[ask] ?? ChatDecisionDraft(ask: ask) }

  /// A draft is kept under its own ask, whichever card hands it in; none for a finished ask, or with no ask.
  public mutating func keep(_ draft: ChatDecisionDraft) {
    if let ask = draft.ask, !finished.contains(ask) { drafts[ask] = draft }
  }

  /// The ask left here: its words go with it, unless it was only snoozed.
  public mutating func left(_ ask: String, snoozed isSnoozed: Bool) {
    if isSnoozed {
      snoozed.insert(ask)
    } else {
      drafts[ask] = nil
      finished.insert(ask)
    }
  }

  /// The Cockpit's open asks, read whole: one answered elsewhere keeps no words, and one open again may have new ones.
  public mutating func read(open: Set<String>) {
    finished.subtract(open)
    snoozed.subtract(open)
    drafts = drafts.filter { open.contains($0.key) || snoozed.contains($0.key) }
  }
}
