//  Bead context-grabber-6o0h, stories 2031–2032: against a real HTTP server on this machine, a Cockpit answer that
//  redirects comes back as itself and the other address is never asked; the plain shared session would have gone there.

#if canImport(Network)
  import ContextCore
  import CryptoKit
  import Foundation
  import Network

  #if canImport(FoundationNetworking)
    import FoundationNetworking
  #endif
  import XCTest

  final class CockpitFetchTests: XCTestCase {
    private var server: RedirectingServer!

    override func setUp() async throws {
      server = try await RedirectingServer.start()
    }

    override func tearDown() {
      server.stop()
    }

    private func post(_ path: String) -> URLRequest {
      var request = URLRequest(url: server.url(path))
      request.httpMethod = "POST"
      request.httpBody = Data("what Igor wrote".utf8)
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      return request
    }

    func testA307ThatWouldReplayTheBodyIsAnsweredAsItselfAndNotFollowed() async throws {
      let (_, response) = try await CockpitFetch.data(for: post("/redirect/307"))
      XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 307)
      XCTAssertEqual(CockpitRedirect(response)?.status, 307)
      XCTAssertEqual(server.hits("/elsewhere"), 0, "the body never went to the other address")
      XCTAssertEqual(server.hits("/redirect/307"), 1)
    }

    func testA302IsAnsweredAsItselfAndNotFollowed() async throws {
      let (_, response) = try await CockpitFetch.data(for: post("/redirect/302"))
      XCTAssertEqual(CockpitRedirect(response)?.status, 302)
      XCTAssertEqual(server.hits("/elsewhere"), 0)
    }

    func testAWebSocketHandshakeDoesNotFollowARedirect() async throws {
      let configuration = URLSessionConfiguration.ephemeral
      configuration.timeoutIntervalForRequest = 2
      let refusal = URLSession(configuration: configuration, delegate: CockpitRedirectRefusal(), delegateQueue: nil)
      let following = URLSession(configuration: configuration)
      defer {
        refusal.invalidateAndCancel()
        following.invalidateAndCancel()
      }
      let address = server.webSocketURL("/socket/redirect")
      let blocked = refusal.webSocketTask(with: address)
      blocked.resume()
      do {
        _ = try await blocked.receive()
        XCTFail("The handshake should fail when the Cockpit redirects it")
      } catch {
        XCTAssertEqual(server.hits("/socket/redirect"), 1)
        XCTAssertEqual(server.hits("/socket/accept"), 0)
      }
      let allowed = following.webSocketTask(with: address)
      allowed.resume()
      let message = try await allowed.receive()
      guard case .string(let greeting) = message else { return XCTFail("Expected the destination's greeting") }
      XCTAssertEqual(greeting, "ok")
      XCTAssertEqual(server.hits("/socket/redirect"), 2)
      XCTAssertEqual(server.hits("/socket/accept"), 1)
    }

    func testAReadOfAnAddressDoesNotFollowEither() async throws {
      let (_, response) = try await CockpitFetch.data(from: server.url("/redirect/302"))
      XCTAssertEqual(CockpitRedirect(response)?.status, 302)
      XCTAssertEqual(server.hits("/elsewhere"), 0)
    }

    func testAPlainAnswerPassesThrough() async throws {
      let (data, response) = try await CockpitFetch.data(for: post("/ok"))
      XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
      XCTAssertNil(CockpitRedirect(response)?.status)
      XCTAssertEqual(String(decoding: data, as: UTF8.self), "ok")
    }

    /// The board's turn watches its upload with its own delegate: built on the refusal, it refuses too.
    func testADelegateBuiltOnTheRefusalRefusesToo() async throws {
      final class Watching: CockpitRedirectRefusal, @unchecked Sendable {}
      let (_, response) = try await URLSession.shared.data(for: post("/redirect/307"), delegate: Watching())
      XCTAssertEqual(CockpitRedirect(response)?.status, 307)
      XCTAssertEqual(server.hits("/elsewhere"), 0)
    }

    /// What every Cockpit request did before: the shared session follows, and a 307 sends the body on.
    func testThePlainSharedSessionWouldHaveSentTheBodyOn() async throws {
      let (_, response) = try await URLSession.shared.data(for: post("/redirect/307"))
      XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
      XCTAssertEqual(server.hits("/elsewhere"), 1)
      XCTAssertEqual(server.bodies("/elsewhere"), ["what Igor wrote"])
    }

    func testTheRefusalNamesWhereItPointedForTheCopyableError() async throws {
      let (_, response) = try await CockpitFetch.data(for: post("/redirect/307"))
      let redirect = try XCTUnwrap(CockpitRedirect(response))
      XCTAssertEqual(redirect.status, 307)
      XCTAssertEqual(redirect.location, server.url("/elsewhere").absoluteString)
      let copyable = redirect.localizedDescription
      XCTAssertTrue(copyable.contains("HTTP 307"))
      XCTAssertTrue(copyable.contains(server.url("/elsewhere").absoluteString), copyable)
    }

    func testTheLogKeepsNeitherWhereItPointedNorLosesTheRest() {
      let copyable = CockpitRedirect(status: 302, location: "https://elsewhere.example/x?y=1").localizedDescription
      let logged = CockpitRedirect.scrubbed("Could not send: \(copyable). Try again")
      XCTAssertFalse(logged.contains("elsewhere.example"), logged)
      XCTAssertTrue(logged.contains("HTTP 302, pointing elsewhere; Grabber did not follow it"), logged)
      XCTAssertTrue(logged.hasPrefix("Could not send: the Cockpit answered"))
      XCTAssertTrue(logged.hasSuffix(". Try again"))
      let fields = CockpitRedirect.scrubbed(["reason": copyable, "n": 3, "inner": ["why": [copyable]]])
      XCTAssertFalse("\(fields)".contains("elsewhere.example"))
      XCTAssertEqual(fields["n"] as? Int, 3)
      XCTAssertEqual(CockpitRedirect.scrubbed("an ordinary line; nothing here"), "an ordinary line; nothing here")
    }

    /// Other events log Cockpit routes and links for debugging: only the refusal's own wording loses its address.
    func testAnOrdinaryLineWithAnAddressKeepsIt() {
      for line in [
        "https://c-5004.squeaker-teeth.ts.net/chat/igor2-88g.900", "opened https://example.com/a?b=1; then closed",
        "the link was pointing to https://example.com/page; Igor tapped it", "the Cockpit answered HTTP 502",
        "the Cockpit answered HTTP 404, pointing to https://x.example; Grabber did not follow it",
      ] {
        XCTAssertEqual(CockpitRedirect.scrubbed(line), line)
      }
      let fields: [String: Any] = ["url": "https://c-5004.squeaker-teeth.ts.net/boards/b1", "route": "/chat/:key"]
      XCTAssertEqual(CockpitRedirect.scrubbed(fields) as NSDictionary, fields as NSDictionary)
      let both =
        "https://c-5004.squeaker-teeth.ts.net/chat: "
        + CockpitRedirect(status: 307, location: "https://elsewhere.example/").localizedDescription
      XCTAssertEqual(
        CockpitRedirect.scrubbed(both),
        "https://c-5004.squeaker-teeth.ts.net/chat: the Cockpit answered HTTP 307, pointing elsewhere; Grabber did not "
          + "follow it")
    }

    func testADescribedOrInterpolatedRefusalIsScrubbedToo() {
      let redirect = CockpitRedirect(status: 307, location: "https://elsewhere.example/x")
      let thrown: any Error = redirect
      for text in [
        "\(redirect)", String(describing: redirect), String(reflecting: redirect), "\(thrown)",
        String(describing: thrown), String(reflecting: thrown),
      ] {
        let logged = CockpitRedirect.scrubbed("enroll failed: \(text)")
        XCTAssertFalse(logged.contains("elsewhere.example"), logged)
        XCTAssertTrue(logged.contains("HTTP 307, pointing elsewhere"), logged)
      }
    }

    func testANotModifiedIsNoRedirect() {
      let unchanged = HTTPURLResponse(url: server.url("/"), statusCode: 304, httpVersion: nil, headerFields: nil)!
      XCTAssertNil(CockpitRedirect(unchanged)?.status)
    }
  }

  /// A small HTTP/1.1 server on a free local port: `/redirect/<status>` points at `/elsewhere`, `/elsewhere` and
  /// `/ok` answer 200. It counts each path's requests and keeps their bodies.
  final class RedirectingServer: @unchecked Sendable {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "redirecting-server")
    private let lock = NSLock()
    private var seen: [(path: String, body: String)] = []
    private(set) var port: UInt16 = 0

    private init(listener: NWListener) { self.listener = listener }

    static func start() async throws -> RedirectingServer {
      let parameters = NWParameters.tcp
      parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
      let server = RedirectingServer(listener: try NWListener(using: parameters))
      try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
        let once = Once(done)
        server.listener.stateUpdateHandler = { state in
          switch state {
          case .ready:
            server.port = server.listener.port?.rawValue ?? 0
            once.resume(nil)
          case .failed(let error): once.resume(error)
          default: break
          }
        }
        server.listener.newConnectionHandler = { server.serve($0) }
        server.listener.start(queue: server.queue)
      }
      return server
    }

    func url(_ path: String) -> URL { URL(string: "http://127.0.0.1:\(port)\(path)")! }
    func webSocketURL(_ path: String) -> URL { URL(string: "ws://127.0.0.1:\(port)\(path)")! }
    func stop() { listener.cancel() }
    func hits(_ path: String) -> Int { lock.withLock { seen.filter { $0.path == path }.count } }
    func bodies(_ path: String) -> [String] { lock.withLock { seen.filter { $0.path == path }.map(\.body) } }

    private func serve(_ connection: NWConnection) {
      connection.start(queue: queue)
      read(connection, Data())
    }

    private func read(_ connection: NWConnection, _ held: Data) {
      connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [self] data, _, done, error in
        var held = held
        if let data { held.append(data) }
        if let request = Request(held) {
          answer(request, on: connection)
        } else if done || error != nil {
          connection.cancel()
        } else {
          read(connection, held)
        }
      }
    }

    private func answer(_ request: Request, on connection: NWConnection) {
      lock.withLock { seen.append((request.path, request.body)) }
      let reply: String
      var frame = Data()
      if request.path == "/socket/redirect" {
        reply =
          "HTTP/1.1 307 Redirect\r\nLocation: \(webSocketURL("/socket/accept"))\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
      } else if request.path == "/socket/accept", let key = request.webSocketKey {
        let challenge = Data((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").utf8)
        let accept = Data(Insecure.SHA1.hash(data: challenge)).base64EncodedString()
        reply =
          "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: \(accept)\r\n\r\n"
        frame = Data([0x81, 0x02]) + Data("ok".utf8)
      } else if request.path.hasPrefix("/redirect/"), let status = Int(request.path.dropFirst("/redirect/".count)) {
        reply =
          "HTTP/1.1 \(status) Redirect\r\nLocation: \(url("/elsewhere"))\r\nContent-Length: 0\r\n"
          + "Connection: close\r\n\r\n"
      } else {
        reply = "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok"
      }
      connection.send(content: Data(reply.utf8) + frame, completion: .contentProcessed { _ in connection.cancel() })
    }

    private struct Request {
      let path: String
      let body: String
      let webSocketKey: String?

      /// Nil until the head and the whole body have arrived.
      init?(_ data: Data) {
        guard let end = data.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let head = String(decoding: data[..<end.lowerBound], as: UTF8.self)
        let lines = head.components(separatedBy: "\r\n")
        let parts = lines.first?.split(separator: " ") ?? []
        guard parts.count >= 2 else { return nil }
        let length =
          lines.dropFirst().compactMap { line -> Int? in
            let pair = line.split(separator: ":", maxSplits: 1)
            guard pair.count == 2, pair[0].lowercased() == "content-length" else { return nil }
            return Int(pair[1].trimmingCharacters(in: .whitespaces))
          }.first ?? 0
        let body = data[end.upperBound...]
        guard body.count >= length else { return nil }
        path = String(parts[1])
        self.body = String(decoding: body.prefix(length), as: UTF8.self)
        webSocketKey =
          lines.dropFirst().compactMap { line -> String? in
            let pair = line.split(separator: ":", maxSplits: 1)
            guard pair.count == 2, pair[0].lowercased() == "sec-websocket-key" else { return nil }
            return pair[1].trimmingCharacters(in: .whitespaces)
          }.first
      }
    }

    private final class Once: @unchecked Sendable {
      private var done: CheckedContinuation<Void, Error>?
      private let lock = NSLock()
      init(_ done: CheckedContinuation<Void, Error>) { self.done = done }
      func resume(_ error: Error?) {
        let next = lock.withLock { () -> CheckedContinuation<Void, Error>? in
          defer { done = nil }
          return done
        }
        if let error { next?.resume(throwing: error) } else { next?.resume() }
      }
    }
  }
#endif
