//  Bead context-grabber-6o0h, stories 2031–2032 (chat spec, *Only to the Cockpit*): every request to the Cockpit is
//  answered as the Cockpit answered it. A redirect comes back as itself, its 3xx status, and is never followed, so what
//  Igor wrote never goes on to another address. File uploads have their own (InboxSend); this is the rest.

import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// A Cockpit answer that pointed elsewhere and was not followed. Its description, for the copyable error, names where
/// it pointed so a wrong address is plain (Larry, 2026-12-04); the session log never keeps that (`scrubbed`).
public struct CockpitRedirect: LocalizedError, CustomStringConvertible, CustomDebugStringConvertible, Equatable,
  Sendable
{
  public let status: Int
  /// The answer's Location, as it came; nil when it named none.
  public let location: String?

  public init(status: Int, location: String?) {
    self.status = status
    self.location = location
  }

  /// The redirect in this answer, if it was one. A 304 is an unchanged answer, not a redirect.
  public init?(_ response: URLResponse) {
    guard let http = response as? HTTPURLResponse, (300..<400).contains(http.statusCode), http.statusCode != 304
    else { return nil }
    self.init(status: http.statusCode, location: http.value(forHTTPHeaderField: "Location"))
  }

  public var errorDescription: String? {
    "the Cockpit answered HTTP \(status), pointing to \(location ?? "no address"); Grabber did not follow it"
  }

  /// Interpolated or described, it reads as its copyable error, so the log's scrub finds it.
  public var description: String { errorDescription ?? "" }
  public var debugDescription: String { description }

  /// The text without where a redirect pointed: what the session log keeps. Only this error's own wording changes
  /// (the 3xx, "pointing to", where, "did not follow it"); any other address or link in the line stays.
  public static func scrubbed(_ text: String) -> String {
    let head = "the Cockpit answered HTTP 3"
    let lead = ", pointing to "
    let tail = "; Grabber did not follow it"
    guard text.contains(tail) else { return text }
    var out = ""
    var rest = Substring(text)
    while let start = rest.range(of: head) {
      let status = rest.index(start.upperBound, offsetBy: 2, limitedBy: rest.endIndex) ?? rest.endIndex
      let digits = rest[start.upperBound..<status]
      guard digits.count == 2, digits.allSatisfy(\.isNumber), rest[status...].hasPrefix(lead),
        let stop = rest[status...].range(of: tail)
      else {
        out += rest[..<start.upperBound]
        rest = rest[start.upperBound...]
        continue
      }
      out += rest[..<status] + ", pointing elsewhere"
      rest = rest[stop.lowerBound...]
    }
    return out + rest
  }

  /// Every string in a log line's fields, scrubbed, nested ones too.
  public static func scrubbed(_ fields: [String: Any]) -> [String: Any] {
    fields.mapValues(scrubbed(value:))
  }

  private static func scrubbed(value: Any) -> Any {
    switch value {
    case let text as String: return scrubbed(text)
    case let nested as [String: Any]: return scrubbed(nested)
    case let list as [Any]: return list.map(scrubbed(value:))
    default: return value
    }
  }
}

#if canImport(Darwin)
  public enum CockpitFetch {
    /// The request, through the shared session (so a stand-in Cockpit registered for previews still answers it), with
    /// no redirect followed.
    public static func data(for request: URLRequest) async throws -> (Data, URLResponse) {
      try await URLSession.shared.data(for: request, delegate: CockpitRedirectRefusal())
    }

    /// A read of a Cockpit address, such as a picture or a file in a chat, with no redirect followed.
    public static func data(from url: URL) async throws -> (Data, URLResponse) {
      try await URLSession.shared.data(from: url, delegate: CockpitRedirectRefusal())
    }
  }

  /// A task's delegate that follows no redirect: the 3xx is the answer. Open, so a delegate that also watches the
  /// upload (the board's turn) refuses redirects as well.
  open class CockpitRedirectRefusal: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    public override init() { super.init() }

    public func urlSession(
      _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
      newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
      completionHandler(nil)
    }
  }
#endif
