//  Story 1814 (bead context-grabber-6rkw): one call's start through the iPhone's call screen (CallKit), from the ask to
//  the audio being handed over. A call never waits on CallKit: refused, reset, or not answered in time, it goes on as an
//  ordinary call; an answer that comes after that is turned down so the iPhone never shows a call nobody is on.

import Foundation

public struct CallKitStart: Sendable {
  /// How long the iPhone has to accept the start, and then to hand over the audio, in ms.
  public static let answerMs = 3_000.0
  public static let activateMs = 3_000.0

  public enum Step: Equatable, Sendable {
    case idle
    /// Asked, at `at` (elapsed ms), not yet accepted.
    case asked(id: UUID, at: Double)
    /// Accepted: waiting for the iPhone to hand over the call's audio.
    case accepted(id: UUID, at: Double)
    /// The audio is the call's: the call has started.
    case started(id: UUID)
  }

  /// What the app does next.
  public enum Do: Equatable, Sendable {
    case nothing
    /// The iPhone handed over the audio: start the call now.
    case startCall
    /// Go on as an ordinary call, and say why; `endCallKit` when the iPhone already shows the call.
    case startOrdinary(why: String, endCallKit: Bool)
    /// An answer for a start that's gone: turn it down.
    case turnDown
  }

  public private(set) var step: Step = .idle

  public init() {}

  public var pending: Bool {
    switch step {
    case .asked, .accepted: return true
    case .idle, .started: return false
    }
  }

  /// The call this start is for, while it's pending or started.
  public var id: UUID? {
    switch step {
    case .idle: return nil
    case .asked(let id, _), .accepted(let id, _), .started(let id): return id
    }
  }

  /// A new ask. False while one is pending: a second tap does nothing.
  public mutating func ask(_ id: UUID, now: Double) -> Bool {
    guard !pending else { return false }
    step = .asked(id: id, at: now)
    return true
  }

  /// The iPhone accepted `id`'s start.
  public mutating func accepted(_ id: UUID, now: Double) -> Do {
    guard case .asked(let asked, _) = step, asked == id else { return .turnDown }
    step = .accepted(id: id, at: now)
    return .nothing
  }

  /// The iPhone handed over the audio for `id`.
  public mutating func activated(_ id: UUID) -> Do {
    guard case .accepted(let accepted, _) = step, accepted == id else { return .nothing }
    step = .started(id: id)
    return .startCall
  }

  /// The iPhone refused `id`'s start.
  public mutating func refused(_ id: UUID, why: String) -> Do {
    guard case .asked(let asked, _) = step, asked == id else { return .nothing }
    step = .idle
    return .startOrdinary(why: why, endCallKit: false)
  }

  /// CallKit reset: a pending start goes on as an ordinary call.
  public mutating func reset() -> Do {
    let wasAccepted: Bool
    switch step {
    case .asked: wasAccepted = false
    case .accepted: wasAccepted = true
    case .idle, .started: return .nothing
    }
    step = .idle
    return .startOrdinary(why: "the iPhone's call screen reset", endCallKit: wasAccepted)
  }

  /// Time passing: a start not accepted, or accepted with no audio handed over, in time goes on as ordinary.
  public mutating func tick(now: Double) -> Do {
    switch step {
    case .asked(_, let at) where now - at >= Self.answerMs:
      step = .idle
      return .startOrdinary(why: "no answer from the iPhone's call screen in 3 s", endCallKit: false)
    case .accepted(_, let at) where now - at >= Self.activateMs:
      step = .idle
      return .startOrdinary(why: "the iPhone's call screen didn't hand over the audio in 3 s", endCallKit: true)
    default:
      return .nothing
    }
  }

  /// The call is over, or went on as an ordinary call: nothing pending.
  public mutating func clear() { step = .idle }
}
