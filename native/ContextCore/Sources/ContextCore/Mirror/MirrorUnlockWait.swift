//  Story 446 (#1671, beads context-grabber-w2l3, context-grabber-7mh6): a grab the locked phone turned away waits for
//  the unlock, and Today's 30-minute grab stays quiet while it does. The wait ends when Health answers a grab, and also
//  when a refresh with Health readable skips its grab (it would need Health's access sheet, Health can't say, or Health
//  failed for a reason other than the lock): no grab after the unlock will run by itself then, so the timer takes over
//  rather than staying quiet until a manual grab.

/// Whether a locked-out grab still waits for the unlock, and what a refresh does about it.
public struct MirrorUnlockWait: Equatable, Sendable {
  public private(set) var waiting = false

  /// What Health said when a refresh asked whether grabbing would put its access sheet up.
  public enum Asked: Equatable, Sendable {
    case noSheet, wouldAsk, cannotSay
    /// Asking failed for a reason other than the lock.
    case failed(String)
  }

  public enum Refresh: Equatable, Sendable {
    case grab
    /// Not grabbing; `status` is the session log's `health_request_status`.
    case skip(status: String)
  }

  public init() {}

  /// Today's 30-minute grab runs only while nothing waits for the unlock.
  public var timerMayGrab: Bool { !waiting }

  /// The locked phone turned a grab away.
  public mutating func lockedOut() { waiting = true }

  /// Health answered a grab: nothing waits for the unlock any more.
  public mutating func answered() { waiting = false }

  /// A refresh once Health can be read: it grabs when no sheet would show; otherwise it skips, and the wait ends.
  public mutating func refresh(_ asked: Asked) -> Refresh {
    let status: String
    switch asked {
    case .noSheet: return .grab
    case .wouldAsk: status = "should_request"
    case .cannotSay: status = "unknown"
    case .failed(let why): status = why
    }
    waiting = false
    return .skip(status: status)
  }
}
