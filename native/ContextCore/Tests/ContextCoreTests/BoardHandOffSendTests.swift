import XCTest

@testable import ContextCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Story 1773 (context-grabber-dpzj): a whiteboard picture handed to Larry, its upload and then its message.
final class BoardHandOffSendTests: XCTestCase {
  private let cockpit = "https://cockpit.test"
  private let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0])

  private func answer(_ request: URLRequest, _ status: Int, _ body: String) -> (Data, URLResponse) {
    (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
  }

  func testARedirectedUploadSendsNoMessageAndWaits() async throws {
    let messages = Counter()
    let sent = try await BoardHandOffSend.deliver(
      jpeg, cockpit: cockpit,
      upload: { request, body in
        XCTAssertEqual(request.url?.path, "/attachments")
        XCTAssertEqual(body, .bytes(self.jpeg))
        XCTAssertNil(request.httpBody, "the bytes go as the upload's body, not the request's")
        return self.answer(request, 307, "")
      },
      message: { _ in
        await messages.add()
        throw URLError(.cancelled)
      })
    XCTAssertEqual(sent.status, 307)
    guard case .retry(let reason) = sent.outcome else { return XCTFail("\(sent.outcome)") }
    XCTAssertTrue(reason.hasPrefix("image upload:"), reason)
    XCTAssertTrue(reason.contains("pointed the upload elsewhere"), reason)
    let count = await messages.count
    XCTAssertEqual(count, 0, "no message follows")
  }

  func testARefusedUploadSendsNoMessage() async throws {
    let sent = try await BoardHandOffSend.deliver(
      jpeg, cockpit: cockpit,
      upload: { request, _ in self.answer(request, 400, #"{"ok": false, "error": "image too large"}"#) },
      message: { _ in
        XCTFail("no message after a refused upload")
        throw URLError(.cancelled)
      })
    XCTAssertEqual(sent.outcome, .refused(status: 400, reason: "image too large"))
    XCTAssertEqual(sent.status, 400)
  }

  func testARefNamesTheMessageAndItsAnswerSettlesTheHandOff() async throws {
    let refs = Refs()
    let sent = try await BoardHandOffSend.deliver(
      jpeg, cockpit: cockpit,
      upload: { request, _ in self.answer(request, 200, #"{"ok": true, "ref": "2026-12-04/abc.jpg"}"#) },
      message: { ref in
        await refs.add(ref)
        let request = URLRequest(url: URL(string: "https://cockpit.test/chat")!)
        return self.answer(request, 200, #"{"ok": true, "thread": "igor2-88g.9"}"#)
      })
    let seen = await refs.all
    XCTAssertEqual(seen, ["2026-12-04/abc.jpg"])
    XCTAssertEqual(sent.outcome, .sent(thread: "igor2-88g.9", duplicate: false))
    XCTAssertEqual(sent.status, 200)
  }

  /// The result carries the message's status, not the upload's: a Cockpit that takes the picture and then fails the
  /// message is away (5xx), and the board waits rather than filing at once.
  func testAMessageThatFailsAfterAGoodUploadWaitsWithTheMessagesStatus() async throws {
    let sent = try await BoardHandOffSend.deliver(
      jpeg, cockpit: cockpit,
      upload: { request, _ in self.answer(request, 200, #"{"ok": true, "ref": "2026-12-04/abc.jpg"}"#) },
      message: { _ in
        let request = URLRequest(url: URL(string: "https://cockpit.test/chat")!)
        return self.answer(request, 503, #"{"ok": false, "error": "down"}"#)
      })
    XCTAssertEqual(sent.status, 503)
    guard case .retry = sent.outcome else { return XCTFail("\(sent.outcome)") }
    XCTAssertEqual(CockpitOutage.kind(status: try XCTUnwrap(sent.status)), .away)
  }

  private actor Counter {
    var count = 0
    func add() { count += 1 }
  }

  private actor Refs {
    var all: [String] = []
    func add(_ ref: String) { all.append(ref) }
  }
}
