//  Stories 1801–1807 (bead context-grabber-pdf5): the call on the app's one Live Activity. `LiveActivityCallTracker`
//  turns the call's snapshots into what the card says (calling, live, ended, failed), keeping one call through a
//  handoff redial; `LiveActivityPlan` says who has the lock screen and who the island when a timer or breathing has
//  the card too; `LiveActivityCall.hangUp` ends the call going now from the card's Hang up, and only that call.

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

/// Follows the call from its snapshots. `newID` makes the id of a call Igor places.
public struct LiveActivityCallTracker: Sendable {
  public private(set) var call: LiveActivityCall?
  /// The last snapshot ended in a handoff: the next connecting is the same call dialling again.
  private var redialing = false
  private let name: String

  public init(name: String = "Larry") { self.name = name }

  /// The call as the card should show it after this snapshot; nil with no call at all. `now`: the wall clock.
  @discardableResult
  public mutating func update(_ snap: CallSnapshot, now: Double, newID: () -> String) -> LiveActivityCall? {
    switch snap.state {
    case .idle:
      call = nil
      redialing = false
    case .connecting:
      if redialing, var same = call {
        same.muted = snap.muted
        call = same  // a handoff redial: the same call, its timer still counting from the first connect
      } else if call?.going != true {
        call = LiveActivityCall(id: newID(), name: name, phase: .calling, muted: snap.muted)
      }
      redialing = false
    case .live:
      var current = call ?? LiveActivityCall(id: newID(), name: name, phase: .calling)
      if case .live = current.phase {} else { current.phase = .live(since: now) }
      current.muted = snap.muted
      current.endedAt = nil
      call = current
      redialing = false
    case .ended:
      guard var current = call, current.going else { break }  // already said, or no card was ever made
      if snap.redialing {
        redialing = true
        break
      }
      switch current.phase {
      case .live(let since): current.phase = .ended(seconds: Int((now - since).rounded(.down)))
      case .calling: current.phase = snap.endedReason == CallProtocol.stopped ? .cancelled : .failed
      case .ended, .failed, .cancelled: break
      }
      current.endedAt = now
      call = current
      redialing = false
    }
    return call
  }

  /// Once an ending has been shown for `LiveActivityCall.shownFor` seconds, the call no longer has a part on the card.
  public func showing(now: Double) -> LiveActivityCall? {
    guard let call else { return nil }
    if case .cancelled = call.phase { return nil }
    if let endedAt = call.endedAt, now - endedAt >= LiveActivityCall.shownFor { return nil }
    return call
  }
}

/// Who draws the lock screen and who the island, when a timer or breathing (`screen`) and a call may both be up.
public struct LiveActivityPlan: Equatable, Sendable {
  public enum Part: Equatable, Sendable { case screen, call }
  public var lock: Part
  public var island: Part

  public init(lock: Part, island: Part) {
    self.lock = lock
    self.island = island
  }

  /// nil: no card. A counting Gym Timer keeps the lock screen and the call has the island; the call's ending then
  /// simply leaves the timer. Anything else (breathing, a paused or finished timer, nothing) gives the card to the
  /// call while it lasts.
  public static func plan(screen: LiveActivityContent?, call: LiveActivityCall?) -> LiveActivityPlan? {
    let call = call.flatMap { c -> LiveActivityCall? in
      if case .cancelled = c.phase { return nil }
      return c
    }
    guard let call else { return screen.map { _ in LiveActivityPlan(lock: .screen, island: .screen) } }
    if let screen, screen.kind == .gymTimer, !screen.paused, !screen.finished {
      return call.going
        ? LiveActivityPlan(lock: .screen, island: .call) : LiveActivityPlan(lock: .screen, island: .screen)
    }
    return LiveActivityPlan(lock: .call, island: .call)
  }
}
