//  Stories 1751 and 2051 (bead context-grabber-3hcl): every read of the watch's Chats, whoever starts it (a refresh, a
//  read mark, a new chat that landed), goes through here. Only the latest to come back lands, and the one that lands
//  asks after a new chat waiting on the iPhone, so a reload that overtakes a refresh never leaves that chat unasked.

/// The watch's reads of Chats, one after another or overlapping.
@MainActor
public final class WatchChatsReads {
  private var latest = 0

  public init() {}

  /// One read. `fetch` asks the iPhone; `land` applies its answer and says whether it counts (false when, say, the task
  /// was cancelled); `thenAsk` asks after a waiting new chat. A read a later one overtook neither lands nor asks.
  /// Returns whether this read landed.
  @discardableResult
  public func read<Answer>(
    fetch: () async -> Answer, land: (Answer) -> Bool, thenAsk: () async -> Void
  ) async -> Bool {
    latest += 1
    let mine = latest
    let answer = await fetch()
    guard mine == latest, land(answer) else { return false }
    await thenAsk()
    return true
  }
}
