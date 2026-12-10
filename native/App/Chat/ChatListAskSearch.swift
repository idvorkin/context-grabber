//  Asks in the Chat list's search (story 2055, bead context-grabber-8o9y; spec 2026-11-14-chat-decision-cards-design.md,
//  *Asks in the Chat list's search*): the *Asks* group under the chats the list's box found — its count line, the asks
//  as *Decisions*' search draws them, and a failed ask search's copyable problem in its place. Which asks and in what
//  order is `ChatListAsks`; the search itself is a `ChatAskSearchModel` placed on the list.

import BugKit
import ContextCore
import SwiftUI

struct ChatListAskGroup: View {
  @ObservedObject var chat: ChatModel
  @ObservedObject var decisions: ChatDecisionsModel
  @ObservedObject var search: ChatAskSearchModel
  /// The lowercased words now in the list's box.
  let terms: [String]
  let logger: BugLogger
  /// Opens a chat from the list, as a thread row's tap does.
  let openThread: (String) -> Void
  @Environment(\.openURL) private var openURL

  var body: some View {
    let rows = ChatListAsks.rows(search.result, searched: search.searched, terms: terms)
    if search.problem != nil || !rows.isEmpty {
      Section {
        if let problem = search.problem {
          BugProblemView(problem: problem, logger: logger)
        }
        ForEach(rows) { hit in row(hit) }
      } header: {
        // Each Text its own identifier: one on the HStack would name both.
        HStack {
          Text(ChatListAsks.title).accessibilityIdentifier("chat-asks-group")
          Spacer()
          if let result = search.result, !rows.isEmpty {
            Text(result.countLine).accessibilityIdentifier("chat-asks-count")
          }
        }
      }
    }
  }

  private func row(_ hit: ChatAskHit) -> some View {
    Button {
      let opens = ChatAskSearch.opens(hit, asks: decisions.shown, known: Set(chat.threads.map(\.key)))
      search.opened(hit, opens)
      switch opens {
      case .thread(let key): openThread(key)
      case .web(let page): openURL(page)
      }
    } label: {
      ChatAskHitRow(hit: hit, terms: terms)
    }
    .buttonStyle(.plain)
    .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
    .listRowBackground(Color.clear)
    .accessibilityIdentifier("ask-search-row-\(hit.key)")
  }
}
