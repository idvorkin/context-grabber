//  Server-driven pieces, slice 1 (#1564 option A, story 1709; plan 2026-11-30-server-driven-pieces-plan.md): a thread
//  action the Cockpit described as `post` waits on the phone until the Cockpit takes it. It is kept across launches,
//  sent in the order it was tapped, once per thread and action, and the row says *Not sent yet* while it waits. There
//  is no expiry (Larry, 2026-11-30): the Cockpit answers ok to an action that is already done, so a late send changes
//  nothing. The app hands in the transport and where the list is saved, so a host test can step both.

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

  public init(thread: String, id: String, label: String, queuedAt: Int64) {
    self.thread = thread
    self.id = id
    self.label = label
    self.queuedAt = queuedAt
  }
}

@MainActor
public final class ChatActionQueue {
  /// `POST` the request; the answer's body and HTTP status (nil when it wasn't HTTP).
  public typealias Transport = @MainActor (URLRequest) async throws -> (Data, Int?)
  /// Keeps the list across launches.
  public typealias Save = @MainActor ([ChatPendingAction]) -> Void
  public typealias Log = @MainActor ([String: any Sendable]) -> Void

  /// What one pass of sending came to.
  public struct Report: Equatable, Sendable {
    public var sent: [ChatPendingAction] = []
    /// Ones the Cockpit said were wrong (a 4xx other than a timeout or too-many): never sent again.
    public var refused: [ChatPendingAction] = []
    /// Still waiting, because the Cockpit couldn't be reached or answered with a server error.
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

  /// Adds a tapped `post` action; tapping it again while it waits adds nothing. Returns whether it was added.
  @discardableResult
  public func add(_ action: ChatThreadAction, thread: String, nowMs: Int64) -> Bool {
    guard action.kind == .post, !pending.contains(where: { $0.thread == thread && $0.id == action.id }) else {
      return false
    }
    pending.append(ChatPendingAction(thread: thread, id: action.id, label: action.label, queuedAt: nowMs))
    save(pending)
    log(["action": "thread_action_queued", "thread": thread, "id": action.id, "waiting": pending.count])
    return true
  }

  /// Sends what waits, oldest first; stops at the first one the Cockpit can't take now and keeps it and the rest.
  /// A pass already running makes this one return at once with nothing sent.
  public func send(why: String) async -> Report {
    var report = Report()
    guard !sending, !pending.isEmpty else {
      report.waiting = pending.count
      return report
    }
    sending = true
    defer { sending = false }
    while let next = pending.first {
      let outcome = await post(next)
      switch outcome {
      case .taken:
        report.sent.append(next)
      case .refused:
        report.refused.append(next)
      case .later(let reason):
        report.waiting = pending.count
        log([
          "action": "thread_action_waiting", "thread": next.thread, "id": next.id, "reason": reason,
          "waiting": pending.count, "why": why,
        ])
        return report
      }
      pending.removeFirst()
      save(pending)
      log([
        "action": outcome == .taken ? "thread_action_sent" : "thread_action_refused", "thread": next.thread,
        "id": next.id, "waited_ms": max(0, Self.nowMs - next.queuedAt), "why": why,
      ])
    }
    return report
  }

  enum Outcome: Equatable {
    case taken, refused
    case later(String)
  }

  private func post(_ action: ChatPendingAction) async -> Outcome {
    do {
      let request = try ChatWire.actionRequest(action.thread, action: action.id, cockpit: cockpit)
      let (_, status) = try await transport(request)
      return Self.outcome(status: status)
    } catch {
      return .later(error.localizedDescription)
    }
  }

  /// 2xx is taken. A 4xx says the action itself is wrong, except a timeout or too-many, which are worth a later try;
  /// anything else, or no HTTP answer, waits.
  static func outcome(status: Int?) -> Outcome {
    guard let status else { return .later("no HTTP answer") }
    switch status {
    case 200..<300: return .taken
    case 408, 429: return .later("HTTP \(status)")
    case 400..<500: return .refused
    default: return .later("HTTP \(status)")
    }
  }

  static var nowMs: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
}
