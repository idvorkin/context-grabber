//  Stories 1920–1923: where traces go and which of the app's requests are timed. The sending is BugKitTracing's.

import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// The trace collector's address: what Igor set, else the Cockpit's own host on port 8318 (bead context-grabber-9q7x).
/// An address he cleared stays cleared, so nothing saved (nil) and an empty one differ.
public enum TraceSetting {
  public enum State: Equatable, Sendable { case off, on, wrong }

  /// Where the Cockpit's machine serves the collector's OTLP/HTTP intake.
  public static let collectorPort = 8318

  public static func address(saved: String?, cockpit: String) -> String {
    (saved ?? defaultAddress(cockpit: cockpit)).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// The Cockpit's host with its port swapped: empty when there is no https Cockpit to derive it from, or only the
  /// `.invalid` one a simulator gets.
  public static func defaultAddress(cockpit: String) -> String {
    guard let url = URL(string: cockpit.trimmingCharacters(in: .whitespacesAndNewlines)),
      url.scheme?.lowercased() == "https", let host = url.host?.lowercased(), !host.isEmpty,
      !host.hasSuffix(".invalid")
    else { return "" }
    var parts = URLComponents()
    parts.scheme = "https"
    parts.host = host
    parts.port = collectorPort
    parts.path = "/v1/traces"
    return parts.string ?? ""
  }

  /// The collector a launch sends to. A simulator or Mac build is a test's: only an address its launch names counts.
  public static func collector(hook: String?, testBuild: Bool, setting: String) -> String {
    hook ?? (testBuild ? "" : setting)
  }

  /// What the setting will do at the next launch, by BugKitTracing's own rule: https, or http to this device.
  public static func state(_ address: String) -> State {
    let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
    if address.isEmpty { return .off }
    guard let url = URL(string: address), let host = url.host, !host.isEmpty, url.user == nil, url.password == nil
    else { return .wrong }
    switch url.scheme?.lowercased() {
    case "https": return .on
    case "http": return ["127.0.0.1", "localhost", "::1"].contains(host) ? .on : .wrong
    default: return .wrong
    }
  }
}

/// The requests that are timed. A request that is none of these goes untraced.
public enum TraceStep: Equatable, Sendable {
  case chatList, chatThread, chatSend, upload

  /// A chat list read Igor waits for is timed; the others (after a send, coming back, the watch's) are not.
  public static func listRead(reason: String) -> TraceStep? {
    ["launch", "open", "pull", "retry"].contains(reason) ? .chatList : nil
  }

  /// What an item on its way to Larry is: the message, or the file before it. The path is read under the Cockpit's
  /// own, so a Cockpit at a sub-path is timed too; a request to anywhere else is not.
  public static func sending(_ request: URLRequest, cockpit: String) -> TraceStep? {
    guard request.httpMethod == "POST", let url = request.url, let base = URL(string: cockpit),
      url.scheme?.lowercased() == base.scheme?.lowercased(), url.host?.lowercased() == base.host?.lowercased(),
      url.port == base.port
    else { return nil }
    let root = base.path.hasSuffix("/") ? String(base.path.dropLast()) : base.path
    guard url.path.hasPrefix(root) else { return nil }
    let path = String(url.path.dropFirst(root.count))
    if path == "/attachments" { return .upload }
    // A new chat is /chat; a message in one is /chat/<key>.
    return path == "/chat" || path.hasPrefix("/chat/") ? .chatSend : nil
  }
}
