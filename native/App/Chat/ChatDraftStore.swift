//  Stories 1794–1797 (bead context-grabber-0gon): the bars' unsent words, kept on this device only. Not in the database,
//  which Igor can export; left out of backups; never in a log.

import ContextCore
import Foundation

@MainActor
final class ChatDraftStore {
  static let shared = ChatDraftStore()

  /// `GRABBER_CHAT_DRAFTS=off`: nothing is read or kept, so a UI test starts with an empty bar; `fresh`: the kept words
  /// are dropped at launch. On the simulator only.
  private let file: URL?
  private var drafts = ChatDrafts()
  private var writing: Task<Void, Never>?
  /// The file's problem, once; the words themselves never reach it.
  var problem: ((Error) -> Void)?

  private init() {
    #if targetEnvironment(simulator)
      let hook = ProcessInfo.processInfo.environment["GRABBER_CHAT_DRAFTS"]
    #else
      let hook: String? = nil
    #endif
    let off = hook == "off"
    file =
      off
      ? nil
      : FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
        .appendingPathComponent("chat-drafts.json")
    if hook == "fresh", let file { try? FileManager.default.removeItem(at: file) }
    if let file, let data = try? Data(contentsOf: file),
      let kept = try? JSONDecoder().decode(ChatDrafts.self, from: data)
    {
      drafts = kept
    }
  }

  func text(at place: ChatDrafts.Place, firstMessages: Set<String> = []) -> String {
    if case .thread(let key) = place, !firstMessages.isEmpty { drafts.adopt(into: key, firstMessages: firstMessages) }
    return file == nil ? "" : drafts.text(at: place)
  }

  func set(_ text: String, at place: ChatDrafts.Place) {
    guard file != nil else { return }
    drafts.set(text, at: place)
    writeSoon()
  }

  func moved(from old: ChatDrafts.Place, to new: ChatDrafts.Place, words: String) -> String {
    guard file != nil else { return words }
    defer { writeSoon() }
    return drafts.moved(from: old, to: new, words: words)
  }

  /// Typing writes the file a moment after it stops; leaving the chat or the app writes it at once.
  private func writeSoon() {
    writing?.cancel()
    writing = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(300))
      guard !Task.isCancelled else { return }
      self?.write()
    }
  }

  func write() {
    writing?.cancel()
    guard var file = file else { return }
    do {
      try FileManager.default.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try JSONEncoder().encode(drafts).write(
        to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
      var keptHere = URLResourceValues()
      keptHere.isExcludedFromBackup = true
      try file.setResourceValues(keptHere)
    } catch {
      problem?(error)
      problem = nil
    }
  }
}
