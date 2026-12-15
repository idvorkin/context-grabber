//  ChatModel: Send to new chat (context-grabber-9yo).

import ContextCore
import Foundation

extension ChatModel {
  // MARK: Send to new chat (context-grabber-9yo)

  /// Moves one of Igor's messages out of `thread` into a new chat. Nil when that message's move is already on its way.
  func sendToNewChat(_ message: ChatMessage, from thread: String) async -> ChatMove.Outcome? {
    guard moving.insert(message.id).inserted else { return nil }
    defer { moving.remove(message.id) }
    let outcome: ChatMove.Outcome
    if inbox.offline {
      outcome = .refused("the phone is offline")
    } else if cockpit == ChatCockpit.nowhere {
      outcome = .refused(ChatCockpit.noAddress)
    } else {
      outcome = await ChatMove.run(thread: thread, message: message.id, cockpit: cockpit) { request in
        let (data, response) = try await CockpitHTTP.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode)
      }
    }
    switch outcome {
    case .moved(let key, let title):
      movedTitles[key] = title
      log.event(
        "chat", ["action": "moved_to_new_chat", "thread": thread, "message": message.id, "ok": true, "to": key])
      // The new chat opens at once; the old one's moved line and the list follow.
      Task {
        await load(thread, markSeen: false)
        await refreshList(reason: "moved")
      }
    case .refused(let why):
      log.event(
        "chat", ["action": "moved_to_new_chat", "thread": thread, "message": message.id, "ok": false, "reason": why])
    }
    return outcome
  }
}
