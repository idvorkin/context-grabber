//  Bead context-grabber-6o0h, stories 2031–2032 (chat spec, *Only to the Cockpit*): the one way the app asks the
//  Cockpit. A redirect is never followed (`CockpitFetch`): it is thrown as a `CockpitRedirect`, whose copyable error
//  names where it pointed, and logged with the method and status only, once per spell. The session log scrubs where
//  it pointed from every line (SessionLog), so a failure that logs its reason doesn't keep it either. File uploads
//  have their own.

import ContextCore
import Foundation

enum CockpitHTTP {
  private static let log = Holder()

  /// At launch: where a refused redirect is written.
  static func logRefusals(to log: SessionLog) { self.log.set(log) }

  static func data(for request: URLRequest) async throws -> (Data, URLResponse) {
    let answer = try await CockpitFetch.data(for: request)
    try check(answer.1, method: request.httpMethod ?? "GET")
    return answer
  }

  /// A read of a Cockpit address: a chat's picture or file.
  static func data(from url: URL) async throws -> (Data, URLResponse) {
    let answer = try await CockpitFetch.data(from: url)
    try check(answer.1, method: "GET")
    return answer
  }

  /// Throws the answer if it was a redirect refused, logged once per spell; also for a request with its own delegate.
  static func check(_ response: URLResponse, method: String) throws {
    guard let redirect = CockpitRedirect(response) else {
      log.endSpell()
      return
    }
    if let sessionLog = log.startSpell("\(method) \(redirect.status)") {
      sessionLog.event("error", ["where": "cockpit_redirect", "method": method, "status": redirect.status])
    }
    throw redirect
  }

  private final class Holder: @unchecked Sendable {
    private let lock = NSLock()
    private var log: SessionLog?
    private var spell: String?
    func set(_ log: SessionLog) { lock.withLock { self.log = log } }

    /// The log, if this refusal starts a spell: the first for its method and status since a request that wasn't one.
    func startSpell(_ key: String) -> SessionLog? {
      lock.withLock {
        guard spell != key else { return nil }
        spell = key
        return log
      }
    }

    func endSpell() { lock.withLock { spell = nil } }
  }
}
