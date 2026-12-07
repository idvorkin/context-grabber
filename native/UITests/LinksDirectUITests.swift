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

  /// Watches the screen until the new chat is up, noting each screen seen on the way there. `from`: the title of the
  /// thread in front when the link came, seen as "thread".
  private func watchUntilNewChat(
    _ app: XCUIApplication, from thread: String? = nil, within timeout: TimeInterval = 10
  ) -> [String] {
    var seen: [String] = []
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if app.navigationBars["New chat"].exists { return seen + ["new chat"] }
      let now =
        if let thread, app.navigationBars[thread].exists { "thread" } else if app.navigationBars["Chat"].exists {
          "chat list"
        } else { "neither (the home screen or a screen going)" }
      if seen.last != now { seen.append(now) }
    }
    return seen
  }

  /// The fake Cockpit's address, or a skip: a thread to stand in, or a first message to land, needs it.
  private func cockpit() throws -> String {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    return cockpit
  }

  private func launch(cockpit: String) -> XCUIApplication {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    return app
  }

  /// The title of the thread in front, once one is.
  private func threadInFront(_ app: XCUIApplication) -> String {
    let bar = app.navigationBars.firstMatch
    XCTAssertTrue(bar.appears(within: 15), app.debugDescription)
    let title = bar.identifier
    XCTAssertFalse(["Chat", "New chat", ""].contains(title), "a thread is in front: \(app.debugDescription)")
    return title
  }

  /// The link from a thread in front: straight to the new chat, never the list or Chat closing on the way.
  private func assertOneHop(_ app: XCUIApplication, from thread: String, _ name: String) {
    openWarm(newChat)
    let seen = watchUntilNewChat(app, from: thread)
    shot(app, name)
    XCTAssertEqual(seen.last, "new chat", "the new chat came up: \(seen)")
    XCTAssertEqual(seen.filter { $0 != "thread" }, ["new chat"], "one hop from the thread: \(seen)")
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

  /// Story 721 (context-grabber-km22): a link to one chat with Chat's list in front goes straight to that chat: Chat
  /// never closes (nothing else seen between the list and the chat) and the app is launched once.
  func testAChatLinkWithChatInFrontLandsOnTheChatInPlace() throws {
    let app = launch(cockpit: try cockpit())
    openWarm("grabbernative://chat")
    XCTAssertTrue(app.navigationBars["Chat"].appears(within: 15), app.debugDescription)
    openWarm("grabbernative://chat?thread=igor2-88g.900")
    let title = "Should the phone chat poll?"
    var seen: [String] = []
    let deadline = Date().addingTimeInterval(10)
    while Date() < deadline {
      if app.navigationBars[title].exists {
        seen.append("the chat")
        break
      }
      let now = app.navigationBars["Chat"].exists ? "chat list" : "neither (the home screen or a screen going)"
      if seen.last != now { seen.append(now) }
    }
    shot(app, "chat-link-from-chat")
    XCTAssertEqual(seen.last, "the chat", "the chat came up: \(seen)")
    XCTAssertEqual(seen.filter { $0 != "chat list" }, ["the chat"], "one hop, Chat never closed: \(seen)")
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

  /// Story 579 (#1604): the home screen's + lands on the new chat with the keyboard up, the list never on the way.
  func testHomePlusStartsANewChatNeverShowingTheList() throws {
    let app = XCUIApplication.forTests()
    app.launch()
    let plus = app.buttons["home-new-chat"]
    XCTAssertTrue(plus.appears(within: 15), app.debugDescription)
    plus.tap()
    let seen = watchUntilNewChat(app)
    shot(app, "new-chat-from-home-plus")
    XCTAssertEqual(seen.last, "new chat", "the new chat came up: \(seen)")
    XCTAssertFalse(seen.contains("chat list"), "the chat list never showed on the way: \(seen)")
    XCTAssertTrue(app.keyboards.firstMatch.appears(within: 5), "the keyboard is up: \(app.debugDescription)")
  }

  /// Story 589, bead context-grabber-b639: the chat list isn't under the home screen's new chat, so Back from it, with
  /// nothing sent, is the home screen again. On 4349 Back landed on the list ("going through the inbox").
  func testHomePlusBackReturnsHomeNeverTheList() throws {
    let app = XCUIApplication.forTests()
    app.launch()
    let plus = app.buttons["home-new-chat"]
    XCTAssertTrue(plus.appears(within: 15), app.debugDescription)
    plus.tap()
    XCTAssertEqual(watchUntilNewChat(app).last, "new chat", app.debugDescription)
    let back = app.navigationBars["New chat"].buttons.element(boundBy: 0)
    XCTAssertTrue(back.appears(within: 5), app.debugDescription)
    back.tap()
    assertLandsHome(app, "home-plus-back")
  }

  /// Story 577: a new-chat link while the home screen's new chat is being written keeps it, and Back is still home.
  func testStartAChatKeepsTheHomePlusDraft() throws {
    let app = XCUIApplication.forTests()
    app.launch()
    let plus = app.buttons["home-new-chat"]
    XCTAssertTrue(plus.appears(within: 15), app.debugDescription)
    plus.tap()
    let field = messageField(app)
    XCTAssertTrue(field.appears(within: 10), app.debugDescription)
    field.tap()
    field.typeText("Still writing this")
    openWarm(newChat)
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
    sleep(2)
    let written = app.descendants(matching: .any).matching(NSPredicate(format: "value == %@", "Still writing this"))
    XCTAssertTrue(written.firstMatch.exists, app.debugDescription)
    app.navigationBars["New chat"].buttons.element(boundBy: 0).tap()
    assertLandsHome(app, "home-plus-draft-back")
  }

  /// Story 720: the first message gone, the screen is its thread, and Back from it is the home screen.
  func testHomePlusBackAfterSendingReturnsHome() throws {
    let app = launch(cockpit: try cockpit())
    let plus = app.buttons["home-new-chat"]
    XCTAssertTrue(plus.appears(within: 15), app.debugDescription)
    plus.tap()
    let field = messageField(app)
    XCTAssertTrue(field.appears(within: 10), app.debugDescription)
    field.tap()
    let first = "Home plus \(Int(Date().timeIntervalSince1970))"
    field.typeText(first)
    app.buttons["Send"].tap()
    let bar = app.navigationBars[first]
    XCTAssertTrue(bar.appears(within: 10), "the new chat landed: \(app.debugDescription)")
    bar.buttons.element(boundBy: 0).tap()
    assertLandsHome(app, "home-plus-sent-back")
  }

  private func messageField(_ app: XCUIApplication) -> XCUIElement {
    app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Message Larry")).firstMatch
  }

  /// After a Back from the home screen's new chat: the home screen comes up, the chat list never on the way.
  private func assertLandsHome(_ app: XCUIApplication, _ name: String) {
    var seen: [String] = []
    let deadline = Date().addingTimeInterval(6)
    while Date() < deadline {
      let now =
        app.navigationBars["Chat"].exists
        ? "chat list" : app.buttons["home-new-chat"].isHittable ? "home" : "going"
      if seen.last != now { seen.append(now) }
      if now == "home" { break }
    }
    shot(app, name)
    XCTAssertFalse(seen.contains("chat list"), "Back never showed the chat list: \(seen)")
    XCTAssertEqual(seen.last, "home", "Back landed on the home screen: \(seen) \(app.debugDescription)")
  }

  func testStartAChatFromAThreadOpenedFromTheListLandsInOneHop() throws {
    let app = launch(cockpit: try cockpit())
    openWarm("grabbernative://chat")
    XCTAssertTrue(app.navigationBars["Chat"].appears(within: 15), app.debugDescription)
    let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "chat-thread-igor2-88g.")).firstMatch
    XCTAssertTrue(row.appears(within: 10), app.debugDescription)
    row.tap()
    assertOneHop(app, from: threadInFront(app), "new-chat-from-row-thread")
  }

  func testStartAChatFromAThreadALinkOpenedLandsInOneHop() throws {
    let app = launch(cockpit: try cockpit())
    openWarm("grabbernative://chat?thread=igor2-88g.900")
    assertOneHop(app, from: threadInFront(app), "new-chat-from-link-thread")
  }

  /// Story 578: a new chat whose first message has gone is a thread now; the link opens a fresh, empty one in place.
  func testStartAChatAfterTheLastOneWasSentOpensAFreshOne() throws {
    let app = launch(cockpit: try cockpit())
    openWarm(newChat)
    XCTAssertEqual(watchUntilNewChat(app, within: 15).last, "new chat", app.debugDescription)
    let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Message Larry")).firstMatch
    XCTAssertTrue(field.appears(within: 5), app.debugDescription)
    field.tap()
    let first = "Direct again \(Int(Date().timeIntervalSince1970))"
    field.typeText(first)
    app.buttons["Send"].tap()
    XCTAssertTrue(app.navigationBars[first].appears(within: 10), "the new chat landed: \(app.debugDescription)")
    assertOneHop(app, from: first, "new-chat-after-sent")
    XCTAssertFalse(app.staticTexts[first].exists, "the fresh chat is empty: \(app.debugDescription)")
  }
}
