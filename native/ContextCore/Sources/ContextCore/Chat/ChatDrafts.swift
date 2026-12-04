//  Stories 1794–1797 (bead context-grabber-0gon): the words in a chat's bar that were never sent, one chat's apart from
//  another's, so leaving a chat and coming back finds them. The app keeps them in a file on the device (`ChatDraftStore`).

import Foundation

public struct ChatDrafts: Codable, Equatable, Sendable {
  /// Whose words they are.
  public indirect enum Place: Equatable, Sendable {
    case thread(String)
    /// The new chat nothing has been sent from yet.
    case new
    /// Written after a first message, before the thread it starts is known.
    case following(first: String)
    /// Written after a first message that was deleted: the next new chat's.
    case gone(first: String)
    /// Kept for a place whose bar a recording was writing.
    case held(for: Place)

    static let gonePrefix = "gone:"

    var name: String {
      switch self {
      case .thread(let key): "thread:" + key
      case .new: "new"
      case .following(let id): "first:" + id
      case .gone(let id): Self.gonePrefix + id
      case .held(let place): "held:" + place.name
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

  /// What a bar at `place` shows, its own words first. A thread gets the words that followed the message that started
  /// it. The new chat gets back those whose first message was `refused` or deleted. Then come those held back while a
  /// recording wrote the bar. While one does (`recording`) it is nil and nothing is touched: what was spoken next would
  /// replace whatever joined the words it began from.
  public mutating func take(at place: Place, firstMessages: Set<String>, refused: Set<String>, recording: Bool)
    -> String?
  {
    guard !recording else { return nil }
    switch place {
    case .thread:
      for id in firstMessages.sorted() { join(.following(first: id), to: place) }
    case .new:
      for id in refused.sorted() { join(.following(first: id), to: place) }
      let gone = entries.keys.filter { $0.hasPrefix(Place.gonePrefix) }.sorted()
      for name in gone { join(.gone(first: String(name.dropFirst(Place.gonePrefix.count))), to: place) }
    case .following, .gone, .held: break
    }
    join(.held(for: place), to: place)
    return text(at: place)
  }

  /// The first message `id` starts no thread: the words after it wait for the next new chat to come up, so a new chat
  /// already on screen never writes over them.
  public mutating func giveBack(first id: String) { join(.following(first: id), to: .gone(first: id)) }

  /// Words kept earlier, each chat's before any it has here.
  mutating func merge(after kept: ChatDrafts) {
    entries = kept.entries.merging(entries) { $0 + "\n" + $1 }
  }

  private mutating func join(_ from: Place, to place: Place) {
    set(Self.joined(text(at: place), text(at: from)), at: place)
    set("", at: from)
  }

  private static func joined(_ first: String, _ then: String) -> String {
    [first, then].filter { !$0.isEmpty }.joined(separator: "\n")
  }

  /// What the bar shows when its chat goes from one place to another with `words` in it. A new chat's words follow it to
  /// the thread it starts, after any that thread has; a thread's own words stay with that thread. A bar a recording
  /// writes keeps showing `words`, and what the place had waits until it ends.
  public mutating func moved(from old: Place, to new: Place, words: String, recording: Bool) -> String {
    if old == new { return words }
    if case .thread = old {
      set(words, at: old)
      return text(at: new)
    }
    set("", at: old)
    if case .following(let id) = old, !words.isEmpty { set("", at: .gone(first: id)) }
    let own = take(at: new, firstMessages: [], refused: [], recording: recording) ?? text(at: new)
    if own == words { return words }
    if recording {
      join(new, to: .held(for: new))
      set(words, at: new)
      return words
    }
    set(Self.joined(own, words), at: new)
    return Self.joined(own, words)
  }
}
