import XCTest

@testable import ContextCore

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

  func testOnlyTheMessageAndItsFileAreTimedOnTheWayOut() {
    XCTAssertEqual(TraceStep.sending(method: "POST", path: "/chat"), .chatSend)
    XCTAssertEqual(TraceStep.sending(method: "POST", path: "/chat/a-thread"), .chatSend)
    XCTAssertEqual(TraceStep.sending(method: "POST", path: "/attachments"), .upload)
    for path in ["/whiteboard/strokes", "/chats", "/", nil] {
      XCTAssertNil(TraceStep.sending(method: "POST", path: path))
    }
    XCTAssertNil(TraceStep.sending(method: "GET", path: "/chat"))
  }
}
