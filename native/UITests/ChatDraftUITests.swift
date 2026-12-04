//  Stories 1794–1797 (bead context-grabber-0gon) on the simulator, against the fake Cockpit (scripts/native/test-chat-ui.sh
//  starts it): words typed in a chat and not sent are there on coming back, in that chat only, also after the app was
//  closed, and gone once sent. Whose words are whose is `ChatDraftsTests`, on the host.

import XCTest

final class ChatDraftUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  private let thread = "igor2-88g.900"
  private let other = "igor2-88g.1268"

  /// `fresh`: no words kept from an earlier test or try.
  private func launch(fresh: Bool = true) throws -> XCUIApplication {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_DRAFTS"] = fresh ? "fresh" : "on"
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_INBOX"] = "open"
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    XCTAssertTrue(app.buttons["inbox-add"].appears(within: 20), app.debugDescription)
    return app
  }

  private func field(_ app: XCUIApplication) -> XCUIElement {
    // By its name: a field with words in it has no placeholder to find it by.
    app.textFields["chat-compose"]
  }

  private func open(_ key: String, _ app: XCUIApplication) -> XCUIElement {
    let row = app.buttons["chat-thread-\(key)"]
    XCTAssertTrue(row.appears(within: 15), app.debugDescription)
    row.tap()
    let bar = field(app)
    XCTAssertTrue(bar.appears(within: 10), app.debugDescription)
    return bar
  }

  private func back(_ app: XCUIApplication) {
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(app.buttons["inbox-add"].appears(within: 10), app.debugDescription)
  }

  /// An empty field reads its placeholder as its value.
  private func words(_ bar: XCUIElement) -> String {
    let value = (bar.value as? String) ?? ""
    return value == bar.placeholderValue ? "" : value
  }

  private func clear(_ bar: XCUIElement) {
    let count = words(bar).count
    guard count > 0 else { return }
    // At the end of the words: a tap in their middle would leave those after it.
    bar.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
    bar.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: count))
  }

  func testUnsentWordsStayInTheirOwnChatAcrossARelaunch() throws {
    var app = try launch()
    var bar = open(thread, app)
    bar.tap()
    bar.typeText("not sent yet")
    back(app)
    XCTAssertEqual(words(open(other, app)), "", "another chat's bar is empty")
    back(app)
    XCTAssertEqual(words(open(thread, app)), "not sent yet", "the words are back")

    app.terminate()
    app = try launch(fresh: false)
    bar = open(thread, app)
    XCTAssertEqual(words(bar), "not sent yet", "and after a relaunch")

    app.buttons["Send"].tap()
    XCTAssertTrue(app.staticTexts["not sent yet"].appears(within: 15), app.debugDescription)
    back(app)
    XCTAssertEqual(words(open(thread, app)), "", "sent words don't come back")
    back(app)
  }

  func testANewChatsUnsentWordsStayWithNewChats() throws {
    let app = try launch()
    app.buttons["inbox-add"].tap()
    var bar = field(app)
    XCTAssertTrue(bar.appears(within: 10), app.debugDescription)
    bar.tap()
    bar.typeText("a new thought")
    back(app)
    XCTAssertEqual(words(open(other, app)), "", "no thread takes a new chat's words")
    back(app)
    app.buttons["inbox-add"].tap()
    bar = field(app)
    XCTAssertTrue(bar.appears(within: 10), app.debugDescription)
    XCTAssertEqual(words(bar), "a new thought")
    clear(bar)
    back(app)
    app.buttons["inbox-add"].tap()
    XCTAssertEqual(words(field(app)), "", "words taken out are gone")
  }
}
