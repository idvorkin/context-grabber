//  Story 1714: a "New decision" alert's tap lands straight on that ask's card. The alert's tap and its link take the
//  same route (`AppRoute.ask`), so the link is opened through iOS, as a notification's or a widget's would be, and the
//  screen is watched until the card is up: the chat list and Decisions must never show on the way, cold or warm.
//  The fake Cockpit's open asks (scripts/native/fake-cockpit.py, POST /fake/asks) stand in for Larry's.

import XCTest

final class AskAlertUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  override func tearDown() {
    if let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"] {
      try? post(cockpit, "/fake/asks", ["open": false])
    }
  }

  /// One of the fake Cockpit's open asks, "Lunch on Friday: where?".
  private let askID = "igor2-88g.881"
  private let askTitle = "Lunch on Friday: where?"

  private func cockpit() throws -> String {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    return cockpit
  }

  private func post(_ cockpit: String, _ path: String, _ body: [String: Any]) throws {
    var request = URLRequest(url: try XCTUnwrap(URL(string: cockpit + path)))
    request.httpMethod = "POST"
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    let done = expectation(description: "the fake Cockpit took \(path)")
    URLSession.shared.dataTask(with: request) { _, response, _ in
      XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
      done.fulfill()
    }.resume()
    wait(for: [done], timeout: 5)
  }

  private func shot(_ app: XCUIApplication, _ name: String) {
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }

  private func openThroughSystem(_ link: String) {
    XCUIDevice.shared.system.open(URL(string: link)!)
    let open = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
    if open.waitForExistence(timeout: 3) { open.tap() }
  }

  /// Watches until the ask's card is up, noting each screen seen on the way.
  private func watchUntilCard(_ app: XCUIApplication, within timeout: TimeInterval = 15) -> [String] {
    var seen: [String] = []
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if app.navigationBars["Decision"].exists && app.staticTexts[askTitle].exists { return seen + ["card"] }
      let now =
        if app.navigationBars["Decision"].exists { "card loading" } else if app.navigationBars["Decisions"].exists {
          "decisions list"
        } else if app.navigationBars["Chat"].exists { "chat list" } else { "home or a screen going" }
      if seen.last != now { seen.append(now) }
    }
    return seen
  }

  private func assertDirect(_ seen: [String], _ what: String) {
    XCTAssertEqual(seen.last, "card", "\(what): the ask's card came up: \(seen)")
    XCTAssertFalse(seen.contains("chat list"), "\(what): never the chat list first: \(seen)")
    XCTAssertFalse(seen.contains("decisions list"), "\(what): never Decisions first: \(seen)")
  }

  func testTheAlertsLinkLandsOnTheCardFromHome() throws {
    let cockpit = try cockpit()
    try post(cockpit, "/fake/asks", ["open": true])
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    openThroughSystem("grabbernative://ask?id=\(askID)")
    let seen = watchUntilCard(app)
    shot(app, "ask-card-from-home")
    assertDirect(seen, "from home")
  }

  func testTheAlertsLinkLandsOnTheCardWithChatInFront() throws {
    let cockpit = try cockpit()
    try post(cockpit, "/fake/asks", ["open": true])
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    openThroughSystem("grabbernative://chat")
    XCTAssertTrue(app.navigationBars["Chat"].waitForExistence(timeout: 15), app.debugDescription)
    openThroughSystem("grabbernative://ask?id=\(askID)")
    let seen = watchUntilCard(app)
    shot(app, "ask-card-chat-in-front")
    XCTAssertEqual(seen.last, "card", "the ask's card came up: \(seen)")
    XCTAssertFalse(seen.contains("home or a screen going"), "Chat never closed on the way: \(seen)")
  }

  // Bead context-grabber-rr2y.
  func testAnotherAsksCardOpensWithNothingTyped() throws {
    let cockpit = try cockpit()
    try post(cockpit, "/fake/asks", ["open": true])
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    openThroughSystem("grabbernative://ask?id=\(askID)")
    XCTAssertEqual(watchUntilCard(app).last, "card")
    typeUnderOther(app)
    openThroughSystem("grabbernative://ask?id=igor2-88g.879")
    assertFreshCard(app)
    openThroughSystem("grabbernative://ask?id=\(askID)")
    XCTAssertEqual(watchUntilCard(app).last, "card")
    askToClose(app)
    openThroughSystem("grabbernative://ask?id=igor2-88g.879")
    assertCloseIsGone(app)
  }

  func testAnAskNoLongerOpenSaysSo() throws {
    let cockpit = try cockpit()
    try post(cockpit, "/fake/asks", ["open": true])
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    openThroughSystem("grabbernative://ask?id=igor2-88g.999")
    let gone = app.descendants(matching: .any)["ask-not-open"]
    XCTAssertTrue(gone.waitForExistence(timeout: 15), app.debugDescription)
    XCTAssertTrue(app.buttons["ask-decisions"].exists || app.descendants(matching: .any)["ask-decisions"].exists)
    shot(app, "ask-not-open")
  }
}
