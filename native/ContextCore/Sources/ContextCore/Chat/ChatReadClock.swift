//  Bead context-grabber-sv12, stories 1791–1793 (chat spec, *How old a list is*): the order of a list's full reads, and
//  when the one it shows began. A change made here keeps that time, so an old list never looks newly read.

import Foundation

public struct ChatReadClock: Equatable, Sendable {
  public struct Ticket: Equatable, Sendable {
    fileprivate let number: Int
    public let startedAt: Date
  }

  private var order = ChatReadOrder()
  /// Tickets up to here read the list as it was before a change made here.
  private var overtaken = 0
  private var shown: Ticket?
  /// When the read that is shown began; nil before any.
  public var readAt: Date? { shown?.startedAt }

  public init() {}

  public mutating func start(at now: Date = Date()) -> Ticket {
    Ticket(number: order.start(), startedAt: now)
  }

  /// Whether this read may show its answer or its problem: as `ChatReadOrder.mayShow`, and no change made here since
  /// it began.
  public mutating func mayShow(_ ticket: Ticket) -> Bool {
    ticket.number > overtaken && order.mayShow(ticket.number)
  }

  /// Whether a read that began after this one, and after the last change made here, is what shows now.
  public func hasNewer(than ticket: Ticket) -> Bool {
    guard let shown else { return false }
    return shown.number > max(ticket.number, overtaken)
  }

  /// This read's list is what shows now.
  public mutating func landed(_ ticket: Ticket) { shown = ticket }

  /// What a full read that finished comes to.
  public enum Outcome: Equatable, Sendable {
    /// Its list is what shows now.
    case lands
    /// A newer read's list shows: whoever asked gets that one.
    case useShown
    /// Overtaken by a newer read that failed.
    case nothing
  }

  /// A read that got its list: lands it unless a newer read came first.
  public mutating func finish(_ ticket: Ticket) -> Outcome {
    guard mayShow(ticket) else { return hasNewer(than: ticket) ? .useShown : .nothing }
    landed(ticket)
    return .lands
  }

  /// A read that failed for a reason other than being stopped. Only a failure the phone's list shows outranks older
  /// reads; one only the watch or the background check heard leaves an older success free to land, since that is still
  /// the newest list anyone has (story 2001). True when the failure may show.
  @discardableResult
  public mutating func failed(_ ticket: Ticket, shown: Bool) -> Bool { shown ? mayShow(ticket) : false }

  /// A change made here that a read already on its way can't have seen. The time stays.
  public mutating func changed() { overtaken = order.started }

  /// The list is no longer a reading: offline, or no address.
  public mutating func forget() { shown = nil }

  /// The list with this chat marked seen here. The time, and a read already on its way, stay.
  public func seen(_ key: String, in rows: [ChatSummary]) -> [ChatSummary] {
    rows.map { $0.key == key ? $0.read() : $0 }
  }
}
