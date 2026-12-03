//  Stories 1920–1923: where traces go and which of the app's requests are timed. The sending is BugKitTracing's.

import Foundation

/// The trace collector's address: what Igor set, else what his own build came with. An address he cleared stays
/// cleared, so nothing saved (nil) and an empty one differ.
public enum TraceSetting {
  public enum State: Equatable, Sendable { case off, on, wrong }

  public static func address(saved: String?, built: String?) -> String {
    (saved ?? built ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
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

  /// What an item on its way to Larry is: the message, or the file before it.
  public static func sending(method: String?, path: String?) -> TraceStep? {
    guard method == "POST", let path else { return nil }
    if path == "/attachments" { return .upload }
    // A new chat is /chat; a message in one is /chat/<key>.
    return path == "/chat" || path.hasPrefix("/chat/") ? .chatSend : nil
  }
}
