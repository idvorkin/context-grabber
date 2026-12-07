//  Story 2050 (context-grabber-gwnt): the phone marks a chat read only through the newest message it showed, by its id
//  (`POST /chat-seen {thread, up_to_id}`, cockpit e861b9e), so a reply that lands between the read and the mark stays
//  unread. Kept out of ChatWireKit (the wasm build).

import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum ChatSeen {
  /// The mark for a thread as `shown` holds it: through its newest message, or the whole thread when nothing is shown.
  public static func request(_ key: String, shown: [ChatMessage], cockpit: String) throws -> URLRequest {
    try ChatWire.seenRequest(key, upToID: shown.last?.id, cockpit: cockpit)
  }

  /// What the Cockpit's answer to a mark means.
  public enum Answer: Equatable, Sendable {
    case marked
    /// 409 `same_second`: a reply after the one shown has the same stamp, so marking it would cover one not shown. Not
    /// marked; the next read shows it and marks again.
    case sameSecond
    case failed(String)
  }

  public static func answer(status: Int?, body: Data) -> Answer {
    guard let status else { return .failed("no answer") }
    if status == 200 { return .marked }
    let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
    if status == 409, json?["code"] as? String == "same_second" { return .sameSecond }
    let reason = (json?["error"] as? String) ?? ""
    return .failed(reason.isEmpty ? "HTTP \(status)" : "HTTP \(status): \(reason)")
  }
}
