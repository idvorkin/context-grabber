//  #1599, stories 1717, 1721 and 1737: the watch's link to the Cockpit. Every request goes through `WatchRoute`,
//  direct first when the phone has handed over an endpoint, else through the phone; the last good answer is kept, so
//  with neither way working the wrist still shows what it had and says why. Each request logs its path, never content.

import Foundation
import Observation
import os
import WatchConnectivity
import WatchRelayKit

@MainActor
@Observable
final class PhoneLink: NSObject {
  private(set) var threads: [WatchThread] = PhoneLink.cachedThreads()
  private(set) var updatedAt: Date? = UserDefaults.standard.object(forKey: PhoneLink.updatedKey) as? Date
  /// Why the last refresh didn't land, said under the list; nil after one that did.
  private(set) var problem: String?
  private(set) var loading = false

  /// The direct endpoint the phone synced (application context); nil until Igor has one.
  private(set) var direct: WatchDirectConfig?
  private let log = Logger(subsystem: "com.idvorkin.grabbernative.watchkitapp", category: "route")
  private static let threadsKey = "watchThreads"
  private static let updatedKey = "watchThreadsUpdated"

  override init() {
    super.init()
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func refresh() async {
    loading = true
    defer { loading = false }
    let routed = await send(.threads)
    switch routed.reply {
    case .threads(let rows):
      threads = rows
      updatedAt = Date()
      problem = nil
      UserDefaults.standard.set(try? JSONEncoder().encode(rows), forKey: Self.threadsKey)
      UserDefaults.standard.set(updatedAt, forKey: Self.updatedKey)
    case .failed(let reason):
      problem = reason
    case .unavailable:
      problem = routed.line
    }
  }

  /// One request, by whichever way answers; never throws.
  private func send(_ request: WatchRequest) async -> WatchRouted {
    let route = WatchRoute(relay: RelayTransport(), direct: direct.map { DirectTransport(config: $0) })
    let routed = await route.send(request)
    let ok: Bool = { if case .threads = routed.reply { return true } else { return false } }()
    let tried = routed.tried.map(\.rawValue).joined(separator: ",")
    let missed = routed.misses.map { "\($0.key.rawValue)=\($0.value.kind.rawValue)" }.sorted().joined(separator: ",")
    log.info("request \(request.kind, privacy: .public) path \(routed.path.rawValue, privacy: .public) tried \(tried, privacy: .public) missed \(missed, privacy: .public) ok \(ok)")
    return routed
  }

  fileprivate func adopt(_ context: [String: Any]) {
    direct = (context[WatchDirectConfig.contextKey] as? Data).flatMap {
      try? JSONDecoder().decode(WatchDirectConfig.self, from: $0)
    }
  }

  private static func cachedThreads() -> [WatchThread] {
    UserDefaults.standard.data(forKey: threadsKey).flatMap { try? JSONDecoder().decode([WatchThread].self, from: $0) }
      ?? []
  }
}

extension PhoneLink: WCSessionDelegate {
  nonisolated func session(
    _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
  ) {
    guard state == .activated else { return }
    let context = session.receivedApplicationContext
    nonisolated(unsafe) let sent = context
    Task { @MainActor in
      self.adopt(sent)
      await self.refresh()
    }
  }

  nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    nonisolated(unsafe) let sent = context
    Task { @MainActor in self.adopt(sent) }
  }

  nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
    guard session.isReachable else { return }
    Task { @MainActor in await self.refresh() }
  }
}
