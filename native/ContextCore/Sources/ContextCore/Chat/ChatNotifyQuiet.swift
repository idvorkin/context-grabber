//  Story 2038 (context-grabber-jqfr; Igor, 2026-12-04: "no notifications for Mac threads"): a thread one of Igor's Macs
//  has posted in never notifies, whoever spoke last, Larry included. The list's summary names only the newest speaker,
//  so a reply the background check finds due is judged with its thread's rows. Kept out of ChatWireKit (the wasm build).

import Foundation

extension ChatNotify {
  /// Whether a due reply raises a notification, and why, in the words the log uses.
  public enum Verdict: Equatable, Sendable {
    case notify(why: String)
    case quiet(why: String)

    public var notifies: Bool { if case .notify = self { true } else { false } }
    public var why: String {
      switch self {
      case .notify(let why), .quiet(let why): why
      }
    }
  }

  /// A thread with a message from one of Igor's Macs (an agent) anywhere in it.
  public static func isMachineThread(_ rows: [ChatMessage]) -> Bool { rows.contains { $0.who == "agent" } }

  /// `rows`: the thread as the Cockpit has it now, nil when it couldn't be read. An unread thread still notifies, so a
  /// reply from Larry is never lost to a failed read; the log says so.
  public static func verdict(_ summary: ChatSummary, rows: [ChatMessage]?) -> Verdict {
    guard let rows else { return .notify(why: "thread_unread") }
    if isMachineThread(rows) { return .quiet(why: "mac_thread") }
    return .notify(why: summary.lastAuthor.isEmpty ? "larry_replied" : "skill_replied")
  }

  /// The log line for one due reply: its thread, who spoke and why it did or didn't notify. Never the text.
  public static func logFields(_ summary: ChatSummary, _ verdict: Verdict) -> [String: Any] {
    [
      "action": verdict.notifies ? "notify" : "notify_quiet", "thread": summary.key, "who": summary.lastWho,
      "speaker": summary.lastSpeaker, "why": verdict.why,
    ]
  }
}
