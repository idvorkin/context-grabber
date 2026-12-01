//  Story 577 (#1578): a link lands straight on its destination. Igor: "I never want multi-putt. I want a deep link
//  directly into where I'm going." The widget's *Start a chat* (`grabbernative://chat?new=1`) took four hops on the
//  phone: Chat closed, the home screen, the chat list, then the new chat pushed over it. Here the link goes through iOS
//  as the widget's does, and the screen is watched until the new chat is up: the chat list must never show on the way,
//  and with Chat already in front it must never leave the screen. Where a warm link lands is HomeStackTests'.

import XCTest

final class LinksDirectUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  private let newChat = "grabbernative://chat?new=1"

  private func shot(_ app: XCUIApplication, _ name: String) {
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }

  /// A warm link through the system, as the widget and a Shortcut open one, with iOS's *Open in* question answered.
  private func openWarm(_ link: String) {
    XCUIDevice.shared.system.open(URL(string: link)!)
    let open = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
    if open.waitForExistence(timeout: 3) { open.tap() }
  }

  /// Watches the screen until the new chat is up, noting each screen seen on the way there.
  private func watchUntilNewChat(_ app: XCUIApplication, within timeout: TimeInterval = 10) -> [String] {
    var seen: [String] = []
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if app.navigationBars["New chat"].exists { return seen + ["new chat"] }
      let now = app.navigationBars["Chat"].exists ? "chat list" : "neither (the home screen or a screen going)"
      if seen.last != now { seen.append(now) }
    }
    return seen
  }

  func testStartAChatWithChatInFrontLandsInPlace() throws {
    let app = XCUIApplication.forTests()
    app.launch()
    openWarm("grabbernative://chat")
    XCTAssertTrue(app.navigationBars["Chat"].appears(within: 15), app.debugDescription)
    openWarm(newChat)
    let seen = watchUntilNewChat(app)
    shot(app, "new-chat-from-chat")
    XCTAssertEqual(seen.last, "new chat", "the new chat came up: \(seen)")
    // The list was in front when the link came, so it may be the first thing seen; nothing else may follow it.
    XCTAssertEqual(seen.filter { $0 != "chat list" }, ["new chat"], "one hop, Chat never closed: \(seen)")
    XCTAssertEqual(app.state, .runningForeground, "one launch throughout")
  }

  func testStartAChatFromHomeNeverShowsTheList() throws {
    let app = XCUIApplication.forTests()
    app.launch()
    XCTAssertFalse(app.navigationBars["Chat"].exists, "starts on the home screen")
    openWarm(newChat)
    let seen = watchUntilNewChat(app)
    shot(app, "new-chat-from-home")
    XCTAssertEqual(seen.last, "new chat", "the new chat came up: \(seen)")
    XCTAssertFalse(seen.contains("chat list"), "the chat list never showed on the way: \(seen)")
  }
}
