//  Bead context-grabber-6o0h, stories 2031–2032 (chat spec, *Only to the Cockpit*): the one way the app asks the
//  Cockpit. A redirect is never followed (`CockpitFetch`): it is thrown as a `CockpitRedirect`, whose copyable error
//  names where it pointed, and logged with the method and status only. The session log scrubs where it pointed from
//  every line (SessionLog), so a failure that logs its reason doesn't keep it either. File uploads have their own.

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

  /// Throws the answer if it was a redirect refused, once logged; also for a request sent with its own delegate.
  static func check(_ response: URLResponse, method: String) throws {
    guard let redirect = CockpitRedirect(response) else { return }
    log.get()?.event("error", ["where": "cockpit_redirect", "method": method, "status": redirect.status])
    throw redirect
  }

  private final class Holder: @unchecked Sendable {
    private let lock = NSLock()
    private var log: SessionLog?
    func set(_ log: SessionLog) { lock.withLock { self.log = log } }
    func get() -> SessionLog? { lock.withLock { log } }
  }
}
