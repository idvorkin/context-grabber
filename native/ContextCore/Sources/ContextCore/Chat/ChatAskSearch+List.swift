//  Asks in the Chat list's search (story 2055, bead context-grabber-8o9y; spec 2026-11-14-chat-decision-cards-design.md,
//  *Asks in the Chat list's search*): the list's box also searches the asks, open and answered, and shows them as an
//  *Asks* group under the chats. Which asks the group shows, in what order, and when the list says *No chats match.*

import Foundation

public enum ChatListAsks {
  /// The group's heading.
  public static let title = "Asks"

  /// The group's rows for the words now in the box: none until the search for exactly these words has answered (asks
  /// found for earlier words never sit under the new words' chats); then the open asks in the Cockpit's order, then the
  /// answered and closed ones in its order (newest first).
  public static func rows(_ result: ChatAskSearchResult?, searched: [String], terms: [String]) -> [ChatAskHit] {
    guard let result, !terms.isEmpty, searched == terms else { return [] }
    return result.threads.filter(\.open) + result.threads.filter { !$0.open }
  }

  /// *No chats match.* only when neither a chat nor an ask matches and neither search is still on its way; a failed ask
  /// search counts as no asks, since its problem shows in the group's place.
  public static func emptyLine(chats: Int, asks: Int, chatsSearching: Bool, asksSearching: Bool) -> String? {
    guard chats == 0, asks == 0, !chatsSearching, !asksSearching else { return nil }
    return ChatThreadSearch.noMatch
  }
}
