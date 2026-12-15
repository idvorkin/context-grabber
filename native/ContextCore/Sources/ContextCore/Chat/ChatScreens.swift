//  Chat's screens as state (bead context-grabber-ght3; stories 577–579, 1714, 1784; #536, #1365, #1578): what Chat
//  pushes over its list, which thread is open and on which screen, and the new chat's life from its + to its first
//  message. The app's model holds one and carries out what it answers: the no-animation update, the wait for a cover
//  to settle, the log.

import Foundation

/// A chat one of Chat's screens opened, with the title it opened under (bead context-grabber-ght3).
public struct ChatOpened: Equatable, Sendable {
  public let key: String
  public let title: String

  public init(key: String, title: String) {
    self.key = key
    self.title = title
  }
}

public struct ChatScreens: Equatable, Sendable {
  /// A thread a link asked for (a notification's tap): pushed over the list when it opens.
  public var linkThread: String?
  /// Story 1714: the ask whose card a "New decision" alert or its link opened, shown first, with nothing before it.
  public var linkAsk: String?
  /// Story 1784: Decisions, opened by its link, with nothing before it.
  public var linkDecisions = false
  /// The list's *Earlier shares*, pushed over it.
  public var earlierSharesOpen = false
  /// A decision's chat, from Decisions (its card's *Open chat*, or a search hit).
  public var decisionsChat: ChatOpened?
  /// A decision card's chat (*Open chat*), and its *Decisions*, from the card a link or an alert opened.
  public var askChat: ChatOpened?
  public var askDecisions = false
  /// The + (#536): a new, empty thread is on screen, its first Send starts it.
  public var newChatOpen = false
  /// Which new chat is on screen: a fresh one replaces, in place, one whose first message has gone (#1578).
  public private(set) var newChatID = 0
  /// Story 579, bead context-grabber-b639: the new chat is Chat's first screen (the home screen's +), with no list
  /// under it, so Back from it is the home screen. Opening Chat's list, a thread or an ask puts the list back.
  public private(set) var newChatAtRoot = false
  /// The thread on screen, polled while it is.
  public private(set) var openThread: String?

  /// The open new chat's first message has gone, so it is a thread now and no longer a new chat to keep.
  private var newChatSent = false
  /// #1365: the + taps so far, and the last one a new chat's screen came on for.
  private var newChatTap = 0
  private var newChatShownFor = 0
  /// The screen `openThread` is open on.
  private var threadScreen = ScreenOwner()
  /// The thread open in Chat itself, and its screen: never one slid in over a whiteboard.
  private var chatThread: String?
  private var chatThreadScreen = ScreenOwner()

  public init() {}

  /// What Chat's views read: the app redraws them when this changes, and not for the bookkeeping beside it.
  public struct Shown: Equatable, Sendable {
    let link: [String?]
    let flags: [Bool]
    let pushed: [ChatOpened?]
    let newChatID: Int
  }

  public var shown: Shown {
    Shown(
      link: [linkThread, linkAsk, openThread],
      flags: [linkDecisions, earlierSharesOpen, askDecisions, newChatOpen, newChatAtRoot],
      pushed: [decisionsChat, askChat], newChatID: newChatID)
  }

  /// Whether `thread` is open in Chat itself (not slid in over a board).
  public func showsInChat(_ thread: String) -> Bool { chatThreadScreen.isUp && chatThread == thread }

  /// The list is in front: one a link opened a screen over can still say it is on screen.
  public func listInFront(listOnScreen: Bool) -> Bool {
    listOnScreen && !newChatAtRoot && !newChatOpen && linkThread == nil && linkAsk == nil && !linkDecisions
      && !earlierSharesOpen
  }

  /// A new chat's flag is up, as the list's or as Chat's first screen.
  public var newChatFlagged: Bool { newChatOpen || newChatAtRoot }

  /// Chat opened some other way, or gone from the screen: the list is its first screen again.
  public mutating func leaveNewChatRoot() {
    if newChatAtRoot { newChatAtRoot = false }
  }

  /// The chat list with nothing over it: every screen Chat pushes is one of these, so clearing them is SwiftUI closing
  /// each, in one update.
  public mutating func showList() {
    leaveNewChatRoot()
    newChatOpen = false
    linkThread = nil
    linkAsk = nil
    linkDecisions = false
    earlierSharesOpen = false
    clearPushedOver()
  }

  /// Story 1714: an ask's card, with nothing a card or Decisions pushed left under it.
  public mutating func openAsk(_ id: String) {
    linkDecisions = false
    clearPushedOver()
    linkAsk = id
  }

  /// Story 1784: Decisions, as `openAsk` opens an ask.
  public mutating func openDecisions() {
    linkAsk = nil
    clearPushedOver()
    linkDecisions = true
  }

  /// What a decision's card or Decisions pushed, gone with them: a new card or Decisions never opens under the last
  /// one's chat (bead context-grabber-ght3).
  private mutating func clearPushedOver() {
    decisionsChat = nil
    askChat = nil
    askDecisions = false
  }

  /// What a + did, for the app to carry out and to log.
  public struct NewChatTap: Equatable, Sendable {
    /// This tap's number: the check that its screen came on is for it alone.
    public let tap: Int
    /// A new chat's flag was already up (as Chat's first screen, for a `root` tap).
    public let wasOpen: Bool
    /// The new chat went down for a push from the list: the app puts it back once the cover settles
    /// (`reopenNewChat`), so SwiftUI pushes it again.
    public let reopens: Bool
  }

  /// The + (#536): an empty thread with the ordinary bar. `direct` (#1578, story 577): a link, Shortcut or menu, which
  /// lands on the new chat in one hop, keeping one already open while nothing has been sent from it and replacing in
  /// place one that has. `root` (story 579): the new chat is Chat's first screen, kept the same way.
  public mutating func openNewChat(direct: Bool, root: Bool) -> NewChatTap {
    let wasOpen = root ? newChatAtRoot : newChatOpen
    newChatTap += 1
    let tap = newChatTap
    defer { newChatSent = false }
    if root {
      if wasOpen && newChatSent { newChatID += 1 }
      newChatOpen = false
      newChatAtRoot = true
      return NewChatTap(tap: tap, wasOpen: wasOpen, reopens: false)
    }
    if direct {
      if wasOpen && newChatSent { newChatID += 1 }
      newChatOpen = true
      return NewChatTap(tap: tap, wasOpen: wasOpen, reopens: false)
    }
    // From the list: a new chat already pushed goes down and comes back, a fresh push.
    newChatOpen = !wasOpen
    return NewChatTap(tap: tap, wasOpen: wasOpen, reopens: wasOpen)
  }

  /// The second half of a + that found a new chat pushed (`NewChatTap.reopens`).
  public mutating func reopenNewChat() { newChatOpen = true }

  /// A new chat's screen came on screen: the last + is answered.
  public mutating func newChatShown() { newChatShownFor = newChatTap }

  /// #1365: whether a + (`tap`) is the latest and its new chat never came on screen.
  public func newChatNotShown(tap: Int) -> Bool { tap == newChatTap && newChatShownFor < tap }

  /// A message went from the new chat (a nil thread): it is a thread now, not a new chat to keep.
  public mutating func sentFromNewChat() { newChatSent = true }

  /// A thread came on screen; `inChat` when it is Chat's own (not one slid in over a board).
  public mutating func threadOpened(_ key: String, screen: String, inChat: Bool) {
    threadScreen.appeared(screen)
    if inChat {
      chatThreadScreen.appeared(screen)
      chatThread = key
    }
    openThread = key
  }

  /// A thread's screen left. True when it was the open thread's own screen: its polling stops.
  public mutating func threadClosed(screen: String) -> Bool {
    chatThreadScreen.left(screen)
    guard threadScreen.left(screen) else { return false }
    openThread = nil
    return true
  }
}
