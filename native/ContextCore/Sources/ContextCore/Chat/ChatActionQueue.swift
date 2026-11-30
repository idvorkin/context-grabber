//  Server-driven pieces, slice 1 (#1564 option A, story 1709; plan 2026-11-30-server-driven-pieces-plan.md): a thread
//  action the Cockpit described as `post` waits on the phone until the Cockpit takes it. It is kept across launches,
//  sent in the order it was tapped, once per thread and action, and the row says *Not sent yet* while it waits. There
//  is no expiry (Larry, 2026-11-30): the Cockpit answers ok to an action that is already done, so a late send changes
//  nothing. Each answer has its own outcome (the Cockpit's story 362): 200 done; 200 `changed: false` is quiet, or a
//  note on the row when its reason is a newer message than the row showed; 400 (a request it can't take), 404 (an
//  action the Cockpit doesn't know) and 409 (one that doesn't apply) are refusals, shown as copyable errors with the
//  Cockpit's reason. No answer or a 5xx (the Cockpit away or down) stops the pass and keeps the rest; any other answer
//  (401, 403, 408, 429, …) keeps that action waiting and the pass goes on to the next. The app hands in
//  the transport and where the list is saved, so a host test can step both.

import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// One action waiting to be sent.
public struct ChatPendingAction: Codable, Equatable, Sendable {
  public let thread: String
  /// The Cockpit's id for the action on that thread.
  public let id: String
  /// What the row's *Not sent yet* names.
  public let label: String
  /// Unix ms when it was tapped.
  public let queuedAt: Int64
  /// The newest message the row showed when it was tapped, sent as `seen`; nil when the row didn't know one.
  public let seen: String?

  public init(thread: String, id: String, label: String, queuedAt: Int64, seen: String? = nil) {
    self.thread = thread
    self.id = id
    self.label = label
    self.queuedAt = queuedAt
    self.seen = seen
  }
}

@MainActor
public final class ChatActionQueue {
  /// `POST` the request; the answer's body and HTTP status (nil when it wasn't HTTP).
  public typealias Transport = @MainActor (URLRequest) async throws -> (Data, Int?)
  /// Keeps the list across launches.
  public typealias Save = @MainActor ([ChatPendingAction]) -> Void
  public typealias Log = @MainActor ([String: any Sendable]) -> Void

  /// An action the Cockpit answered without doing it, and why, in its words.
  public struct Answered: Equatable, Sendable {
    public let action: ChatPendingAction
    public let reason: String
    /// The HTTP status, for the copyable error.
    public let status: Int

    /// The row's quiet note when a newer message kept the action from being done.
    public var note: String {
      switch action.id {
      case "archive": "Not archived: a newer message came"
      case "unarchive": "Not unarchived: a newer message came"
      default: "\(action.label) wasn't done: a newer message came"
      }
    }
  }

  /// What one pass of sending came to.
  public struct Report: Equatable, Sendable {
    /// Done by the Cockpit, or already done there (`changed: false` with no reason worth saying).
    public var sent: [ChatPendingAction] = []
    /// `changed: false` because a message came after the one the row showed: the thread stays, with a note.
    public var notDone: [Answered] = []
    /// 400, 404 or 409: never sent again, shown as an error.
    public var refused: [Answered] = []
    /// Still waiting, because the Cockpit couldn't be reached or answered with anything but 2xx, 400, 404 or 409.
    public var waiting = 0
  }

  public private(set) var pending: [ChatPendingAction]
  public private(set) var sending = false

  private let cockpit: String
  private let transport: Transport
  private let save: Save
  private let log: Log

  public init(
    pending: [ChatPendingAction], cockpit: String, transport: @escaping Transport, save: @escaping Save,
    log: @escaping Log = { _ in }
  ) {
    self.pending = pending
    self.cockpit = cockpit
    self.transport = transport
    self.save = save
    self.log = log
  }

  /// The actions waiting on one thread, oldest first.
  public func waiting(on thread: String) -> [ChatPendingAction] { pending.filter { $0.thread == thread } }

  /// Adds a tapped `post` action, with the newest message its row showed; tapping it again while it waits adds
  /// nothing. Returns whether it was added.
  @discardableResult
  public func add(_ action: ChatThreadAction, thread: String, seen: String? = nil, nowMs: Int64) -> Bool {
    guard action.kind == .post, !pending.contains(where: { $0.thread == thread && $0.id == action.id }) else {
      return false
    }
    pending.append(
      ChatPendingAction(thread: thread, id: action.id, label: action.label, queuedAt: nowMs, seen: seen))
    save(pending)
    log(["action": "thread_action_queued", "thread": thread, "id": action.id, "waiting": pending.count])
    return true
  }

  /// Sends what waits, oldest first. An action the Cockpit answers with a status that isn't an outcome (401, 429, …)
  /// stays waiting and the pass goes on; no answer or a 5xx stops it and keeps that action and the rest.
  /// A pass already running makes this one return at once with nothing sent.
  public func send(why: String) async -> Report {
    var report = Report()
    guard !sending, !pending.isEmpty else {
      report.waiting = pending.count
      return report
    }
    sending = true
    defer { sending = false }
    var index = 0
    while index < pending.count {
      let next = pending[index]
      let outcome = await post(next)
      let event: String
      switch outcome {
      case .taken:
        report.sent.append(next)
        event = "thread_action_sent"
      case .notDone(let reason):
        report.notDone.append(Answered(action: next, reason: reason, status: 200))
        event = "thread_action_not_done"
      case .refused(let status, let reason):
        report.refused.append(Answered(action: next, reason: reason, status: status))
        event = "thread_action_refused"
      case .held(let reason):
        log([
          "action": "thread_action_waiting", "thread": next.thread, "id": next.id, "reason": reason,
          "waiting": pending.count, "why": why,
        ])
        index += 1
        continue
      case .later(let reason):
        report.waiting = pending.count
        log([
          "action": "thread_action_waiting", "thread": next.thread, "id": next.id, "reason": reason,
          "waiting": pending.count, "why": why,
        ])
        return report
      }
      pending.remove(at: index)
      save(pending)
      log([
        "action": event, "thread": next.thread, "id": next.id, "waited_ms": max(0, Self.nowMs - next.queuedAt),
        "why": why, "outcome": "\(outcome)",
      ])
    }
    report.waiting = pending.count
    return report
  }

  enum Outcome: Equatable {
    /// Done, or already done (`changed: false` with no reason, or one other than a newer message).
    case taken
    /// `changed: false` because the thread has a message newer than the one the row showed.
    case notDone(String)
    /// The Cockpit says the action itself is wrong: its status and reason.
    case refused(Int, String)
    /// The Cockpit answered but didn't take it (401, 403, 408, 429, …): this action waits, the next is still sent.
    case held(String)
    /// No answer, or a 5xx: the Cockpit is away or down, so the pass stops.
    case later(String)
  }

  /// The reason the Cockpit gives when a newer message than `seen` is on the thread.
  public static let newerMessage = "newer message"

  private func post(_ action: ChatPendingAction) async -> Outcome {
    do {
      let request = try ChatWire.actionRequest(
        action.thread, action: action.id, seen: action.seen, cockpit: cockpit)
      let (body, status) = try await transport(request)
      return Self.outcome(status: status, body: body)
    } catch {
      return .later(error.localizedDescription)
    }
  }

  /// 2xx is taken, unless it says `changed: false` for a newer message. 400, 404 and 409 say the action itself is
  /// wrong. No HTTP answer or a 5xx waits and stops the pass; anything else waits alone.
  static func outcome(status: Int?, body: Data = Data()) -> Outcome {
    guard let status else { return .later("no HTTP answer") }
    let answer = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
    let reason = (answer["reason"] as? String) ?? (answer["error"] as? String)
    switch status {
    case 200..<300:
      if answer["changed"] as? Bool == false, reason == newerMessage { return .notDone(reason ?? newerMessage) }
      return .taken
    case 400, 404, 409: return .refused(status, reason ?? "HTTP \(status)")
    case 500..<600: return .later("HTTP \(status)")
    default: return .held("HTTP \(status)")
    }
  }

  static var nowMs: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
}
