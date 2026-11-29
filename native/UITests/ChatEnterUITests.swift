//  Story 749 on the simulator, against the fake Cockpit (scripts/native/test-chat-ui.sh starts it): one Return typed at
//  the end of the words sends them, with no new line after, and the bar empties. What counts as a Return (a deletion, a
//  Return in the middle, an empty bar, a paste, a quote) and where a modified Return's new line goes are
//  `ChatEnterTests`, on the host. A hardware keyboard's Shift-, Option- and Command-Return are a device check: XCUITest's
//  synthesized Return reached nothing in the bar on the iPad simulator (2026-11-29), with or without a modifier.

import XCTest

final class ChatEnterUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  func testOneReturnAtTheEndSends() throws {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    let first = "Enter test \(Int(Date().timeIntervalSince1970))"
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_INBOX"] = "open"
    app.launch()
    let plus = app.buttons["inbox-add"]
    XCTAssertTrue(plus.appears(within: 20), app.debugDescription)
    plus.tap()
    let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Message Larry")).firstMatch
    XCTAssertTrue(field.appears(within: 5), app.debugDescription)
    field.tap()

    // The words, then one Return: the first message starts the thread under its line, with no Send tap.
    field.typeText(first + "\n")
    XCTAssertTrue(app.navigationBars[first].appears(within: 5), "the Return sent it: \(app.debugDescription)")
    let waiting = app.staticTexts["The next message goes once your first one reaches Larry."]
    wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: waiting)], timeout: 20)
    let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
    if allow.appears(within: 3) { allow.tap() }

    // The next message, sent the same way into the thread it started.
    let second = "and the next one"
    field.tap()
    field.typeText(second + "\n")
    let empty = NSPredicate { _, _ in
      ((field.value as? String) ?? "").replacingOccurrences(of: "Message Larry", with: "").isEmpty
    }
    wait(for: [expectation(for: empty, evaluatedWith: field)], timeout: 5)
    XCTAssertFalse(app.buttons["Send"].isEnabled, "the bar is empty, no new line left in it")

    let deadline = Date().addingTimeInterval(20)
    var texts: [String] = []
    while Date() < deadline {
      let threads = try get(cockpit + "/chat")["threads"] as? [[String: Any]] ?? []
      if let key = threads.first(where: { $0["title"] as? String == first })?["key"] as? String {
        let rows = try get(cockpit + "/chat/" + key)["messages"] as? [[String: Any]] ?? []
        texts = rows.filter { $0["who"] as? String == "igor" }.compactMap { $0["text"] as? String }
      }
      if texts.count >= 2 { break }
      Thread.sleep(forTimeInterval: 1)
    }
    XCTAssertEqual(texts, [first, second], "each Return sent its words, with no new line after them")
  }

  private func get(_ url: String) throws -> [String: Any] {
    let data = try Data(contentsOf: XCTUnwrap(URL(string: url)))
    return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
  }
}
