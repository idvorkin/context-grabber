//  Stories 1801–1807 (bead context-grabber-pdf5): the call on the app's one Live Activity. What the card says of
//  the call (its tracker and the plan of who draws what are in LiveActivityCallTracker.swift, beside the engines they
//  read); `LiveActivityCall.hangUp` ends the call going now from the card's Hang up, and only that call.

import Foundation

public struct LiveActivityCall: Equatable, Sendable {
  public enum Phase: Equatable, Sendable {
    /// From the tap on Call until the bridge answers.
    case calling
    /// `since`: the wall clock (seconds) when it first connected; a redial keeps it.
    case live(since: Double)
    /// It ended after it connected, `seconds` long: *Call ended · 12:34* for a few seconds.
    case ended(seconds: Int)
    /// It never connected: refused, never answered, or lost before the answer. *Call failed* for a few seconds.
    case failed
    /// Igor cancelled it before the bridge answered: no card of its own, nothing to say.
    case cancelled
  }

  /// This call, as Igor sees it: one id from the tap on Call to its end, through any redial.
  public var id: String
  /// Who is on the other end, as the call screen says it.
  public var name: String
  public var phase: Phase
  public var muted: Bool
  /// When the ending (ended or failed) was first seen, on the wall clock: the card says so for `shownFor` seconds.
  public var endedAt: Double?

  /// How long *Call ended* and *Call failed* stay up.
  public static let shownFor: Double = 4

  public init(id: String, name: String, phase: Phase, muted: Bool = false, endedAt: Double? = nil) {
    self.id = id
    self.name = name
    self.phase = phase
    self.muted = muted
    self.endedAt = endedAt
  }

  /// Still going, as far as the card is concerned: Hang up may act on it.
  public var going: Bool {
    switch phase {
    case .calling, .live: return true
    case .ended, .failed, .cancelled: return false
    }
  }

  /// The card's words. `title` is the big line; `detail` the line under it (empty when there is none).
  public var title: String {
    switch phase {
    case .calling: return "Calling \(name)…"
    case .live: return name
    case .ended: return "Call ended"
    case .failed: return "Call failed"
    case .cancelled: return ""
    }
  }

  public var detail: String {
    switch phase {
    case .live: return muted ? "Muted" : ""
    case .ended(let seconds): return Self.clock(seconds)
    case .calling, .failed, .cancelled: return ""
    }
  }

  /// What must be pushed again: a phase change or a mute, never once a second (the timer runs on the phone).
  public var key: String {
    switch phase {
    case .calling: return "\(id)|calling"
    case .live: return "\(id)|live|\(muted ? "muted" : "open")"
    case .ended(let seconds): return "\(id)|ended|\(seconds)"
    case .failed: return "\(id)|failed"
    case .cancelled: return "\(id)|cancelled"
    }
  }

  public static func clock(_ seconds: Int) -> String {
    let s = max(0, seconds)
    return s >= 3600
      ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
  }

  /// Hang up on the card: `stop` (the call's own, and nothing else) runs once, only for the call the card was made
  /// for and only while it is going. A card left over from an ended call, or tapped as a later call runs, does
  /// nothing. Returns whether it acted.
  @discardableResult
  public static func hangUp(card: String?, current: LiveActivityCall?, stop: () -> Void) -> Bool {
    guard let card, let current, current.id == card, current.going else { return false }
    stop()
    return true
  }
}
