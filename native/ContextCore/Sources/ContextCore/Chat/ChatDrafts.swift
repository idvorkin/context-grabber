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

    var name: String {
      switch self {
      case .thread(let key): "thread:" + key
      case .new: "new"
      case .following(let id): "first:" + id
      }
    }
  }

  private struct Entry: Codable, Equatable, Sendable {
    var text: String
    /// Grows with each change, so the oldest goes first.
    var order: Int
  }

  private var entries: [String: Entry] = [:]
  /// More unsent chats than anyone keeps, so the file stays small.
  static let limit = 100

  public init() {}

  public static func place(fixedKey: String?, landed: String?, sent: String?, target: ChatNewThread.Target) -> Place {
    switch target {
    case .thread(let key): .thread(key)
    case .new, .refused: .new
    case .waiting: (fixedKey ?? landed).map(Place.thread) ?? sent.map { .following(first: $0) } ?? .new
    }
  }

  public func text(at place: Place) -> String { entries[place.name]?.text ?? "" }

  /// Words with nothing but blanks are no draft.
  public mutating func set(_ text: String, at place: Place) {
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      entries[place.name] = nil
      return
    }
    guard entries[place.name]?.text != text else { return }
    entries[place.name] = Entry(text: text, order: (entries.values.map(\.order).max() ?? 0) + 1)
    while entries.count > Self.limit, let oldest = entries.min(by: { $0.value.order < $1.value.order }) {
      entries[oldest.key] = nil
    }
  }

  /// What the bar shows when its chat goes from one place to another with `words` in it. A new chat's words follow it to
  /// the thread it starts; a thread's own words stay with that thread.
  public mutating func moved(from old: Place, to new: Place, words: String) -> String {
    if old == new { return words }
    if case .thread = old {
      set(words, at: old)
      return text(at: new)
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
