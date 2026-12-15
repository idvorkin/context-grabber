// Chat's screens as state (bead context-grabber-ght3; stories 577–579, 1714, 1784; #536, #1365, #1578): the rules the
// chat model used to hold, so the + and the links are settled here in milliseconds. The oracle is the chat spec's
// "A new chat" and "Links into Chat", and the UI tests that drove them (ChatNewChatAgainUITests, LinksDirectUITests).

import ContextCore
import XCTest

final class ChatScreensTests: XCTestCase {
  func testThePlusFromTheListPushesANewChat() {
    var screens = ChatScreens()
    let tap = screens.openNewChat(direct: false, root: false)
    XCTAssertEqual(tap.tap, 1)
    XCTAssertFalse(tap.wasOpen)
    XCTAssertFalse(tap.reopens)
    XCTAssertTrue(screens.newChatOpen)
    XCTAssertFalse(screens.listInFront(listOnScreen: true))
  }

  func testThePlusWithANewChatPushedTakesItDownAndPutsItBack() {
    // #1365: a flag left up by a new chat that left the screen would open nothing; it goes down, then comes back.
    var screens = ChatScreens()
    _ = screens.openNewChat(direct: false, root: false)
    let again = screens.openNewChat(direct: false, root: false)
    XCTAssertEqual(again.tap, 2)
    XCTAssertTrue(again.wasOpen)
    XCTAssertTrue(again.reopens)
    XCTAssertFalse(screens.newChatOpen)
    screens.reopenNewChat()
    XCTAssertTrue(screens.newChatOpen)
  }

  func testADirectLinkKeepsANewChatNothingWasSentFrom() {
    // Story 577: *Start a chat* while one is being written keeps it (and its words).
    var screens = ChatScreens()
    _ = screens.openNewChat(direct: true, root: false)
    let id = screens.newChatID
    let again = screens.openNewChat(direct: true, root: false)
    XCTAssertFalse(again.reopens)
    XCTAssertTrue(screens.newChatOpen)
    XCTAssertEqual(screens.newChatID, id)
  }

  func testADirectLinkAfterTheFirstMessageWentReplacesTheNewChatInPlace() {
    // #1578: the last new chat was sent: a fresh, empty one in its place, in one hop.
    var screens = ChatScreens()
    _ = screens.openNewChat(direct: true, root: false)
    let id = screens.newChatID
    screens.sentFromNewChat()
    _ = screens.openNewChat(direct: true, root: false)
    XCTAssertTrue(screens.newChatOpen)
    XCTAssertEqual(screens.newChatID, id + 1)
    // The fresh one has sent nothing: the next link keeps it.
    _ = screens.openNewChat(direct: true, root: false)
    XCTAssertEqual(screens.newChatID, id + 1)
  }

  func testTheHomePlusMakesTheNewChatChatsFirstScreen() {
    // Story 579: no list under it, so Back is home.
    var screens = ChatScreens()
    screens.newChatOpen = true
    let tap = screens.openNewChat(direct: false, root: true)
    XCTAssertFalse(tap.wasOpen, "a root tap asks whether the root new chat was up, not the pushed one")
    XCTAssertTrue(screens.newChatAtRoot)
    XCTAssertFalse(screens.newChatOpen)
    XCTAssertTrue(screens.newChatFlagged)
    screens.sentFromNewChat()
    _ = screens.openNewChat(direct: false, root: true)
    XCTAssertEqual(screens.newChatID, 1, "a root new chat that sent is replaced in place")
    screens.leaveNewChatRoot()
    XCTAssertFalse(screens.newChatAtRoot)
    XCTAssertFalse(screens.newChatFlagged)
  }

  func testOnlyTheLatestPlusThatNeverShowedIsReported() {
    // #1365: a + whose new chat never came on screen is logged with its state; an older tap never is.
    var screens = ChatScreens()
    let first = screens.openNewChat(direct: false, root: false)
    let second = screens.openNewChat(direct: false, root: false)
    XCTAssertFalse(screens.newChatNotShown(tap: first.tap))
    XCTAssertTrue(screens.newChatNotShown(tap: second.tap))
    screens.newChatShown()
    XCTAssertFalse(screens.newChatNotShown(tap: second.tap))
  }

  func testShowListClearsEveryScreenPushedOverIt() {
    var screens = ChatScreens()
    _ = screens.openNewChat(direct: false, root: true)
    screens.linkThread = "t1"
    screens.linkAsk = "a1"
    screens.linkDecisions = true
    screens.earlierSharesOpen = true
    screens.decisionsChat = ChatOpened(key: "t2", title: "Two")
    screens.askChat = ChatOpened(key: "t3", title: "Three")
    screens.askDecisions = true
    screens.showList()
    var expected = ChatScreens()
    _ = expected.openNewChat(direct: false, root: true)
    expected.leaveNewChatRoot()
    expected.newChatOpen = false
    XCTAssertEqual(screens, expected)
    XCTAssertTrue(screens.listInFront(listOnScreen: true))
    XCTAssertFalse(screens.listInFront(listOnScreen: false))
  }

  func testAnAskOpensWithNothingTheLastCardPushedUnderIt() {
    // Story 1714 / ght3: a new card never opens under the last one's chat or its Decisions.
    var screens = ChatScreens()
    screens.linkDecisions = true
    screens.askChat = ChatOpened(key: "t3", title: "Three")
    screens.askDecisions = true
    screens.decisionsChat = ChatOpened(key: "t2", title: "Two")
    screens.openAsk("a2")
    XCTAssertEqual(screens.linkAsk, "a2")
    XCTAssertFalse(screens.linkDecisions)
    XCTAssertNil(screens.askChat)
    XCTAssertNil(screens.decisionsChat)
    XCTAssertFalse(screens.askDecisions)
  }

  func testDecisionsOpensInPlaceOfAnAsk() {
    // Story 1784.
    var screens = ChatScreens()
    screens.openAsk("a1")
    screens.askChat = ChatOpened(key: "t3", title: "Three")
    screens.openDecisions()
    XCTAssertNil(screens.linkAsk)
    XCTAssertNil(screens.askChat)
    XCTAssertTrue(screens.linkDecisions)
  }

  func testAThreadOpenInChatAndOneOverABoard() {
    var screens = ChatScreens()
    screens.threadOpened("t1", screen: "s1", inChat: true)
    XCTAssertEqual(screens.openThread, "t1")
    XCTAssertTrue(screens.showsInChat("t1"))
    // A thread slid in over a board is open, but not Chat's own.
    screens.threadOpened("t2", screen: "s2", inChat: false)
    XCTAssertEqual(screens.openThread, "t2")
    XCTAssertFalse(screens.showsInChat("t2"))
    XCTAssertTrue(screens.showsInChat("t1"))
  }

  func testAReplacedThreadScreenLeavingLateClosesNothing() {
    // A thread's new screen appears before the old one says it left: the old one's leaving stops no poll.
    var screens = ChatScreens()
    screens.threadOpened("t1", screen: "s1", inChat: true)
    screens.threadOpened("t2", screen: "s2", inChat: true)
    XCTAssertFalse(screens.threadClosed(screen: "s1"))
    XCTAssertEqual(screens.openThread, "t2")
    XCTAssertTrue(screens.showsInChat("t2"))
    XCTAssertTrue(screens.threadClosed(screen: "s2"))
    XCTAssertNil(screens.openThread)
    XCTAssertFalse(screens.showsInChat("t2"))
  }
}
