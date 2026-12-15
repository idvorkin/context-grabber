//  ChatModel: Links in a thread (#736): the folds and each row's links.

import ContextCore
import Foundation

extension ChatModel {
  // MARK: Links in a thread (#736)

  func setLinksFolded(_ key: String, _ folded: Bool) {
    changeLinks { $0.setFolded(key, folded) }
    if let saved = threadLinks.saved { database.setSetting(Self.foldedLinksKey, saved) }
    log.event("chat", ["action": "links_folded", "thread": key, "folded": folded])
  }

  /// Where a chip was tapped: the strip, All links, or the list. Never the link itself.
  func logLinkOpened(_ link: ChatLink, thread: String, from place: String) {
    log.event("chat", ["action": "link_opened", "thread": thread, "from": place, "kind": link.kind.logName])
  }

  /// A wide list's row reads its thread's links once per new activity; a failure only logs, the row shows none.
  func readRowLinks(_ thread: ChatSummary) async {
    guard threadLinks.rowNeedsRead(thread), !inbox.offline, cockpit != ChatCockpit.nowhere
    else { return }
    do {
      let request = try ChatWire.threadRequest(thread.key, cockpit: cockpit)
      let (data, response) = try await CockpitHTTP.data(for: request)
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard status == 200, let rows = ChatWire.messages(data) else {
        return rowLinksFailed(thread, "HTTP \(status)")
      }
      changeLinks { $0.rowRead(thread, rows) }
    } catch is CancellationError {
    } catch let error as URLError where error.code == .cancelled {
    } catch {
      rowLinksFailed(thread, error.localizedDescription)
    }
  }

  /// Logged once per thread and activity; the next activity tries again. A read the row cancelled is tried again.
  private func rowLinksFailed(_ thread: ChatSummary, _ why: String) {
    changeLinks { $0.rowFailed(thread) }
    log.event("chat", ["action": "links_read_failed", "thread": thread.key, "reason": why])
  }
}
