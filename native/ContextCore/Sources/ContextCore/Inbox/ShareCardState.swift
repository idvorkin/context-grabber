import Foundation

/// #1620, stories 499 and 1788–1790: what the share card decides apart from its drawing. The message and the tick are
/// Igor's: only his typing and his tap change them, whatever the list of chats does and whenever it arrives.
public struct ShareCardState: Equatable, Sendable {
  public var message = ""
  /// The chat ticked; nil is *New chat*.
  public private(set) var thread: String?
  /// What the list holds; nil while it is being read.
  public private(set) var read: ShareThreads.Read?
  /// The chat the shared link started lately (#794), listed first and never ticked for him.
  public private(set) var recommended: String?
  /// How long the last read took.
  public private(set) var readMs: Int?
  private var listFailed = false

  public init() {}

  public mutating func pick(_ key: String?) { thread = key }

  @discardableResult
  public mutating func recordRead(_ answer: ShareThreads.Read, ms: Int) -> Bool {
    readMs = ms
    guard case .problem = answer else {
      listFailed = false
      return false
    }
    recommended = nil
    read = answer
    let firstFailure = !listFailed
    listFailed = true
    return firstFailure
  }

  public mutating func showChats(_ chats: [ChatSummary], recommended: String?) {
    self.recommended = recommended
    read = .threads(chats)
  }

  /// Retry on a list that could not be read: true when a read should start. One read at a time.
  public mutating func retry() -> Bool {
    guard case .problem = read else { return false }
    read = nil
    readMs = nil
    return true
  }

  /// Send waits for the shared thing itself, never for the list.
  public func canSend(loaded: Bool, problem: Bool, added: Bool) -> Bool { loaded && !problem && !added }

  public var button: String { thread == nil ? "Start a chat" : "Send" }

  /// What the list held when he sent, and how long it and the keyboard took, for the app's `inbox` added line.
  public func offered(keyboardMs: Int?) -> String {
    ShareThreads.offered(read, recommended: recommended) + (readMs.map { "; list \($0) ms" } ?? "")
      + (keyboardMs.map { "; keyboard \($0) ms" } ?? "; keyboard not up")
  }
}

/// The simulator's share card has no launch hooks: the app leaves GRABBER_CHAT_URL here, in the App Group.
public enum ShareCardHook {
  public static let cockpitKey = "share_card_cockpit"
}
