//  Stories 1794–1797 (bead context-grabber-0gon): the bars' unsent words, kept on this device only. Not in the database,
//  which Igor can export; left out of backups; never in a log.

import ContextCore
import Foundation

@MainActor
final class ChatDraftStore {
  static let shared = ChatDraftStore()

  /// `GRABBER_CHAT_DRAFTS=off`: nothing is read or kept, so a UI test starts with an empty bar; `fresh`: the kept words
  /// are dropped at launch. On the simulator only.
  private var file: ChatDraftFile?
  /// Read when first needed, not at launch: a launch before the first unlock can't read the file.
  private var drafts = ChatDrafts()
  private var writing: Task<Void, Never>?
  /// Where the file failed and how; the words themselves never reach it.
  var problem: ((_ where: String, _ message: String) -> Void)?
  /// A read failed and none has worked since: said once.
  private var readFailing = false
  /// A write failed and none has worked since: said once.
  private var writeFailing = false

  private init() {
    #if targetEnvironment(simulator)
      let hook = ProcessInfo.processInfo.environment["GRABBER_CHAT_DRAFTS"]
    #else
      let hook: String? = nil
    #endif
    guard hook != "off",
      let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
        .appendingPathComponent("chat-drafts.json")
    else { return }
    if hook == "fresh" { try? FileManager.default.removeItem(at: url) }
    file = ChatDraftFile(url: url)
  }

  /// A read that failed is tried again only where the bar then takes what it finds (`again`).
  private func read(again: Bool = false) {
    guard var file, !file.isRead, again || !readFailing else { return }
    switch file.read(into: &drafts) {
    case .read: readFailing = false
    case .setAside(let error):
      readFailing = false
      say(error, in: "chat_drafts_set_aside")
    case .failed(let error):
      if !readFailing { say(error, in: "chat_drafts_read") }
      readFailing = true
    }
    self.file = file
  }

  private func say(_ error: Error, in place: String) {
    let error = error as NSError
    problem?(place, "\(error.domain) \(error.code)")
  }

  /// What a bar at `place` shows; nil when nothing is kept (the hook's `off`) or a recording writes it.
  func take(at place: ChatDrafts.Place, firstMessages: Set<String>, refused: Set<String>, recording: Bool) -> String? {
    guard file != nil, !recording else { return nil }
    read(again: true)
    let before = drafts
    let words = drafts.take(at: place, firstMessages: firstMessages, refused: refused, recording: recording)
    if drafts != before { writeSoon() }
    return words
  }

  /// A first message deleted before Larry had it.
  func firstMessageDeleted(_ id: String) {
    guard file != nil else { return }
    read()
    let before = drafts
    drafts.giveBack(first: id)
    if drafts != before { write() }
  }

  func set(_ text: String, at place: ChatDrafts.Place) {
    guard file != nil else { return }
    read()
    drafts.set(text, at: place)
    writeSoon()
  }

  func moved(from old: ChatDrafts.Place, to new: ChatDrafts.Place, words: String, recording: Bool) -> String {
    guard file != nil else { return words }
    read()
    defer { writeSoon() }
    return drafts.moved(from: old, to: new, words: words, recording: recording)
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
    guard let file else { return }
    do {
      try file.write(drafts)
      writeFailing = false
    } catch {
      if !writeFailing { say(error, in: "chat_drafts_write") }
      writeFailing = true
    }
  }
}
