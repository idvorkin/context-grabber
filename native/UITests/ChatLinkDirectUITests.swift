//  Stories 721 and 737 (context-grabber-963r, from km22's live check): a link to one chat lands on it directly in every
//  case, opened through iOS as a real link arrives (the system's *Open* answered), against the fake Cockpit
//  (scripts/native/test-chat-ui.sh starts it). From Chat's list is LinksDirectUITests'; where a link lands, warm or
//  cold, is HomeStackTests'. A sheet over home is context-grabber-qork's.

import XCTest

final class ChatLinkDirectUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  private let target = "grabbernative://chat?thread=igor2-88g.900"
  private let title = "Should the phone chat poll?"

  private func cockpit() throws -> String {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit")
    }
    return cockpit
  }

  private func launch(_ env: [String: String] = [:]) throws -> XCUIApplication {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = try cockpit()
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    for (k, v) in env { app.launchEnvironment[k] = v }
    app.launch()
    return app
  }

  private func openWarm(_ link: String) {
    XCUIDevice.shared.system.open(URL(string: link)!)
    let open = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
    if open.waitForExistence(timeout: 3) { open.tap() }
  }

  private func shot(_ app: XCUIApplication, _ name: String) {
    let a = XCTAttachment(screenshot: app.screenshot())
    a.name = name
    a.lifetime = .keepAlways
    add(a)
  }

  /// What the top bar shows until the target chat is up.
  private func watch(_ app: XCUIApplication, others: [String]) -> [String] {
    var seen: [String] = []
    let deadline = Date().addingTimeInterval(10)
    while Date() < deadline {
      if app.navigationBars[title].exists { return seen + ["target"] }
      let now =
        others.first { app.navigationBars[$0].exists } ?? (app.navigationBars["Chat"].exists ? "chat list" : "other")
      if seen.last != now { seen.append(now) }
    }
    return seen
  }

  func testColdALinkStartsGrabberOnItsChat() throws {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = try cockpit()
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.terminate()
    // Cold: the link itself launches the app.
    app.open(URL(string: target)!)
    let seen = watch(app, others: [])
    shot(app, "chat-link-cold")
    XCTAssertEqual(seen.last, "target", "\(seen)")
    XCTAssertFalse(seen.contains("chat list"), "the list never shows: \(seen)")
  }

  func testWithAnotherChatOpenALinkSwitchesStraightToItsChat() throws {
    let app = try launch(["GRABBER_LINK": "grabbernative://chat?thread=igor2-88g.1707"])
    XCTAssertTrue(app.navigationBars["A described page chat"].appears(within: 15), app.debugDescription)
    openWarm(target)
    let seen = watch(app, others: ["A described page chat"])
    shot(app, "chat-link-switch")
    XCTAssertEqual(seen.last, "target", "\(seen)")
    XCTAssertFalse(seen.contains("chat list"), "the list never shows: \(seen)")
    XCTAssertEqual(app.state, .runningForeground)
  }

  func testTheGymTimerOverChatGivesWayToTheLinksChat() throws {
    let app = try launch()
    openWarm("grabbernative://chat")
    XCTAssertTrue(app.navigationBars["Chat"].appears(within: 15), app.debugDescription)
    openWarm("grabbernative://timer?preset=10,10,2")
    XCTAssertTrue(app.buttons["STOP"].appears(within: 10), app.debugDescription)
    shot(app, "chat-link-timer-over-chat")
    openWarm(target)
    XCTAssertTrue(app.navigationBars[title].appears(within: 10), app.debugDescription)
    shot(app, "chat-link-timer-gone")
    XCTAssertFalse(app.buttons["STOP"].exists, "the timer gave way")
    XCTAssertEqual(app.state, .runningForeground)
  }

  func testAReportBeingWrittenKeepsItsWordsWhenALinkComes() throws {
    let app = try launch([
      "GRABBER_LINK": "grabbernative://chat?thread=igor2-88g.1707", "GRABBER_SHAKE_AFTER": "4",
    ])
    XCTAssertTrue(app.navigationBars["Report a problem"].appears(within: 15), app.debugDescription)
    // The report opens with its field focused and the keyboard up.
    XCTAssertTrue(app.keyboards.firstMatch.appears(within: 5), app.debugDescription)
    app.typeText("keep these words")
    shot(app, "chat-link-report-typed")
    openWarm(target)
    sleep(4)
    shot(app, "chat-link-report-kept")
    XCTAssertTrue(app.navigationBars["Report a problem"].exists, "the report stays in front")
    // The report's own field, never the chat's composer under it.
    let note = app.textFields["report-note"]
    XCTAssertTrue(note.exists, app.debugDescription)
    XCTAssertEqual(note.value as? String, "keep these words", "its words stay")
    let report = app.navigationBars["Report a problem"]
    report.buttons["Cancel"].tap()
    let discard = app.buttons["Discard"]
    if discard.waitForExistence(timeout: 2) { discard.tap() }
    XCTAssertTrue(report.waitForNonExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(app.navigationBars[title].appears(within: 10), "the link's chat is behind the report")
  }
}
