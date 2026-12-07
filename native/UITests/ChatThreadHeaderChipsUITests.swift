//  Story 1798 (context-grabber-p5s4) on the simulator, against the fake Cockpit (scripts/native/test-chat-ui.sh starts
//  it): an open chat shows its row's chips under its title, in the Cockpit's order, and a chat with none shows no chip
//  line. Decoding and a read's changes are host tests (`ChatThreadHeaderChipsTests`).

import XCTest

final class ChatThreadHeaderChipsUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  private func open(_ key: String) throws -> XCUIApplication {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launchEnvironment["GRABBER_LINK"] = "grabbernative://chat?thread=\(key)"
    app.launch()
    return app
  }

  func testAChatWithChipsShowsThemUnderItsTitle() throws {
    let app = try open("igor2-88g.1707")
    let line = app.otherElements["chat-thread-chips"]
    XCTAssertTrue(line.appears(within: 20), app.debugDescription)
    let chips = line.descendants(matching: .any).matching(identifier: "chat-thread-chip")
    XCTAssertEqual(chips.count, 2, app.debugDescription)
    XCTAssertTrue(chips.element(boundBy: 0).label.contains("Page"), chips.element(boundBy: 0).label)
    XCTAssertTrue(chips.element(boundBy: 1).label.contains("ig-mbp-home"), chips.element(boundBy: 1).label)
  }

  func testAChatWithNoChipsShowsNoChipLine() throws {
    let app = try open("igor2-88g.900")
    XCTAssertTrue(app.navigationBars["Should the phone chat poll?"].appears(within: 20), app.debugDescription)
    XCTAssertFalse(app.otherElements["chat-thread-chips"].waitForExistence(timeout: 3), app.debugDescription)
  }
}
