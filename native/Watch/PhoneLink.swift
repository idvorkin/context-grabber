//  #1599, stories 1717, 1721 and 1737: the watch's link to the Cockpit. Every request goes through `WatchRoute`,
//  using the phone in slice 1; the last good answer is kept so the wrist still shows what it had and says why.
//  Each request logs its path, never content.

import Foundation
import Observation
import WatchConnectivity
import WatchRelayKit
import os

@MainActor
@Observable
final class PhoneLink: NSObject {
  var threads: [WatchThread] { snapshot?.threads ?? [] }
  var updatedAt: Date? { snapshot?.updatedAt }
  /// Why the last refresh didn't land, said under the list; nil after one that did.
  private(set) var problem: String?
  private(set) var loading = false

  private struct Snapshot: Codable {
    let threads: [WatchThread]
    let updatedAt: Date
  }

  private static let cache = URL.cachesDirectory.appending(path: "watch-chats.json")
  private var snapshot: Snapshot? = PhoneLink.cachedSnapshot()
  private var refreshID = 0
  private let log = Logger(subsystem: "com.idvorkin.grabbernative.watchkitapp", category: "route")

  override init() {
    super.init()
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func refresh() async {
    refreshID += 1
    let id = refreshID
    loading = true
    let routed = await send(.threads)
    guard id == refreshID else { return }
    loading = false
    guard !Task.isCancelled else { return }
    switch routed.reply {
    case .threads(let rows):
      let fresh = Snapshot(threads: rows, updatedAt: Date())
      snapshot = fresh
      problem = nil
      if let data = try? JSONEncoder().encode(fresh) {
        try? data.write(to: Self.cache, options: [.atomic, .completeFileProtection])
      }
    case .failed(let reason):
      problem = reason
    case .unavailable:
      problem = routed.line
    }
  }

  /// One request, by whichever way answers; never throws.
  private func send(_ request: WatchRequest) async -> WatchRouted {
    let route = WatchRoute(relay: RelayTransport(), direct: nil)
    let routed = await route.send(request)
    let ok: Bool = { if case .threads = routed.reply { return true } else { return false } }()
    let tried = routed.tried.map(\.rawValue).joined(separator: ",")
    let missed = routed.misses.map { "\($0.key.rawValue)=\($0.value.rawValue)" }.sorted().joined(separator: ",")
    log.info(
      "request \(request.kind, privacy: .public) path \(routed.path.rawValue, privacy: .public) tried \(tried, privacy: .public) missed \(missed, privacy: .public) ok \(ok)"
    )
    return routed
  }

  private static func cachedSnapshot() -> Snapshot? {
    guard let data = try? Data(contentsOf: cache) else { return nil }
    return try? JSONDecoder().decode(Snapshot.self, from: data)
  }
}

extension PhoneLink: WCSessionDelegate {
  nonisolated func session(
    _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
  ) {
    guard state == .activated else { return }
    Task { @MainActor in await self.refresh() }
  }

  nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
    guard session.isReachable else { return }
    Task { @MainActor in await self.refresh() }
  }
}
