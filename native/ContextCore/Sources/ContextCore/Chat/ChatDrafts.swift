//  Stories 1794–1797 (bead context-grabber-0gon): the words in a chat's bar that were never sent, one chat's apart from
//  another's, so leaving a chat and coming back finds them. The app keeps them in a file on the device (`ChatDraftStore`).

import Foundation

public struct ChatDrafts: Codable, Equatable, Sendable {
  /// Whose words they are.
  public enum Place: Equatable, Sendable {
    case thread(String)
    /// The new chat nothing has been sent from yet.
    case new
    /// Written after a first message, before the thread it starts is known.
    case following(first: String)
    /// Their first message starts no thread: the next new chat's.
    case returned

    var name: String {
      switch self {
      case .thread(let key): "thread:" + key
      case .new: "new"
      case .following(let id): "first:" + id
      case .returned: "returned"
      }
    }
  }

  private var entries: [String: String] = [:]

  public init() {}

  public static func place(sent: String?, target: ChatNewThread.Target) -> Place {
    switch target {
    case .thread(let key): .thread(key)
    case .new, .refused: .new
    case .waiting: sent.map { .following(first: $0) } ?? .new
    }
  }

  public func text(at place: Place) -> String { entries[place.name] ?? "" }

  /// Words with nothing but blanks are no draft.
  public mutating func set(_ text: String, at place: Place) {
    entries[place.name] = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
  }

  /// What a bar coming up at `place` shows. A thread gets the words that followed the message that started it. The new
  /// chat gets back, after its own, those whose first message was `refused` or deleted.
  public mutating func take(at place: Place, firstMessages: Set<String>, refused: Set<String>) -> String {
    switch place {
    case .thread(let key): adopt(into: key, firstMessages: firstMessages)
    case .new:
      for id in refused.sorted() { giveBack(first: id) }
      append(text(at: .returned), to: .new)
      set("", at: .returned)
    case .following, .returned: break
    }
    return text(at: place)
  }

  /// The first message `id` starts no thread: the words after it wait for the next new chat to come up, so a new chat
  /// already on screen never writes over them.
  public mutating func giveBack(first id: String) {
    append(text(at: .following(first: id)), to: .returned)
    set("", at: .following(first: id))
  }

  /// Words kept earlier, each chat's before any it has here.
  mutating func merge(after kept: ChatDrafts) {
    entries = kept.entries.merging(entries) { $0 + "\n" + $1 }
  }

  private mutating func append(_ words: String, to place: Place) {
    set([text(at: place), words].filter { !$0.isEmpty }.joined(separator: "\n"), at: place)
  }

  /// What the bar shows when its chat goes from one place to another with `words` in it. A new chat's words follow it to
  /// the thread it starts; a thread's own words stay with that thread.
  public mutating func moved(from old: Place, to new: Place, words: String) -> String {
    if old == new { return words }
    if case .thread = old {
      set(words, at: old)
      return text(at: new)
    }
    var words = words
    if case .following(let id) = old {
      if new == .new {
        giveBack(first: id)
        return take(at: .new, firstMessages: [], refused: [])
      }
      // A covered bar that came back up at its new place first has nothing of the old one's.
      if words.isEmpty { words = text(at: old) }
    }
    set("", at: old)
    if !words.isEmpty { set(words, at: new) }
    return words.isEmpty ? text(at: new) : words
  }

  /// Words written after a first message that has since become `thread`, when nobody was looking: the thread's now.
  /// A thread's own draft is kept.
  public mutating func adopt(into thread: String, firstMessages ids: Set<String>) {
    for id in ids.sorted() {
      let from = Place.following(first: id)
      let words = text(at: from)
      guard !words.isEmpty, text(at: .thread(thread)).isEmpty else { continue }
      set(words, at: .thread(thread))
      set("", at: from)
    }
  }
}
