//  Story 2055 (bead context-grabber-8o9y): asks in the Chat list's search — which asks the *Asks* group shows for the
//  words in the box, open before answered in the Cockpit's order, and when the list says *No chats match.*

import XCTest

@testable import ContextCore

final class ChatListAsksTests: XCTestCase {
  private func hit(_ key: String, open: Bool) -> ChatAskHit { ChatAskHit(key: key, title: key, open: open) }

  private func result(_ hits: [ChatAskHit]) -> ChatAskSearchResult {
    ChatAskSearchResult(
      q: "downtown agency", terms: ["downtown", "agency"], open: hits.filter(\.open).count,
      answered: hits.filter { !$0.open }.count, all: true, threads: hits)
  }

  func testOpenAsksComeFirstInTheCockpitsOrderThenTheAnsweredInTheirs() {
    let found = result([
      hit("a1", open: false), hit("o1", open: true), hit("a2", open: false), hit("o2", open: true),
    ])
    let rows = ChatListAsks.rows(found, searched: ["downtown", "agency"], terms: ["downtown", "agency"])
    XCTAssertEqual(rows.map(\.key), ["o1", "o2", "a1", "a2"])
  }

  func testAnAnsweredAskShowsWithNoneOpen() {
    let rows = ChatListAsks.rows(
      result([hit("igor2-88g.882", open: false)]), searched: ["passport"], terms: ["passport"])
    XCTAssertEqual(rows.map(\.key), ["igor2-88g.882"])
  }

  func testAsksFoundForEarlierWordsNeverShowUnderTheNewWords() {
    let found = result([hit("o1", open: true)])
    XCTAssertEqual(ChatListAsks.rows(found, searched: ["lunch"], terms: ["lunch", "friday"]), [])
    XCTAssertEqual(ChatListAsks.rows(found, searched: ["lunch"], terms: ["lunc"]), [])
    XCTAssertEqual(ChatListAsks.rows(found, searched: ["lunch"], terms: ["lunch"]).map(\.key), ["o1"])
  }

  func testNoResultOrAnEmptyBoxShowsNoGroup() {
    XCTAssertEqual(ChatListAsks.rows(nil, searched: ["x"], terms: ["x"]), [])
    XCTAssertEqual(ChatListAsks.rows(result([hit("o1", open: true)]), searched: [], terms: []), [])
    XCTAssertEqual(ChatListAsks.rows(result([]), searched: ["x"], terms: ["x"]), [])
  }

  func testNoChatsMatchOnlyWhenNeitherMatchesAndBothHaveAnswered() {
    XCTAssertEqual(
      ChatListAsks.emptyLine(chats: 0, asks: 0, chatsSearching: false, asksSearching: false), "No chats match.")
    XCTAssertNil(ChatListAsks.emptyLine(chats: 0, asks: 1, chatsSearching: false, asksSearching: false))
    XCTAssertNil(ChatListAsks.emptyLine(chats: 1, asks: 0, chatsSearching: false, asksSearching: false))
    XCTAssertNil(ChatListAsks.emptyLine(chats: 0, asks: 0, chatsSearching: true, asksSearching: false))
    XCTAssertNil(ChatListAsks.emptyLine(chats: 0, asks: 0, chatsSearching: false, asksSearching: true))
  }
}
