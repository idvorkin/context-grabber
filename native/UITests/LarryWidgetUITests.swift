//  Stories 1781–1787, 2011–2014, 2033: the Larry widget, added through SpringBoard's own gallery, and where its links land:
//  straight on the chat, the decision, Decisions or the new chat, with neither Grabber's home screen nor the chat list
//  on the way. Its data is the fake Cockpit's (scripts/native/test-chat-ui.sh). Screenshots under GRABBER_SHOTS.

import XCTest

final class LarryWidgetUITests: XCTestCase {
  private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
  private let askTitle = "Lunch on Friday: where?"

  override func setUp() { continueAfterFailure = false }

  override func tearDown() {
    if let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"] {
      try? post(cockpit, "/fake/asks", ["open": false])
    }
  }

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

  private func shot(_ name: String) {
    let picture = XCUIScreen.main.screenshot()
    let attachment = XCTAttachment(screenshot: picture)
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
    guard let dir = ProcessInfo.processInfo.environment["GRABBER_SHOTS"] else { return }
    try? picture.pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
  }

  private func launch(_ cockpit: String, _ extra: [String: String] = [:]) throws -> XCUIApplication {
    try post(cockpit, "/fake/asks", ["open": true, "thread_link": "larry://inbox/igor2-88g.629"])
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launchEnvironment.merge(extra) { _, new in new }
    app.launch()
    let up =
      extra["GRABBER_WINDOW"] != nil
      ? app.navigationBars["Chat"]
      : extra["GRABBER_HOME"] == nil ? app.buttons["home-new-chat"] : app.navigationBars["Home screen"]
    XCTAssertTrue(up.appears(within: 15), app.debugDescription)
    return app
  }

  /// Opens a link as iOS does and watches every screen from that moment, answering iOS's "Open" question on the way.
  private func trace(
    _ app: XCUIApplication, _ link: String, within timeout: TimeInterval = 15, until arrived: () -> Bool
  ) -> [String] {
    XCUIDevice.shared.system.open(URL(string: link)!)
    return watch(app, within: timeout, until: arrived)
  }

  private func watch(_ app: XCUIApplication, within timeout: TimeInterval = 15, until arrived: () -> Bool) -> [String] {
    var seen: [String] = []
    let open = springboard.buttons["Open"]
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if open.exists { open.tap() }
      if app.state == .runningForeground {
        if arrived() { return seen + ["there"] }
        let now =
          app.navigationBars["Chat"].exists
          ? "chat list" : app.buttons["home-new-chat"].isHittable ? "Grabber's home" : "other"
        if seen.last != now { seen.append(now) }
      }
    }
    return seen
  }

  private func assertDirect(_ path: [String], _ what: String, from start: String? = nil) {
    XCTAssertEqual(path.last, "there", "\(what): it came up: \(path)")
    // The screen in front when the tap came is seen first; no other may be.
    let after = path.first == start ? Array(path.dropFirst()) : path
    XCTAssertFalse(after.contains("chat list") || after.contains("Grabber's home"), "\(what): \(path)")
  }

  // MARK: Links

  private let chatLink = "grabbernative://larry?open=chat&id=igor2-88g.629"
  private let lunchLink = "grabbernative://larry?open=chat&id=igor2-88g.878"
  private let askLink = "grabbernative://larry?open=ask&id=igor2-88g.881"
  private let decisionsLink = "grabbernative://larry?open=decisions"

  func testEachLinkFromHomeLandsDirectly() throws {
    for (link, title) in [(chatLink, "Larry asks"), (askLink, "Decision"), (decisionsLink, "Decisions")] {
      let app = try launch(cockpit())
      let path = trace(app, link) { app.navigationBars[title].exists }
      assertDirect(path, title, from: "Grabber's home")
      app.terminate()
    }
  }

  func testEachLinkFromAnotherChatScreenLandsInPlace() throws {
    let app = try launch(cockpit())
    assertDirect(trace(app, chatLink) { app.navigationBars["Larry asks"].exists }, "chat", from: "Grabber's home")
    assertDirect(trace(app, askLink) { app.staticTexts[askTitle].exists }, "decision from a chat")
    assertDirect(trace(app, chatLink) { app.navigationBars["Larry asks"].exists }, "chat from a decision")
    assertDirect(trace(app, decisionsLink) { app.navigationBars["Decisions"].exists }, "Decisions from a chat")
    assertDirect(trace(app, chatLink) { app.navigationBars["Larry asks"].exists }, "chat from Decisions")
    shot("link-chat-from-decisions")
  }

  func testALinkFromTheGymTimerNeverShowsHome() throws {
    let app = try launch(cockpit())
    for (link, title) in [(decisionsLink, "Decisions"), (chatLink, "Larry asks")] {
      openTimer(app)
      let path = trace(app, link) { app.navigationBars[title].isHittable }
      shot("link-from-timer-\(title)")
      assertDirect(path, "\(title) from the timer")
      XCTAssertFalse(app.buttons["STOP"].isHittable, "the timer is no longer in front")
    }
  }

  func testTheBackgroundsLinkShowsTheListFromAChat() throws {
    let app = try launch(cockpit())
    assertDirect(trace(app, chatLink) { app.navigationBars["Larry asks"].exists }, "chat", from: "Grabber's home")
    let path = trace(app, "grabbernative://larry?open=list") { app.navigationBars["Chat"].isHittable }
    shot("link-list-from-chat")
    XCTAssertEqual(path.last, "there", "\(path)")
    XCTAssertFalse(app.navigationBars["Larry asks"].exists, "the chat is gone")
  }

  // Bead context-grabber-ght3: whatever opened the chat in front, each of the five taps closes it.

  /// Each tap's link, and the bar its screen shows.
  private let taps = [
    ("list", "Chat"), ("decisions", "Decisions"), ("new", "New chat"), ("ask&id=igor2-88g.881", "Decision"),
    ("chat&id=igor2-88g.629", "Larry asks"),
  ]

  /// Opens a chat with `openAChat`, whose bar is `chat`, then follows each tap from it in turn.
  private func eachTap(from chat: String, _ extra: [String: String] = [:], _ openAChat: (XCUIApplication) -> Void)
    throws
  {
    continueAfterFailure = true
    for (tap, title) in taps {
      let app = try launch(cockpit(), extra)
      openAChat(app)
      XCTAssertTrue(app.navigationBars[chat].appears(within: 10), "\(tap): \(app.debugDescription)")
      let path = trace(app, "grabbernative://larry?open=\(tap)") { app.navigationBars[title].isHittable }
      XCTAssertEqual(path.last, "there", "\(tap): \(path)")
      XCTAssertFalse(path.contains("Grabber's home"), "\(tap): \(path)")
      if tap != "list" { XCTAssertFalse(path.contains("chat list"), "\(tap): \(path)") }
      if title != chat { XCTAssertFalse(app.navigationBars[chat].exists, "\(tap): what was in front is gone") }
      app.terminate()
    }
  }

  private func tapRow(_ app: XCUIApplication) {
    let row = app.staticTexts["Lunch on Friday"].firstMatch
    XCTAssertTrue(row.appears(within: 15), app.debugDescription)
    row.tap()
  }

  /// From a decision's card, each other tap; the large widget's own taps go this way on the iPhone, where the iPad's
  /// SpringBoard can't drive them (bead context-grabber-505v).
  func testEachTapFromADecisionsCard() throws {
    try eachTap(from: "Decision") { app in
      _ = trace(app, askLink) { app.staticTexts[askTitle].exists }
    }
  }

  func testEachTapFromAChatOpenedInTheList() throws {
    try eachTap(from: "Lunch on Friday") { app in
      _ = trace(app, "grabbernative://larry?open=list") { app.navigationBars["Chat"].isHittable }
      tapRow(app)
    }
  }

  func testEachTapFromAChatOpenedInDecisions() throws {
    try eachTap(from: askTitle) { app in
      _ = trace(app, decisionsLink) { app.navigationBars["Decisions"].isHittable }
      openChat(app, "decision-open-chat-igor2-88g.881")
    }
  }

  func testEachTapFromAChatInItsOwnWindow() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "a phone has one window")
    try eachTap(from: "Lunch on Friday", ["GRABBER_WINDOW": "chat"]) { app in tapRow(app) }
  }

  /// Bead context-grabber-ght3: a list tap within about a second of a chat tap left the chat in front.
  func testTheListTapRightAfterAChatTapShowsTheList() throws {
    for _ in 1...5 {
      let app = try launch(cockpit())
      _ = trace(app, chatLink) { app.navigationBars["Larry asks"].exists }
      let path = trace(app, "grabbernative://larry?open=list") { app.navigationBars["Chat"].isHittable }
      XCTAssertEqual(path.last, "there", "\(path)")
      app.terminate()
    }
  }

  /// Bead context-grabber-ght3: a row is a button now; on the iPad its link chip is still its own target, and the rest
  /// of the row still opens the row's chat.
  func testAWideRowsChipOpensItsLinkAndTheRowItsChat() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "a phone's rows show no chips")
    let app = try launch(cockpit())
    _ = trace(app, "grabbernative://larry?open=list") { app.navigationBars["Chat"].isHittable }
    let row = app.buttons["chat-thread-igor2-88g.878"]
    XCTAssertTrue(row.appears(within: 15), app.debugDescription)
    let chip = row.buttons["chat-link-chip"].firstMatch
    XCTAssertTrue(chip.appears(within: 15), app.debugDescription)
    chip.tap()
    XCTAssertTrue(
      app.navigationBars["Larry asks"].appears(within: 10), "the chip opened its link: \(app.debugDescription)")
    XCTAssertFalse(app.navigationBars["Lunch on Friday"].exists, "not the row's own chat")
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(app.navigationBars["Chat"].appears(within: 10))
    row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
    XCTAssertTrue(app.navigationBars["Lunch on Friday"].appears(within: 10), "the row opened its chat")
  }

  func testTheLinkToTheChatInFrontKeepsItsUnsentWords() throws {
    let app = try launch(cockpit())
    assertDirect(trace(app, chatLink) { app.navigationBars["Larry asks"].exists }, "chat", from: "Grabber's home")
    let bar = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
    XCTAssertTrue(bar.appears(within: 10), app.debugDescription)
    bar.tap()
    bar.typeText("half written")
    _ = trace(app, chatLink, within: 5) { false }
    XCTAssertEqual(bar.value as? String, "half written", "the same chat stays as it was")
    shot("link-words-kept")
  }

  func testDecisionsCoveredByAChatComesBackToTheFront() throws {
    let app = try launch(cockpit())
    assertDirect(trace(app, decisionsLink) { app.navigationBars["Decisions"].exists }, "first", from: "Grabber's home")
    openChat(app, "decision-open-chat-igor2-88g.881")
    assertDirect(trace(app, decisionsLink) { app.navigationBars["Decisions"].isHittable }, "Decisions again")
    XCTAssertFalse(app.navigationBars[askTitle].exists, "the chat over it is gone")
    shot("link-covered-decisions")
    openChat(app, "decision-open-chat-igor2-88g.881")
    let path = trace(app, "grabbernative://larry?open=new") { app.navigationBars["New chat"].isHittable }
    assertDirect(path, "a new chat after Decisions")
    assertDirect(trace(app, decisionsLink) { app.navigationBars["Decisions"].isHittable }, "Decisions over a new chat")
  }

  // Bead context-grabber-rr2y.
  func testAnotherDecisionsCardOpensWithNothingTyped() throws {
    let app = try launch(cockpit())
    let other = "grabbernative://larry?open=ask&id=igor2-88g.879"
    assertDirect(trace(app, askLink) { app.staticTexts[askTitle].exists }, "A", from: "Grabber's home")
    typeUnderOther(app)
    assertDirect(trace(app, other) { app.staticTexts["Renew the gym for a year?"].exists }, "B over A", from: "other")
    assertFreshCard(app)
    _ = trace(app, askLink) { app.staticTexts[askTitle].exists }
    askToClose(app)
    _ = trace(app, other) { app.staticTexts["Renew the gym for a year?"].exists }
    assertCloseIsGone(app)
  }

  func testACardCoveredByItsChatComesBackToTheFront() throws {
    let app = try launch(cockpit())
    assertDirect(trace(app, askLink) { app.navigationBars["Decision"].exists }, "first", from: "Grabber's home")
    openChat(app, "ask-open-chat")
    assertDirect(trace(app, askLink) { app.navigationBars["Decision"].isHittable }, "the card again")
    XCTAssertTrue(app.staticTexts[askTitle].appears(within: 10), "that decision's card")
    XCTAssertFalse(app.navigationBars[askTitle].exists, "the chat over it is gone")
    shot("link-covered-card")
  }

  func testAChatCoveredByAnotherChatComesBackToTheFront() throws {
    let app = try launch(cockpit())
    let lunch = "grabbernative://larry?open=chat&id=igor2-88g.878"
    let path = trace(app, lunch) { app.navigationBars["Lunch on Friday"].exists }
    assertDirect(path, "first", from: "Grabber's home")
    let jump = app.buttons["chat-link-chip"].firstMatch
    XCTAssertTrue(jump.appears(within: 15), app.debugDescription)
    jump.tap()
    XCTAssertTrue(app.navigationBars["Larry asks"].appears(within: 10), app.debugDescription)
    assertDirect(trace(app, lunch) { app.navigationBars["Lunch on Friday"].isHittable }, "the chat again")
    XCTAssertFalse(app.navigationBars["Larry asks"].exists, "the chat over it is gone")
    shot("link-covered-chat")
  }

  func testALinkFromSettingsLandsDirectly() throws {
    let app = try launch(cockpit(), ["GRABBER_HOME": "settings"])
    let path = trace(app, chatLink) { app.navigationBars["Larry asks"].isHittable }
    assertDirect(path, "a chat from Settings")
    XCTAssertTrue(app.navigationBars["Home screen"].waitForNonExistence(timeout: 5), "Settings is gone")
    shot("link-from-settings")
  }

  func testALinkWhileAReportIsWrittenLosesNothing() throws {
    let app = try launch(cockpit(), ["GRABBER_HOME": "settings", "GRABBER_SHAKE_AFTER": "4"])
    let report = app.navigationBars["Report a problem"]
    XCTAssertTrue(report.appears(within: 15), app.debugDescription)
    let field = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
    field.typeText("half a report")
    _ = trace(app, decisionsLink, within: 5) { false }
    XCTAssertTrue(report.exists, "the report stays")
    XCTAssertEqual(field.value as? String, "half a report")
    shot("link-report-kept")
    report.buttons["Cancel"].tap()
    XCTAssertTrue(report.waitForNonExistence(timeout: 5))
    let settings = app.navigationBars["Home screen"]
    XCTAssertTrue(settings.isHittable, "Settings is still under it")
    settings.buttons["Done"].tap()
    XCTAssertTrue(app.navigationBars["Decisions"].appears(within: 10), "Chat opened behind")
  }

  /// Story 2014, bead context-grabber-lsu3: the tapped chat opens behind the report; both sets of words are kept.
  func testALinkWhileAReportIsWrittenOverAChatOpensBehindIt() throws {
    // Unsent words are kept (bead context-grabber-0gon), which every other UI test turns off.
    let app = try launch(cockpit(), ["GRABBER_SHAKE_AFTER": "25", "GRABBER_CHAT_DRAFTS": "fresh"])
    assertDirect(trace(app, chatLink) { app.navigationBars["Larry asks"].exists }, "chat", from: "Grabber's home")
    let bar = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
    XCTAssertTrue(bar.appears(within: 10), app.debugDescription)
    bar.tap()
    bar.typeText("half written")
    openLinkWhileWritingReport(app, lunchLink, screenshot: "link-report-over-chat-behind")
    XCTAssertTrue(app.navigationBars["Lunch on Friday"].appears(within: 10), "the tapped chat, behind the report")
    XCTAssertFalse(app.navigationBars["Larry asks"].exists, "not the chat it was over")
    let path = trace(app, chatLink) { app.navigationBars["Larry asks"].isHittable }
    XCTAssertEqual(path.last, "there", "\(path)")
    let again = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
    XCTAssertTrue(again.appears(within: 10), app.debugDescription)
    XCTAssertEqual(again.value as? String, "half written", "the first chat kept its words")
  }

  /// Story 2014: a widget tap while a report is written over the home screen's Settings opens the chat behind both,
  /// and leaves Settings up. Bead context-grabber-kih2: this once put Chat under Settings with a plain chat link first,
  /// but a chat link now closes Settings (story 738), so Settings is over home here.
  func testALinkWhileAReportIsWrittenOverSettingsOpensBehindIt() throws {
    let app = try launch(cockpit(), ["GRABBER_HOME": "settings", "GRABBER_SHAKE_AFTER": "25"])
    openLinkWhileWritingReport(app, lunchLink, screenshot: "link-report-over-settings-behind")
    let settings = app.navigationBars["Home screen"]
    XCTAssertTrue(settings.buttons["Done"].isHittable, "Cancel reveals Settings")
    settings.buttons["Done"].tap()
    let path = watch(app) { app.navigationBars["Lunch on Friday"].isHittable }
    assertDirect(path, "closing Settings reveals the tapped chat")
  }

  /// Story 2033: the widget changes the chat in its own iPad window and saves what was being typed there.
  func testALinkWhileAReportIsWrittenOverChatsOwnWindowOpensBehindIt() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "a phone has one window")
    let app = try launch(
      cockpit(), ["GRABBER_WINDOW": "chat", "GRABBER_SHAKE_AFTER": "25", "GRABBER_CHAT_DRAFTS": "fresh"])
    let windowDone = app.buttons["window-done"]
    XCTAssertTrue(windowDone.appears(within: 5), "Chat is in its own window")
    tapRow(app)
    let lunch = app.navigationBars["Lunch on Friday"]
    XCTAssertTrue(lunch.appears(within: 10), app.debugDescription)
    let composer = app.textFields["chat-compose"]
    XCTAssertTrue(composer.appears(within: 10), app.debugDescription)
    composer.tap()
    composer.typeText("half written in this window")

    // Story 2033, bead context-grabber-hr13: the link goes to this window, which holds the report; the home window stays back.
    openLinkWhileWritingReport(app, chatLink, screenshot: "link-report-over-chat-window-behind")
    let tapped = app.navigationBars["Larry asks"]
    assertDirect(watch(app) { tapped.isHittable }, "Cancel reveals the tapped chat")
    tapped.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(windowDone.appears(within: 5), "Back reveals the list in Chat's own window")
    tapRow(app)
    XCTAssertTrue(lunch.appears(within: 10), app.debugDescription)
    XCTAssertTrue(composer.appears(within: 10), app.debugDescription)
    XCTAssertEqual(composer.value as? String, "half written in this window", "the first chat kept its words")
    lunch.buttons.element(boundBy: 0).tap()
    windowDone.tap()
  }

  private func openLinkWhileWritingReport(_ app: XCUIApplication, _ link: String, screenshot: String) {
    let report = app.navigationBars["Report a problem"]
    XCTAssertTrue(report.appears(within: 30), app.debugDescription)
    // Wait until the report's own (empty) field has the keyboard: for a moment after the sheet appears the chat's
    // composer can still hold focus, and words typed then go into the chat behind the report (a flake seen on the
    // iPad, hr13). Only the empty field shows its placeholder, so the focused field is read without it from then on.
    let focused = NSPredicate(format: "(elementType == 49 OR elementType == 52) AND hasKeyboardFocus == true")
    let reportField = app.descendants(matching: .any).matching(focused).matching(
      NSPredicate(format: "placeholderValue == %@", "e.g. the timer skipped the rest")
    ).firstMatch
    XCTAssertTrue(reportField.appears(within: 5), app.debugDescription)
    let words = app.descendants(matching: .any).matching(focused).firstMatch
    words.typeText("half a report")
    _ = trace(app, link, within: 4) { false }
    shot(screenshot)
    XCTAssertTrue(report.buttons["Cancel"].isHittable, "the report stays in front")
    XCTAssertEqual(words.value as? String, "half a report")
    words.typeText(" more")
    XCTAssertEqual(words.value as? String, "half a report more", "the keyboard and focus stay")
    report.buttons["Cancel"].tap()
    XCTAssertTrue(report.waitForNonExistence(timeout: 5))
  }

  func testTheBackgroundsLinkKeepsTheListsSearch() throws {
    let app = try launch(cockpit())
    let list = "grabbernative://larry?open=list"
    _ = trace(app, list) { app.navigationBars["Chat"].isHittable }
    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.appears(within: 10), app.debugDescription)
    search.tap()
    search.typeText("lunch")
    _ = trace(app, list, within: 5) { false }
    XCTAssertEqual(search.value as? String, "lunch")
  }

  private func openChat(_ app: XCUIApplication, _ id: String) {
    let open = app.descendants(matching: .any)[id].firstMatch
    XCTAssertTrue(open.appears(within: 20), app.debugDescription)
    for _ in 0..<5 where !open.isHittable { app.swipeUp() }
    open.tap()
    XCTAssertTrue(app.navigationBars[askTitle].appears(within: 10), app.debugDescription)
  }

  // MARK: The widget

  func testTheLargeWidgetShowsDecisionsAndChatsAndEachTapLandsDirectly() throws {
    let app = try launch(cockpit())
    readTheCockpit(app)
    pressHome(app)
    if !link("larry-newest").appears(within: 3) { add(swipes: 4) }
    XCTAssertTrue(link("larry-newest").appears(within: 15), springboard.debugDescription)
    XCTAssertTrue(link("larry-newest").label.contains(askTitle), link("larry-newest").label)
    XCTAssertTrue(link("larry-decisions").label.contains("3"), link("larry-decisions").label)
    XCTAssertTrue(chat("Lunch on Friday").exists && chat("The review").exists, springboard.debugDescription)
    shot("larry-large")
    // The iPad's SpringBoard reports a large widget's links about a row off (bead context-grabber-505v).
    guard UIDevice.current.userInterfaceIdiom != .pad else { return }

    link("larry-decisions").tap()
    assertDirect(watch(app) { app.navigationBars["Decisions"].isHittable }, "Decisions")
    pressHome(app)
    XCTAssertTrue(link("larry-newest").appears(within: 10))
    link("larry-newest").tap()
    assertDirect(watch(app) { app.navigationBars["Decision"].isHittable }, "the decision", from: "other")
    pressHome(app)
    XCTAssertTrue(chat("Lunch on Friday").appears(within: 10))
    chat("Lunch on Friday").tap()
    assertDirect(watch(app) { app.navigationBars["Lunch on Friday"].isHittable }, "that chat", from: "other")
    pressHome(app)
    XCTAssertTrue(link("larry-new-chat").appears(within: 10))
    link("larry-new-chat").tap()
    assertDirect(watch(app) { app.navigationBars["New chat"].isHittable }, "a new chat", from: "other")
    XCTAssertTrue(app.keyboards.firstMatch.appears(within: 5), "the keyboard is up")
  }

  /// Bead context-grabber-j1ls: the home button returns while SpringBoard is still closing the app, and the widget is
  /// already in SpringBoard's tree, so a tap could go out with the app still in front. Under load that tap was lost
  /// (the chat row's tap never reached the app: no `tap: chat` in its log, the path empty). Every tap after the home
  /// button now waits until the app has left the front; it was still there at the chat row's tap in 15 of 15 runs.
  private func pressHome(_ app: XCUIApplication) {
    XCUIDevice.shared.press(.home)
    let left = XCTNSPredicateExpectation(
      predicate: NSPredicate { object, _ in (object as? XCUIApplication)?.state != .runningForeground }, object: app)
    XCTAssertEqual(XCTWaiter().wait(for: [left], timeout: 10), .completed, "the app left the front after Home")
    print("j1ls: home pressed, app state \(app.state.rawValue)")
  }

  func testTheMediumWidgetShowsTheCountAndTwoChats() throws {
    let app = try launch(cockpit())
    readTheCockpit(app)
    XCUIDevice.shared.press(.home)
    // Bead context-grabber-gly9: read straight after the home button, the home screen could still be drawing its
    // widgets, so a large widget already there counted 0 and then 1 after the add. Count once two reads agree.
    let before = settledCount("larry-decisions")
    let newest = settledCount("larry-newest")
    print("gly9: before the add, larry-decisions \(before), larry-newest \(newest)")
    let rows = chatRows.count
    add(swipes: 3)
    // Bead context-grabber-y5sv: take the widget off again, or every run adds one until the page is full.
    addTeardownBlock { [self] in removeTheNewestMediumWidget() }
    XCTAssertTrue(link("larry-decisions").appears(within: 15), springboard.debugDescription)
    let after = settledCount("larry-decisions")
    let newestAfter = settledCount("larry-newest")
    print("gly9: after the add, larry-decisions \(after), larry-newest \(newestAfter)")
    XCTAssertGreaterThan(after, before, "a new widget")
    XCTAssertEqual(newestAfter, newest, "medium has no decision title, so a large one would fail here")
    if before == 0 { XCTAssertEqual(chatRows.count - rows, 2, "two chats") }
    shot("larry-medium")
  }

  /// Bead context-grabber-gly9: how many of the home screen's elements carry `identifier`, once two reads half a second
  /// apart agree (SpringBoard briefly shows a partial widget tree while it draws), or the last read after 10 s.
  private func settledCount(_ identifier: String) -> Int {
    let query = springboard.descendants(matching: .any).matching(identifier: identifier)
    // The page's icons too: an empty tree read twice is not a settled page.
    let read = { (query.count, self.springboard.icons.count) }
    let deadline = Date().addingTimeInterval(10)
    var last = read()
    while Date() < deadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.5))
      let now = read()
      if now == last, now.1 > 0 { return now.0 }
      last = now
    }
    return last.0
  }

  /// Bead context-grabber-y5sv: removes the medium Larry widget `add(swipes: 3)` put on the home screen. A widget is an
  /// icon named for the app whose value is Widget; the medium one is the short one, and a new widget lands at the top of
  /// the page, so the topmost short one holding the Decisions button is the one this test added.
  /// It runs from the page the test left showing: a second press of the home button there scrolls to another page.
  private func removeTheNewestMediumWidget() {
    let grabberWidgets = springboard.icons.matching(
      NSPredicate(format: "identifier == 'Grabber Native' AND value == 'Widget'")
    )
    let larryWidgets = grabberWidgets.containing(.button, identifier: "larry-decisions")
    let largeHeight: CGFloat = 300
    func mediumWidgets() -> [XCUIElement] {
      larryWidgets.allElementsBoundByIndex.filter { $0.frame.height < largeHeight }
    }
    func logWidgets(_ phase: String) {
      let frames = grabberWidgets.allElementsBoundByIndex.map { widget in
        let frame = widget.frame
        let size = frame.height >= largeHeight ? "large" : (frame.width > frame.height * 1.5 ? "medium" : "small")
        return "\(size) \(frame)"
      }
      print("y5sv: Grabber widgets \(phase): \(frames)")
    }

    let mediumBefore = mediumWidgets()
    let medium = mediumBefore.min { $0.frame.minY < $1.frame.minY }
    guard let medium else { return XCTFail("no medium Larry widget to remove: \(springboard.debugDescription)") }
    let expectedCount = mediumBefore.count - 1
    let hittable = NSPredicate(format: "hittable == true")
    let remove = springboard.buttons["Remove Widget"]
    let confirm = springboard.alerts.buttons["Remove"]
    let menuTimeout: TimeInterval = 5
    let alert = springboard.alerts.firstMatch
    var timedOut: XCUIElement?
    logWidgets("before removal")
    AnimationIdleWait.skippingSpringboardInTeardown {
      medium.press(forDuration: 1.5)
      for (button, leaving) in [(remove, remove), (confirm, alert)] {
        guard pollUntil(hittable, button, timeout: menuTimeout) else {
          timedOut = button
          return
        }
        tap(button, until: leaving)
      }
    }
    if let timedOut {
      failWaitUntil(hittable, timedOut, timeout: menuTimeout, diagnosticApp: springboard)
      return
    }
    guard !alert.exists else { return XCTFail("the Remove alert is still up: \(springboard.debugDescription)") }
    // SpringBoard can briefly expose an empty widget tree while it redraws after the alert closes.
    let deadline = Date().addingTimeInterval(10)
    var count = mediumWidgets().count
    var nextRead = Date().addingTimeInterval(0.5)
    var settledCount: Int?
    while nextRead <= deadline {
      RunLoop.current.run(until: nextRead)
      let previousCount = count
      count = mediumWidgets().count
      if count == expectedCount, count == previousCount {
        settledCount = count
        break
      }
      nextRead = Date().addingTimeInterval(0.5)
    }
    logWidgets("after removal")
    XCTAssertEqual(
      settledCount, expectedCount,
      "the medium Larry widget count settled at one fewer, last read \(count): \(springboard.debugDescription)")
  }

  /// Taps `button` once, then waits up to 5 s for `leaving` to go. A tap lost to an animation is tried once more, 1.5 s
  /// on, and only while the button is still there and hittable, so it never taps an element on its way out.
  private func tap(_ button: XCUIElement, until leaving: XCUIElement) {
    button.tap()
    let start = Date()
    var retapped = false
    while leaving.exists, Date().timeIntervalSince(start) < 5 {
      RunLoop.current.run(until: Date().addingTimeInterval(0.2))
      if !retapped, Date().timeIntervalSince(start) >= 1.5, leaving.exists, button.exists, button.isHittable {
        retapped = true
        button.tap()
      }
    }
  }

  private func openTimer(_ app: XCUIApplication) {
    let path = trace(app, "grabbernative://timer?preset=custom") { app.buttons["STOP"].isHittable }
    XCTAssertEqual(path.last, "there", "the timer is running in front: \(path)")
  }

  private var chatRows: XCUIElementQuery {
    springboard.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'larry-chat-'"))
  }

  private func chat(_ title: String) -> XCUIElement {
    chatRows.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
  }

  /// The launch's own read of the list and the asks, waited for on Chat's list.
  private func readTheCockpit(_ app: XCUIApplication) {
    _ = trace(app, decisionsLink) { app.navigationBars["Decisions"].exists }
    XCTAssertTrue(app.staticTexts[askTitle].appears(within: 20), app.debugDescription)
  }

  private func link(_ id: String) -> XCUIElement { springboard.descendants(matching: .any)[id].firstMatch }

  /// Long press, Edit, Add Widget, search, swipe to the size, Add Widget. The gallery: usage small, usage medium,
  /// Today's hand, Larry medium, Larry large.
  private func add(swipes: Int) {
    let hittable = NSPredicate(format: "hittable == true")
    // On a home screen that already holds a widget there, the press opens that widget's menu: its Edit Home Screen.
    let rearrange = springboard.buttons["com.apple.springboardhome.application-shortcut-item.rearrange-icons"]
    let editMenuTimeout: TimeInterval = 5
    var editMenuTimedOut = false
    let edit = springboard.buttons["Edit"]
    var editTimedOut = false
    AnimationIdleWait.skippingSpringboard(in: self) {
      springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).press(forDuration: 1.5)
      if rearrange.appears(within: 2) {
        guard pollUntil(hittable, rearrange, timeout: editMenuTimeout) else {
          editMenuTimedOut = true
          return
        }
        rearrange.tap()
      }
      // Bead context-grabber-zecx: the home screen's Edit tap waited 919 s for the same animations-idle notice, one
      // step after azis's two; it skips that wait too and waits for the button itself.
      guard edit.appears(within: 5) else { return }
      guard pollUntil(hittable, edit, timeout: 5) else {
        editTimedOut = true
        return
      }
      edit.tap()
    }
    if editMenuTimedOut {
      failWaitUntil(hittable, rearrange, timeout: editMenuTimeout, diagnosticApp: springboard)
      return
    }
    if editTimedOut {
      failWaitUntil(hittable, edit, timeout: 5, diagnosticApp: springboard)
      return
    }
    let addWidget = springboard.buttons["Add Widget"]
    XCTAssertTrue(addWidget.appears(within: 5), springboard.debugDescription)
    addWidget.tap()
    let search = springboard.searchFields.firstMatch
    XCTAssertTrue(search.appears(within: 5), springboard.debugDescription)
    search.tap()
    search.typeText("Grabber")
    let result = springboard.cells.containing(.staticText, identifier: "Grabber Native").firstMatch
    XCTAssertTrue(result.appears(within: 5), springboard.debugDescription)
    result.tap()
    let add = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
    XCTAssertTrue(add.appears(within: 5), springboard.debugDescription)
    for _ in 0..<swipes {
      springboard.swipeLeft()
      sleep(1)
    }
    shot("larry-gallery-\(swipes)")
    add.tap()
    sleep(2)
    let done = springboard.buttons["Done"]
    if done.appears(within: 3) { done.tap() }
    sleep(2)
  }
}
