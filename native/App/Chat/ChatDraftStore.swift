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
  /// Read when first needed, not at launch: a launch before the first unlock can't read the file.
  private lazy var drafts = read()
  private var writing: Task<Void, Never>?
  /// Where the file failed and how; the words themselves never reach it.
  var problem: ((_ where: String, _ message: String) -> Void)?
  /// A write failed and none has worked since: said once.
  private var writeFailing = false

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
  }

  private func read() -> ChatDrafts {
    guard let file else { return ChatDrafts() }
    do {
      return try JSONDecoder().decode(ChatDrafts.self, from: Data(contentsOf: file))
    } catch CocoaError.fileReadNoSuchFile {
      return ChatDrafts()
    } catch {
      say(error, in: "chat_drafts_read")
      return ChatDrafts()
    }
  }

  private func say(_ error: Error, in place: String) {
    let error = error as NSError
    problem?(place, "\(error.domain) \(error.code)")
  }

  /// What a bar coming up at `place` shows; nil when nothing is kept (the hook's `off`).
  func take(at place: ChatDrafts.Place, firstMessages: Set<String>, refused: Set<String>) -> String? {
    guard file != nil else { return nil }
    let before = drafts
    let words = drafts.take(at: place, firstMessages: firstMessages, refused: refused)
    if drafts != before { writeSoon() }
    return words
  }

  /// A first message deleted before Larry had it.
  func firstMessageDeleted(_ id: String) {
    guard file != nil else { return }
    let before = drafts
    drafts.giveBack(first: id)
    if drafts != before { write() }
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
      writeFailing = false
    } catch {
      if !writeFailing { say(error, in: "chat_drafts_write") }
      writeFailing = true
    }
  }
}
