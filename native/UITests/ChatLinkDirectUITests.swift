//  Stories 721 and 737 (context-grabber-963r, from km22's live check): a link to one chat lands on it directly in every
//  case, opened through iOS as a real link arrives (the system's *Open* answered), against the fake Cockpit
//  (scripts/native/test-chat-ui.sh starts it). From Chat's list is LinksDirectUITests'; where a link lands, warm or
//  cold, is HomeStackTests'. Over What's new and Settings: story 738; over the song's sheet and the PaperKit board: 739.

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

  /// Story 738: What's new is a screen on home: the link replaces it and lands straight on the chat.
  func testOverWhatsNewALinkLandsStraightOnItsChat() throws {
    let app = try launch(["GRABBER_WHATS_NEW": "open"])
    XCTAssertTrue(app.navigationBars["What's new"].appears(within: 15), app.debugDescription)
    openWarm(target)
    let seen = watch(app, others: ["What's new"])
    shot(app, "chat-link-over-whats-new")
    XCTAssertEqual(seen.last, "target", "\(seen)")
    XCTAssertFalse(seen.contains("chat list"), "the list never shows: \(seen)")
    XCTAssertFalse(app.navigationBars["What's new"].exists, "What's new gave way")
  }

  /// Story 738: Settings saves as it goes, so the link closes it and lands straight on the chat.
  func testOverSettingsALinkLandsStraightOnItsChat() throws {
    let app = try launch(["GRABBER_HOME": "settings"])
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 15), app.debugDescription)
    openWarm(target)
    XCTAssertTrue(app.navigationBars[title].appears(within: 10), app.debugDescription)
    shot(app, "chat-link-over-settings")
    XCTAssertTrue(app.navigationBars["Home screen"].waitForNonExistence(timeout: 5), "Settings is gone")
  }

  /// Story 739: with the PaperKit board open from Settings, the board and Settings stay, and the chat is behind them.
  func testOverThePaperKitBoardItsInkStays() throws {
    let app = try launch(["GRABBER_HOME": "settings"])
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 15), app.debugDescription)
    let row = app.buttons["home-paperkit-board"]
    for _ in 0..<4 where !row.isHittable { app.swipeUp() }
    guard row.exists else { throw XCTSkip("the PaperKit board is on the iPad alone") }
    row.tap()
    let done = app.buttons["paperkit-board-done"]
    XCTAssertTrue(done.appears(within: 10), app.debugDescription)
    openWarm(target)
    sleep(3)
    shot(app, "chat-link-paperkit-kept")
    XCTAssertTrue(done.exists, "the board stays up: \(app.debugDescription)")
    done.tap()
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 10), "Settings stays: \(app.debugDescription)")
    app.buttons["home-settings-done"].tap()
    XCTAssertTrue(app.navigationBars[title].appears(within: 10), "the chat is behind it: \(app.debugDescription)")
  }

  /// Story 739 (context-grabber-urvl): a link to another screen, the plain chat link and a Larry widget's tap keep the
  /// PaperKit board and Settings up too, with the tapped chat behind them.
  func testOverThePaperKitBoardAWidgetTapOrAnyLinkKeepsItsInk() throws {
    let app = try launch(["GRABBER_HOME": "settings"])
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 15), app.debugDescription)
    let row = app.buttons["home-paperkit-board"]
    for _ in 0..<4 where !row.isHittable { app.swipeUp() }
    guard row.exists else { throw XCTSkip("the PaperKit board is on the iPad alone") }
    row.tap()
    let done = app.buttons["paperkit-board-done"]
    XCTAssertTrue(done.appears(within: 10), app.debugDescription)
    for link in ["grabbernative://timer", "grabbernative://chat", "grabbernative://larry?open=chat&id=igor2-88g.900"] {
      openWarm(link)
      sleep(3)
      shot(app, "paperkit-kept \(link)")
      XCTAssertTrue(done.isHittable, "the board stays in front after \(link): \(app.debugDescription)")
    }
    done.tap()
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 10), "Settings stays: \(app.debugDescription)")
    app.buttons["home-settings-done"].tap()
    XCTAssertTrue(app.navigationBars[title].appears(within: 10), "the chat is behind it: \(app.debugDescription)")
  }

  /// Story 739 (context-grabber-urvl): a link to another screen over the board is where Igor lands once he puts the
  /// board and Settings away.
  func testOverThePaperKitBoardATimerLinkWaitsBehindIt() throws {
    let app = try launch(["GRABBER_HOME": "settings"])
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 15), app.debugDescription)
    let row = app.buttons["home-paperkit-board"]
    for _ in 0..<4 where !row.isHittable { app.swipeUp() }
    guard row.exists else { throw XCTSkip("the PaperKit board is on the iPad alone") }
    row.tap()
    let done = app.buttons["paperkit-board-done"]
    XCTAssertTrue(done.appears(within: 10), app.debugDescription)
    openWarm("grabbernative://timer?preset=10,10,2")
    sleep(3)
    XCTAssertTrue(done.isHittable, "the board stays in front: \(app.debugDescription)")
    done.tap()
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 10), "Settings stays: \(app.debugDescription)")
    app.buttons["home-settings-done"].tap()
    XCTAssertTrue(app.buttons["STOP"].appears(within: 10), "the timer is behind it: \(app.debugDescription)")
    shot(app, "paperkit-then-timer")
  }

  /// Story 739: the eulogy song's sheet stays up, with the link's chat open behind it.
  func testOverTheSongsSheetTheChatOpensBehindIt() throws {
    let app = try launch()
    let row = app.buttons["home-eulogy_song"]
    for _ in 0..<4 where !row.isHittable { app.swipeUp() }
    XCTAssertTrue(row.appears(within: 15), app.debugDescription)
    row.tap()
    let toggle = app.buttons["eulogy-song-toggle"]
    XCTAssertTrue(toggle.appears(within: 10), app.debugDescription)
    openWarm(target)
    sleep(3)
    shot(app, "chat-link-song-sheet-kept")
    XCTAssertTrue(toggle.exists, "the song's sheet stays up: \(app.debugDescription)")
    app.swipeDown(velocity: .fast)
    XCTAssertTrue(app.navigationBars[title].appears(within: 10), "the chat is behind it: \(app.debugDescription)")
    shot(app, "chat-link-song-sheet-then-chat")
  }
}
