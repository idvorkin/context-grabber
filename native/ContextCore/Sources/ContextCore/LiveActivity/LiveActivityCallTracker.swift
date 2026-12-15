//  Stories 1801–1807 (bead context-grabber-pdf5): `LiveActivityCallTracker` turns the call's snapshots into what the
//  card says (calling, live, ended, failed), keeping one call through a handoff redial; `LiveActivityPlan` says who has
//  the lock screen and who the island. Apart from `LiveActivityCall` because they read the call session's snapshots
//  and the timer's card, which the widget extension doesn't link (plan 2026-12-14-extension-core-plan.md).

import Foundation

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
