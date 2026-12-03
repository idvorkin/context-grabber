//  Bead context-grabber-zzri: the chat list's ETag and the rows it names, kept in the order the reads began. The list on
//  screen, the background check and the watch all read through here, and a late answer never replaces a newer one's.

import Foundation

public struct ChatListCache: Equatable, Sendable {
  /// One read: what it asked with, so a 304 is answered from the rows its own ETag named.
  public struct Ticket: Equatable, Sendable {
    fileprivate let number: Int
    public let poll: ChatListPoll
    fileprivate let rows: [ChatSummary]?
  }

  public struct Answer: Equatable, Sendable {
    /// What this read found.
    public let rows: [ChatSummary]
    /// The rows of the newest read that got through: this one's, unless a read begun after it got through first.
    public let newest: [ChatSummary]
  }

  private var poll = ChatListPoll()
  private var rows: [ChatSummary]?
  /// The read `rows` came from.
  private var rowsFrom = 0
  private var order = ChatReadOrder()

  public init() {}

  public mutating func start() -> Ticket { Ticket(number: order.start(), poll: poll, rows: rows) }

  /// One answer, `decoded` being a 200's rows; nil when the list could not be read. A failure drops the ETag so the next
  /// read is a whole one, unless a newer read has answered.
  public mutating func answered(_ ticket: Ticket, status: Int, etag: String?, decoded: [ChatSummary]?) -> Answer? {
    let inOrder = order.mayShow(ticket.number)
    let found = status == 304 ? (ticket.poll.etag == nil ? nil : ticket.rows) : (status == 200 ? decoded : nil)
    guard let found else {
      if inOrder { poll.answered(status: 0, etag: nil) }
      return nil
    }
    if inOrder {
      poll.answered(status: 200, etag: etag ?? (status == 304 ? ticket.poll.etag : nil))
    }
    if ticket.number > rowsFrom {
      rows = found
      rowsFrom = ticket.number
    }
    return Answer(rows: found, newest: rowsFrom > ticket.number ? rows ?? found : found)
  }
}
