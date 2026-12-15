//  ChatModel: Turning down Larry's *Looks done* proposals (#1098).

import ContextCore
import Foundation

extension ChatModel {
  // MARK: Turning down Larry's proposals (#1098)

  /// A swipe's *Not done*, or a Review's unticked proposals on *Archive (N)*: the mark goes at once and stays gone
  /// until the Cockpit drops that proposal.
  func declineLooksDone(_ keys: [String], from: String) {
    let new = declined.decline(keys)
    guard !new.isEmpty else { return }
    saveDeclined()
    threads = declined.masked(threads)
    for key in new { log.event("chat", ["action": "looks_done_declined", "thread": key, "from": from]) }
  }

  /// A list the Cockpit answered, with what this phone turned down taken off it.
  func shown(_ rows: [ChatSummary]) -> [ChatSummary] {
    let before = declined
    let shown = declined.fresh(rows)
    if declined != before {
      saveDeclined()
      log.event("chat", ["action": "looks_done_forgotten", "threads": before.keys.subtracting(declined.keys).count])
    }
    return shown
  }

  private func saveDeclined() { database.setSetting(ChatLooksDoneDeclined.settingKey, declined.saved) }
}
