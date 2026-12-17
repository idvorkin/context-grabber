//  Stories 2061–2070: the Larry today widget, added through SpringBoard's own gallery, drawing the fake Cockpit's
//  /widget/larry.json (the host fixture, scripts/native/test-chat-ui.sh), and a decision's tap landing on its chat.
//  Screenshots under GRABBER_SHOTS.

import XCTest

final class LarryTodayWidgetUITests: XCTestCase {
  private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

  override func setUp() { continueAfterFailure = false }

  private func cockpit() throws -> String {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    return cockpit
  }

  override func tearDown() {
    if let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"] {
      try? post(cockpit, "/fake/asks", ["open": false])
    }
  }

  /// The fake Cockpit's asks: igor2-88g.881, "Lunch on Friday: where?", the fixture's first decision.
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

  private func shot(_ name: String) {
    let picture = XCUIScreen.main.screenshot()
    let attachment = XCTAttachment(screenshot: picture)
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
    guard let dir = ProcessInfo.processInfo.environment["GRABBER_SHOTS"] else { return }
    try? picture.pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
  }

  private func item(_ id: String) -> XCUIElement { springboard.descendants(matching: .any)[id].firstMatch }

  /// The large one: the body figures, the top three numbered, the decisions, the refresh button, and a decision's tap
  /// opens its card.
  func testTheLargeWidgetShowsTheDayAndADecisionOpensItsCard() throws {
    let app = try showTheWidget(swipes: 7)
    XCTAssertTrue(item("larry-today-weight").label.contains("185 lb"), item("larry-today-weight").label)
    XCTAssertTrue(item("larry-today-weight").label.contains("goal 180"), item("larry-today-weight").label)
    XCTAssertTrue(item("larry-today-workout").label.contains("day"), item("larry-today-workout").label)
    XCTAssertTrue(
      item("larry-today-top-1").label.contains("Ship the Larry today widget"), item("larry-today-top-1").label)
    XCTAssertTrue(item("larry-today-top-3").label.contains("Call Mom"), item("larry-today-top-3").label)
    XCTAssertTrue(item("larry-today-ask-0").label.contains("Lunch on Friday"), item("larry-today-ask-0").label)
    XCTAssertTrue(item("larry-today-refresh").exists, springboard.debugDescription)
    shot("larry-today-large")
    // The refresh button asks again in place: never the app (AGENTS.md: no invalidatableContent on its label).
    item("larry-today-refresh").tap()
    RunLoop.current.run(until: Date().addingTimeInterval(3))
    XCTAssertNotEqual(app.state, .runningForeground, "the refresh button opened the app")
    XCTAssertTrue(item("larry-today-weight").exists, "the widget is still drawn after a refresh")
    // The iPad's SpringBoard reports a large widget's links about a row off (bead context-grabber-505v).
    guard UIDevice.current.userInterfaceIdiom != .pad else { return }

    item("larry-today-ask-0").tap()
    let open = springboard.buttons["Open"]
    let deadline = Date().addingTimeInterval(15)
    var home = false
    while Date() < deadline, !app.staticTexts["Lunch on Friday: where?"].exists {
      if open.exists { open.tap() }
      if app.state == .runningForeground, app.buttons["home-new-chat"].isHittable { home = true }
      RunLoop.current.run(until: Date().addingTimeInterval(0.2))
    }
    shot("larry-today-ask-tap")
    XCTAssertTrue(app.navigationBars["Decision"].exists, app.debugDescription)
    XCTAssertTrue(app.staticTexts["Lunch on Friday: where?"].exists, app.debugDescription)
    XCTAssertFalse(home, "Grabber's home showed on the way")
  }

  /// Story 2070: the iPhone's full screen, the tall extra large: the figures, the Inbox box under them, the whole list,
  /// and the widget taller than it is wide. Its size goes in the log and the screenshot.
  func testTheFullScreenWidgetOnTheIPhoneShowsTheInboxUnderTheFigures() throws {
    guard UIDevice.current.userInterfaceIdiom == .phone else { throw XCTSkip("the full screen is the iPhone's") }
    _ = try showTheWidget(swipes: 8, onlyAdd: true)
    let weight = item("larry-today-weight")
    let inbox = item("larry-today-inbox")
    XCTAssertTrue(inbox.appears(within: 20), springboard.debugDescription)
    XCTAssertTrue(inbox.label.contains("3 decisions waiting"), inbox.label)
    XCTAssertGreaterThan(inbox.frame.minY, weight.frame.maxY - 1, "the Inbox box sits under the figures")
    XCTAssertTrue(item("larry-today-top-3").label.contains("Call Mom"), item("larry-today-top-3").label)
    XCTAssertTrue(item("larry-today-ask-2").exists, "the third decision fits: \(springboard.debugDescription)")
    let widget = theLarryTodayWidget()
    XCTAssertTrue(widget.exists, springboard.debugDescription)
    let size = widget.frame.size
    // The icon's frame holds the widget and the app's name under it.
    print("larry-today full screen with its name: \(size.width) x \(size.height) pt, on \(springboard.frame.size)")
    XCTAssertGreaterThan(size.height, size.width * 1.4, "the full screen is tall: \(size)")
    shot("larry-today-full-screen")
  }

  /// Grabber launched on the fake Cockpit, then Home, and the Larry today widget at gallery page `swipes` added if
  /// none is drawn yet (with `onlyAdd`, added always, so a large one an earlier test left doesn't stand in for it).
  private func showTheWidget(swipes: Int, onlyAdd: Bool = false) throws -> XCUIApplication {
    // A removal alert an earlier run left up would hold the home screen.
    let leftover = springboard.alerts.buttons["Remove"]
    if leftover.exists { tapUntilGone(leftover) }
    try post(cockpit(), "/fake/asks", ["open": true])
    let app = XCUIApplication.forTests()
    // The app leaves this address in the App Group for the widget, which gets no launch hooks.
    app.launchEnvironment["GRABBER_CHAT_URL"] = try cockpit()
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    XCTAssertTrue(app.buttons["home-new-chat"].appears(within: 15), app.debugDescription)
    XCUIDevice.shared.press(.home)
    let left = XCTNSPredicateExpectation(
      predicate: NSPredicate { object, _ in (object as? XCUIApplication)?.state != .runningForeground }, object: app)
    XCTAssertEqual(XCTWaiter().wait(for: [left], timeout: 10), .completed, "the app left the front after Home")
    if onlyAdd, item("larry-today-weight").appears(within: 3) { removeTheLarryTodayWidget() }
    if !item("larry-today-weight").appears(within: 3) {
      addGrabberWidget(swipes: swipes, springboard: springboard) { shot($0) }
      addTeardownBlock { [self] in removeTheLarryTodayWidget() }
    }
    XCTAssertTrue(item("larry-today-weight").appears(within: 20), springboard.debugDescription)
    return app
  }

  private func theLarryTodayWidget() -> XCUIElement {
    springboard.icons.matching(NSPredicate(format: "identifier == 'Grabber Native' AND value == 'Widget'"))
      .containing(.any, identifier: "larry-today-weight").firstMatch
  }

  /// Taps an alert's button until the alert has gone: a tap lost to its animation left the alert up for every later
  /// test once.
  private func tapUntilGone(_ button: XCUIElement) {
    let alert = springboard.alerts.firstMatch
    for _ in 0..<5 where alert.exists {
      if button.exists, button.isHittable { button.tap() }
      RunLoop.current.run(until: Date().addingTimeInterval(1))
    }
  }

  /// Takes the widget this test added off again, or every run adds one until the page is full (as bead
  /// context-grabber-y5sv found for the Larry widget).
  private func removeTheLarryTodayWidget() {
    // Home only from the app: pressed on a home screen whose page the full screen fills, it left SpringBoard showing
    // no widget, and the full screen stayed behind (2026-12-16, iOS 27.3).
    let widget = theLarryTodayWidget()
    if !widget.appears(within: 2) { XCUIDevice.shared.press(.home) }
    guard widget.appears(within: 5) else { return XCTFail("no Larry today widget to remove") }
    let hittable = NSPredicate(format: "hittable == true")
    let remove = springboard.buttons["Remove Widget"]
    let confirm = springboard.alerts.buttons["Remove"]
    AnimationIdleWait.skippingSpringboardInTeardown {
      widget.press(forDuration: 1.5)
      guard pollUntil(hittable, remove, timeout: 5) else { return }
      remove.tap()
      guard pollUntil(hittable, confirm, timeout: 5) else { return }
      tapUntilGone(confirm)
    }
    // Out of the home screen's edit mode, so the next test's long press opens its menu.
    let done = springboard.buttons["Done"]
    if done.appears(within: 2) { done.tap() }
    let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: widget)
    XCTAssertEqual(
      XCTWaiter().wait(for: [gone], timeout: 10), .completed,
      "the Larry today widget is gone: \(springboard.debugDescription)")
  }
}
