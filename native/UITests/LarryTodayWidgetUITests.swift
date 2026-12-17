//  Stories 2061–2064: the Larry today widget, added through SpringBoard's own gallery, drawing the fake Cockpit's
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

  /// The large one: the body figures, the top three numbered, the decisions, and a decision's tap opens its chat.
  func testTheLargeWidgetShowsTheDayAndADecisionOpensItsChat() throws {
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
    if !item("larry-today-weight").appears(within: 3) {
      addGrabberWidget(swipes: 7, springboard: springboard) { shot($0) }
      addTeardownBlock { [self] in removeTheLarryTodayWidget() }
    }
    XCTAssertTrue(item("larry-today-weight").appears(within: 20), springboard.debugDescription)
    XCTAssertTrue(item("larry-today-weight").label.contains("185 lb"), item("larry-today-weight").label)
    XCTAssertTrue(item("larry-today-weight").label.contains("goal 180"), item("larry-today-weight").label)
    XCTAssertTrue(item("larry-today-workout").label.contains("day"), item("larry-today-workout").label)
    XCTAssertTrue(
      item("larry-today-top-1").label.contains("Ship the Larry today widget"), item("larry-today-top-1").label)
    XCTAssertTrue(item("larry-today-top-3").label.contains("Call Mom"), item("larry-today-top-3").label)
    XCTAssertTrue(item("larry-today-ask-0").label.contains("Lunch on Friday"), item("larry-today-ask-0").label)
    XCTAssertTrue(item("larry-today-refresh").exists, springboard.debugDescription)
    shot("larry-today-large")
    // The iPad's SpringBoard reports a large widget's links about a row off (bead context-grabber-505v).
    guard UIDevice.current.userInterfaceIdiom != .pad else { return }

    item("larry-today-ask-0").tap()
    let open = springboard.buttons["Open"]
    let deadline = Date().addingTimeInterval(15)
    var home = false
    while Date() < deadline, !app.navigationBars["Lunch on Friday"].exists {
      if open.exists { open.tap() }
      if app.state == .runningForeground, app.buttons["home-new-chat"].isHittable { home = true }
      RunLoop.current.run(until: Date().addingTimeInterval(0.2))
    }
    shot("larry-today-ask-tap")
    XCTAssertTrue(app.navigationBars["Lunch on Friday"].exists, app.debugDescription)
    XCTAssertFalse(home, "Grabber's home showed on the way")
  }

  /// Takes the widget this test added off again, or every run adds one until the page is full (as bead
  /// context-grabber-y5sv found for the Larry widget).
  private func removeTheLarryTodayWidget() {
    XCUIDevice.shared.press(.home)
    let widget = springboard.icons.matching(NSPredicate(format: "identifier == 'Grabber Native' AND value == 'Widget'"))
      .containing(.any, identifier: "larry-today-weight").firstMatch
    guard widget.appears(within: 5) else { return XCTFail("no Larry today widget to remove") }
    let hittable = NSPredicate(format: "hittable == true")
    let remove = springboard.buttons["Remove Widget"]
    let confirm = springboard.alerts.buttons["Remove"]
    AnimationIdleWait.skippingSpringboardInTeardown {
      widget.press(forDuration: 1.5)
      guard pollUntil(hittable, remove, timeout: 5) else { return }
      remove.tap()
      guard pollUntil(hittable, confirm, timeout: 5) else { return }
      confirm.tap()
    }
    let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: widget)
    XCTAssertEqual(
      XCTWaiter().wait(for: [gone], timeout: 10), .completed,
      "the Larry today widget is gone: \(springboard.debugDescription)")
  }
}
