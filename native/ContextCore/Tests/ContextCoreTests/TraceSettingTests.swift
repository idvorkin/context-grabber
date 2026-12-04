import XCTest

@testable import ContextCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Stories 1920, 1921.
final class TraceSettingTests: XCTestCase {
  func testIgorsBuildStartsWithItsAddressAndAClearedOneStaysCleared() {
    let built = "https://collector.example/v1/traces"
    XCTAssertEqual(TraceSetting.address(saved: nil, built: built), built)
    XCTAssertEqual(TraceSetting.address(saved: "", built: built), "")
    XCTAssertEqual(TraceSetting.address(saved: "", built: "https://next.example/"), "", "an update changes nothing")
    XCTAssertEqual(TraceSetting.address(saved: " https://mine.example/ ", built: built), "https://mine.example/")
    XCTAssertEqual(TraceSetting.address(saved: nil, built: nil), "")
  }

  func testOnlyAnAddressThatCanBeUsedIsOn() {
    for off in ["", "  "] { XCTAssertEqual(TraceSetting.state(off), .off) }
    for on in ["https://collector.example:1234/v1/traces", "http://127.0.0.1:4318/v1/traces"] {
      XCTAssertEqual(TraceSetting.state(on), .on, on)
    }
    for wrong in ["http://collector.example/", "collector.example", "https://", "https://me:pw@collector.example/"] {
      XCTAssertEqual(TraceSetting.state(wrong), .wrong, wrong)
    }
  }

  func testATestBuildSendsOnlyToTheCollectorItsLaunchNames() {
    let setting = "https://collector.example/v1/traces"
    let test = "http://127.0.0.1:4318/v1/traces"
    XCTAssertEqual(TraceSetting.collector(hook: nil, testBuild: false, setting: setting), setting, "the phone")
    XCTAssertEqual(TraceSetting.collector(hook: nil, testBuild: true, setting: setting), "", "a simulator or Mac build")
    XCTAssertEqual(TraceSetting.collector(hook: test, testBuild: true, setting: setting), test)
  }

  func testOnlyAListReadIgorWaitsForIsTimed() {
    for waited in ["launch", "open", "pull", "retry"] {
      XCTAssertEqual(TraceStep.listRead(reason: waited), .chatList, waited)
    }
    for unseen in ["sent", "foreground", "thread_action", "thread_closed", "moved", "unarchive", ""] {
      XCTAssertNil(TraceStep.listRead(reason: unseen), unseen)
    }
  }

  func testOnlyTheMessageAndItsFileAreTimedOnTheWayOut() throws {
    for cockpit in ["https://cockpit.example", "https://cockpit.example/", "https://cockpit.example:8443/larry"] {
      let item = InboxItem(kind: .text, sharedAt: 0, text: "hello")
      XCTAssertEqual(
        try TraceStep.sending(ChatSend.messageRequest(item, attachment: nil, cockpit: cockpit), cockpit: cockpit),
        .chatSend, cockpit)
      var reply = item
      reply.thread = "a-thread"
      XCTAssertEqual(
        try TraceStep.sending(ChatSend.messageRequest(reply, attachment: nil, cockpit: cockpit), cockpit: cockpit),
        .chatSend, cockpit)
      XCTAssertEqual(
        try TraceStep.sending(
          ChatSend.uploadRequest(image: Data([0xFF, 0xD8, 0xFF]), cockpit: cockpit), cockpit: cockpit), .upload, cockpit
      )
      XCTAssertEqual(
        try TraceStep.sending(
          ChatSend.uploadRequest(file: Data("x".utf8), name: "a.pdf", cockpit: cockpit), cockpit: cockpit), .upload,
        cockpit)
    }
    func post(_ address: String) -> URLRequest {
      var request = URLRequest(url: URL(string: address)!)
      request.httpMethod = "POST"
      return request
    }
    let cockpit = "https://cockpit.example"
    for other in [
      "https://cockpit.example/whiteboard/strokes", "https://cockpit.example/chats", "https://elsewhere.example/chat",
      "http://cockpit.example/chat", "https://cockpit.example:444/chat",
    ] {
      XCTAssertNil(TraceStep.sending(post(other), cockpit: cockpit), other)
    }
    XCTAssertNil(TraceStep.sending(URLRequest(url: URL(string: "https://cockpit.example/chat")!), cockpit: cockpit))
  }
}
