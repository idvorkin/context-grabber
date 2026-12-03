//  Stories 2015 and 2016 (context-grabber-rr2y): words typed for one decision never reach another that an alert or a
//  link opens in its place. An alert's tap and its link take the same route (`AppRoute.ask`), so the link is opened
//  through iOS; the tap itself is `AskPush`'s host tests. The fake Cockpit's /fake/answers says what was sent.

import XCTest

final class AskDraftUITests: XCTestCase {
  private let first = (id: "igor2-88g.881", title: "Lunch on Friday: where?")
  private let second = "igor2-88g.879"

  override func setUp() { continueAfterFailure = false }

  override func tearDown() {
    if let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"] {
      _ = try? call(cockpit, "/fake/asks", ["open": false])
    }
  }

  private func call(_ cockpit: String, _ path: String, _ body: [String: Any]?) throws -> Data {
    var request = URLRequest(url: try XCTUnwrap(URL(string: cockpit + path)))
    if let body {
      request.httpMethod = "POST"
      request.httpBody = try JSONSerialization.data(withJSONObject: body)
    }
    var answer = Data()
    let done = expectation(description: "the fake Cockpit answered \(path)")
    URLSession.shared.dataTask(with: request) { data, response, _ in
      XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
      answer = data ?? Data()
      done.fulfill()
    }.resume()
    wait(for: [done], timeout: 5)
    return answer
  }

  private func open(_ id: String) {
    XCUIDevice.shared.system.open(URL(string: "grabbernative://ask?id=\(id)")!)
    let confirm = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
    if confirm.waitForExistence(timeout: 3) { confirm.tap() }
  }

  private func card(_ app: XCUIApplication, _ id: String) -> XCUIElement {
    app.descendants(matching: .any)["decision-card-\(id)"]
  }

  private func openOther(_ app: XCUIApplication) -> XCUIElement {
    let field = app.descendants(matching: .any)["decision-other-words"]
    if !field.exists { app.buttons["decision-other"].tap() }
    XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
    return field
  }

  func testAnotherDecisionOpenedInPlaceNeverTakesTheWords() throws {
    let environment = ProcessInfo.processInfo.environment
    guard let cockpit = environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    _ = try call(cockpit, "/fake/asks", ["open": true])
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    open(first.id)
    XCTAssertTrue(card(app, first.id).waitForExistence(timeout: 15), app.debugDescription)
    let field = openOther(app)
    field.tap()
    field.typeText("Thai at noon")

    open(second)
    XCTAssertTrue(card(app, second).waitForExistence(timeout: 15), app.debugDescription)
    let words = app.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'Thai at noon'"))
    XCTAssertEqual(words.count, 0, "the second decision shows the first one's words")

    open(first.id)
    XCTAssertTrue(card(app, first.id).waitForExistence(timeout: 15), app.debugDescription)
    XCTAssertEqual(openOther(app).value as? String, "Thai at noon", "the words are still with their decision")
    let sent = String(decoding: try call(cockpit, "/fake/answers", nil), as: UTF8.self)
    XCTAssertFalse(sent.contains("Thai"), "nothing was answered: \(sent)")
  }
}
