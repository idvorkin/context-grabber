//  The chat wire's HTTP requests, kept out of ChatWireKit so that module builds for WebAssembly, whose Foundation has
//  no URLRequest (spec 2026-11-22-board-rules-on-the-web-design.md). Same types, same calls: these are extensions, and
//  ContextCore re-exports ChatWireKit, so callers are unchanged.

import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

extension ChatWire {
  public static func listRequest(cockpit: String) throws -> URLRequest {
    try get(cockpit, "/chat")
  }

  public static func threadRequest(_ key: String, cockpit: String) throws -> URLRequest {
    try get(cockpit, "/chat/" + encode(key))
  }

  /// `upTo`: the `ts` of the newest message shown, exactly as the Cockpit sent it; only replies at or before it are
  /// marked read (cockpit a83be8a). Nil marks the whole thread.
  public static func seenRequest(_ key: String, upTo: String? = nil, cockpit: String) throws -> URLRequest {
    guard let base = URL(string: cockpit) else { throw URLError(.badURL) }
    var request = URLRequest(url: base.appendingPathComponent("chat-seen"))
    request.httpMethod = "POST"
    request.timeoutInterval = 15
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(CockpitPage.origin(of: base), forHTTPHeaderField: "Origin")
    var body = ["thread": key]
    body["up_to"] = upTo
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    return request
  }

  /// `POST /chat/<key>/archive` or `/unarchive` (#589, cockpit f94feae); the body is ignored, but the Cockpit's
  /// write boundary answers 415 to a POST that isn't `application/json`, an empty one included.
  public static func archiveRequest(_ key: String, archive: Bool, cockpit: String) throws -> URLRequest {
    guard let base = URL(string: cockpit),
      let url = URL(
        string: cockpit.trimmingSuffix("/") + "/chat/" + encode(key) + (archive ? "/archive" : "/unarchive"))
    else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.timeoutInterval = 15
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(CockpitPage.origin(of: base), forHTTPHeaderField: "Origin")
    return request
  }

  /// Story 1707: the pieces this build draws, sent on the chat's reads so the Cockpit can keep an older build to what
  /// it knows. `X-Grabber-Pieces: chips,actions;build=<sha>`.
  public static let piecesHeader = "X-Grabber-Pieces"
  public static let pieces = "chips,actions"

  public static func piecesValue(_ build: AppBuild) -> String {
    build.sha.isEmpty ? pieces : pieces + ";build=" + build.sha
  }

  /// Story 1708: `POST /chat/<key>/action {"id": …, "seen": …}`, one of the thread's described actions (the Cockpit's
  /// story 362). `seen` is the newest message the row showed, when it knew one: an action that lands after a newer
  /// message is answered `changed: false` rather than done. The Cockpit answers ok to one already done, so a resend
  /// after being offline changes nothing.
  public static func actionRequest(_ key: String, action: String, seen: String? = nil, cockpit: String) throws
    -> URLRequest
  {
    guard let base = URL(string: cockpit),
      let url = URL(string: cockpit.trimmingSuffix("/") + "/chat/" + encode(key) + "/action")
    else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.timeoutInterval = 15
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(CockpitPage.origin(of: base), forHTTPHeaderField: "Origin")
    var body = ["id": action]
    if let seen, !seen.isEmpty { body["seen"] = seen }
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    return request
  }

  public static func get(_ cockpit: String, _ path: String) throws -> URLRequest {
    guard let url = URL(string: cockpit.trimmingSuffix("/") + path) else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.timeoutInterval = 15
    request.cachePolicy = .reloadIgnoringLocalCacheData
    return request
  }
}

extension ChatDecisions {
  public typealias Transport = ChatMove.Transport

  /// Whether a verb's answer settles it: the Cockpit's own JSON, or a plain refusal (4xx but a timeout). A gateway's
  /// page, or any other body, leaves it open whether the verb landed.
  public static func settles(status: Int?, body: Data) -> Bool {
    guard let status else { return false }
    if (400..<500).contains(status) { return status != 408 }
    let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any]
    return json?["ok"] is Bool
  }

  /// Whether a send that threw never reached the Cockpit: no connection was made.
  public static func neverSent(_ error: Error) -> Bool {
    switch (error as? URLError)?.code {
    case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed:
      return true
    default: return false
    }
  }

  public static func listRequest(cockpit: String) throws -> URLRequest {
    guard URL(string: cockpit)?.host != nil else { throw URLError(.badURL) }
    return try ChatWire.get(cockpit, "/asks")
  }

  /// `build` says which build sent it, on every verb (story 1134).
  public static func request(_ verb: Verb, ask: ChatAsk, cockpit: String, build: AppBuild = .current) throws
    -> URLRequest
  {
    switch verb {
    case .answer(let option) where isOther(option): throw NotSent.ownAnswerLabel
    case .ownWords(let words) where !canSend(words: words): throw NotSent.noWords
    default: break
    }
    let path: String
    let body: [String: Any]
    switch verb {
    case .answer(let option):
      // What the Cockpit's own card sends for an option with no note (`submit()` in its index.html).
      path = "/act"
      body = [
        "id": ask.id, "action": "respond", "response": "DECISION: \(option.label)", "base_updated_at": ask.updatedAt,
      ]
      .merging(postToChat) { a, _ in a }
    case .ownWords(let words):
      // The Inbox's free-text answer (`submit()` in its index.html): DECISION: and the words.
      path = "/act"
      let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
      body = ["id": ask.id, "action": "respond", "response": "DECISION: \(words)", "base_updated_at": ask.updatedAt]
        .merging(postToChat) { a, _ in a }
    case .snooze(let preset):
      path = "/snooze"
      body = ["id": ask.id, "preset": preset.rawValue]
    case .close(let reason):
      path = "/close"
      body = [
        "id": ask.id, "action": "close", "reason": reason.trimmingCharacters(in: .whitespaces),
        "base_updated_at": ask.updatedAt,
      ]
      .merging(postToChat) { a, _ in a }
    case .abandon(let reason):
      path = "/close"
      body = ["id": ask.id, "action": "abandon", "reason": reason ?? "", "base_updated_at": ask.updatedAt]
        .merging(postToChat) { a, _ in a }
    }
    guard let base = URL(string: cockpit), base.host != nil, let url = URL(string: cockpit.trimmingSuffix("/") + path)
    else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.timeoutInterval = 15
    // The write boundary answers 415 to a POST that isn't JSON, and refuses one from a foreign origin.
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(CockpitPage.origin(of: base), forHTTPHeaderField: "Origin")
    request.httpBody = try JSONSerialization.data(withJSONObject: build.stamp(body))
    return request
  }

  public static func run(_ verb: Verb, ask: ChatAsk, cockpit: String, transport: Transport) async -> Outcome {
    do {
      let (data, status) = try await transport(try request(verb, ask: ask, cockpit: cockpit))
      return outcome(status: status, body: data)
    } catch {
      return outcome(status: nil, body: nil, error: error.localizedDescription)
    }
  }
}

extension ChatMove {
  /// `POST` the request; the answer's body and HTTP status (nil when it wasn't HTTP).
  public typealias Transport = @MainActor (URLRequest) async throws -> (Data, Int?)

  public static func request(thread: String, message: String, cockpit: String) throws -> URLRequest {
    guard let url = URL(string: cockpit.trimmingSuffix("/") + "/chat/move"), let base = URL(string: cockpit) else {
      throw URLError(.badURL)
    }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.timeoutInterval = 15
    // The Cockpit's write boundary answers 415 to a POST that isn't JSON, and refuses one from a foreign origin.
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(CockpitPage.origin(of: base), forHTTPHeaderField: "Origin")
    request.httpBody = try JSONSerialization.data(withJSONObject: ["thread": thread, "message_id": message])
    return request
  }

  /// One move, start to answer.
  public static func run(thread: String, message: String, cockpit: String, transport: Transport) async -> Outcome {
    do {
      let (data, status) = try await transport(try request(thread: thread, message: message, cockpit: cockpit))
      return outcome(status: status, body: data)
    } catch {
      return outcome(status: nil, body: nil, error: error.localizedDescription)
    }
  }
}

extension ChatSiteNames {
  /// GET /link-labels on the chat's Cockpit (story 1135).
  public static func request(cockpit: String) throws -> URLRequest { try ChatWire.get(cockpit, path) }
}
