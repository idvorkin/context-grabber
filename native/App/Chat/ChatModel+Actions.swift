//  ChatModel: Archiving (#589) and the actions the Cockpit describes (stories 1708, 1709).

import ContextCore
import Foundation

extension ChatModel {
  // MARK: Archiving (#589)

  /// One change at a time per thread, so an Undo while the archive is unanswered waits for that answer.
  func setArchived(_ key: String, _ archive: Bool, from: String) async {
    await archiver.setArchived(key, archive, from: from)
  }

  /// Several threads together (#599): one problem names every thread that didn't take.
  func setArchived(_ keys: [String], _ archive: Bool, from: String) async {
    await archiver.setArchived(keys, archive, from: from)
  }

  // MARK: Described actions (story 1708, 1709)

  /// A `post` action from a thread's long press: it waits on the phone, then goes at once if the network is there.
  func perform(_ action: ChatThreadAction, thread: String, from: String) async {
    logAction("thread_action", ["thread": thread, "id": action.id, "kind": action.kind.rawValue, "from": from])
    actionNotes[thread] = nil
    actionProblem = nil
    let seen = threads.first { $0.key == thread }?.lastId
    guard actions.add(action, thread: thread, seen: seen, nowMs: Self.nowMs) else { return }
    showWaitingActions()
    guard !inbox.offline else { return }
    await sendWaitingActions(why: "tap")
    await refreshList(reason: "thread_action")
  }

  func sendWaitingActions(why: String) async {
    guard !actions.pending.isEmpty else { return }
    let report = await actions.send(why: why)
    showWaitingActions()
    for answered in report.notDone {
      actionNotes[answered.action.thread] = answered.note
    }
    if let refused = report.refused.last { actionProblem = refused }
  }

  func showWaitingActions() {
    waitingActions = Dictionary(grouping: actions.pending, by: \.thread)
  }

  func logAction(_ action: String, _ fields: [String: Any] = [:]) {
    log.event("chat", fields.merging(["action": action]) { _, new in new })
  }

  /// Story 493: a pick that didn't take. The problem's own fields, or for the picker's error its code: never the name.
  func logAttachFailure(_ error: Error) {
    let ns = error as NSError
    let fields = (error as? ChatFile.Problem)?.logFields ?? ["problem": "picker", "domain": ns.domain, "code": ns.code]
    log.event("error", fields.merging(["where": "chat_attach"]) { _, new in new })
  }

  /// Story 542: a Yes or No the phone could not keep. Which one and where, never the words.
  func logReactionFailure(_ error: Error, reaction: ChatReaction, thread: String, message: String) {
    log.event(
      "error",
      [
        "where": "chat_react", "thread": thread, "message": message, "reaction": reaction.rawValue,
        "reason": error.localizedDescription,
      ])
  }

  /// The ticked threads, together (#599). The undo offer covers only this batch.
  func archiveSelected(_ keys: [String]) async {
    await archiver.archiveSelected(keys)
  }
}
