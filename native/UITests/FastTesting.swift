//  What keeps the UI tests quick (story 673).

import XCTest

extension XCUIElement {
  /// Like `waitForExistence`, whose first look comes about a second in even when the element is already there.
  func appears(within timeout: TimeInterval) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    repeat {
      if exists { return true }
      RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    } while Date() < deadline
    return exists
  }

  /// The other way round: true once the element is gone, looking every 0.1 s (bead context-grabber-u76). `waitUntil`
  /// reads a missing element as "not yet", so it can't wait for a disappearance, and XCTest's predicate expectation
  /// looks about once a second.
  func disappears(within timeout: TimeInterval) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    repeat {
      if !exists { return true }
      RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    } while Date() < deadline
    return !exists
  }
}

extension XCTestCase {
  /// Waits for `predicate` to hold for `object`, looking every 0.1 s, and fails the test at `timeout` as
  /// `waitForExpectations` would. XCTest's predicate expectation looks about once a second, so each of its waits costs
  /// up to a second more than the app takes (story 673). A missing element reads as "not yet": to wait for one to
  /// go away, use `disappears(within:)`.
  func waitUntil(
    _ predicate: NSPredicate, _ object: Any?, timeout: TimeInterval, diagnosticApp: XCUIApplication? = nil,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    if !pollUntil(predicate, object, timeout: timeout) {
      failWaitUntil(predicate, object, timeout: timeout, diagnosticApp: diagnosticApp, file: file, line: line)
    }
  }

  func pollUntil(_ predicate: NSPredicate, _ object: Any?, timeout: TimeInterval) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    // An element that is gone for a moment (mid-navigation) reads as not yet, rather than failing on the read.
    let element = object as? XCUIElement
    while !(element.map { $0.exists } ?? true) || !predicate.evaluate(with: object) {
      guard Date() < deadline else { return false }
      RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    }
    return true
  }

  func failWaitUntil(
    _ predicate: NSPredicate, _ object: Any?, timeout: TimeInterval, diagnosticApp: XCUIApplication?,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    // What it was, so a miss says where it went (7 Nov: two misses showed only what was wanted).
    let element = object as? XCUIElement
    let seen = element.map { $0.exists ? "label is \"\($0.label)\"" : "element not found" } ?? "no element"
    // #850: and the screen and its tree as they were, kept in the result, so a flaky miss shows what covered it.
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.name = "waitUntil miss"
    shot.lifetime = .keepAlways
    add(shot)
    let description = (diagnosticApp ?? XCUIApplication()).debugDescription
    let tree = XCTAttachment(string: description)
    tree.name = "waitUntil miss: the app's tree"
    tree.lifetime = .keepAlways
    add(tree)
    let details = diagnosticApp == nil ? "" : "\n\(description)"
    XCTFail("not within \(timeout) s: \(predicate.predicateFormat); \(seen)\(details)", file: file, line: line)
  }
}

extension XCUIApplication {
  /// The app as every UI test launches it: UIKit's animations off, so a screen, sheet or menu is there at once rather
  /// than after its slide (story 754; the chat suite went from about 243 s to 193 s). `animated` keeps them.
  /// ponytail: the whiteboard's classes keep their animations. Without the Board menu's closing animation a stroke
  /// after it counted 2 where 1 was drawn (PaperLines, iPad simulator, 2026-11-10), so the menu's closing tap may reach
  /// the canvas. Turn them off there once #850's responder fight is settled, and measure again.
  /// A new board starts bare, as before #915, so a board's pixels are read against plain paper; the grid a new board
  /// really opens with is `WhiteboardPaperLinesUITests.testANewBoardOpensWithTheGrid`, which drops this (story 410).
  /// A call a test places dials TEST-NET-1 (RFC 5737), never Igor's bridge (context-grabber-0mn): routed nowhere, the
  /// socket waits out its ten seconds rather than failing at once and filing an automatic report. A test that wants a
  /// bridge names its fake one with `GRABBER_CALL`, which wins.
  static func forTests(animated: Bool = false) -> XCUIApplication {
    AnimationIdleWait.restoreSpringboardWait()
    let app = XCUIApplication()
    if !animated { app.launchEnvironment["GRABBER_NO_ANIMATIONS"] = "1" }
    // Story 1912: the session log names the test that launched it.
    app.launchEnvironment["GRABBER_UI_TEST"] = UITestNames.running
    // Story 1924: nor does XCTest wait for the glass's never-ending animations after each step.
    AnimationIdleWait.install()
    AnimationIdleWait.skip = !animated
    app.launchEnvironment["GRABBER_WHITEBOARD_GRID"] = "off"
    app.launchEnvironment["GRABBER_CALL_BRIDGE"] = "ws://192.0.2.1:8780"
    // Story 1630 (bead context-grabber-8dnk): no Health refresh at launch, so HealthKit's own simulator crash
    // (bead context-grabber-2xyj) fails only the tests about Health. `GRABBER_MIRROR` still grabs its fixture week.
    app.launchEnvironment["GRABBER_HEALTH"] = "off"
    // Bead context-grabber-suf2: the live heart-rate switch is a saved setting, so one test turning it on left every
    // later call on this simulator opening Exercise Analyzer and bouncing back, mid-tap. Off unless a test turns it on.
    app.launchEnvironment["GRABBER_LIVE_HR_CALLS"] = "0"
    // Story 1794: no test finds another's unsent words in a bar. `ChatDraftUITests` turns this back on.
    app.launchEnvironment["GRABBER_CHAT_DRAFTS"] = "off"
    return app
  }
}

/// Story 1912 (bead context-grabber-q3fy): the test running now, as `Class/testName`, which `forTests()` hands to the
/// app so its session log says which test launched it. Each UI test bundle names this its principal class
/// (`INFOPLIST_KEY_NSPrincipalClass`), so XCTest makes one when the bundle loads, before the first test starts.
@objc(GrabberUITestNames)
final class UITestNames: NSObject, XCTestObservation {
  nonisolated(unsafe) static var running: String?

  override init() {
    super.init()
    XCTestObservationCenter.shared.addTestObserver(self)
  }

  func testCaseWillStart(_ testCase: XCTestCase) {
    Self.running = Self.slashed(testCase.name)
  }

  func testCaseDidFinish(_ testCase: XCTestCase) {
    Self.running = nil
  }

  /// "-[Class testName]" as `Class/testName`, the form `-only-testing:` takes.
  private static func slashed(_ name: String) -> String? {
    guard let match = name.wholeMatch(of: #/-\[(?:\w+\.)*(\w+) (\w+)\]/#) else { return nil }
    return "\(match.1)/\(match.2)"
  }
}

extension XCTestCase {
  /// Story 673: until a board on paper has saved its ink, as its page number's value says, in place of a fixed second
  /// past the save. Asked after the stroke is counted, so the ink is already marked unsaved.
  func waitForTheSave(
    _ app: XCUIApplication, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line
  ) {
    waitUntil(
      NSPredicate(format: "value == 'saved'"),
      app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Page '")).firstMatch, timeout: timeout,
      file: file,
      line: line)
  }
}

/// Story 672: one running app for a class's tests, so each test after the first skips its launch (5-9 s each in the
/// timing study). A test gets the running app back through `back`, the class's own way to the screen its launch hook
/// lands on (a Back tap, say). Not a link home: XCTest then waited 33 s for the app to idle, more than a launch. A fresh
/// launch instead when there is no app yet, the class or the environment differs, or the last test on it failed (its
/// state is then unknown). Tests about what survives a restart launch for themselves.
enum SharedApp {
  private static var app: XCUIApplication?
  private static var owner = ""
  private static var environment: [String: String] = [:]
  private static var spoiled = false

  /// `environment` goes on top of `XCUIApplication.forTests()`'s.
  static func open(
    _ environment: [String: String], for test: XCTestCase, back: (XCUIApplication) -> Void
  ) -> XCUIApplication {
    let owner = String(describing: type(of: test))
    test.addTeardownBlock {
      if (test.testRun?.totalFailureCount ?? 1) > 0 { spoiled = true }
    }
    if let app, !spoiled, owner == self.owner, environment == self.environment, app.state == .runningForeground {
      app.launchEnvironment["GRABBER_UI_TEST"] = UITestNames.running
      back(app)
      return app
    }
    let fresh = XCUIApplication.forTests()
    fresh.launchEnvironment.merge(environment) { $1 }
    fresh.launch()
    (self.app, self.owner, self.environment, spoiled) = (fresh, owner, environment, false)
    return fresh
  }
}

/// Bead context-grabber-rr2y: what was typed on one decision's card, and the card that then opens over it, the fake
/// Cockpit's igor2-88g.879.
extension XCTestCase {
  func typeUnderOther(_ app: XCUIApplication) {
    let other = app.buttons["decision-other"]
    XCTAssertTrue(other.appears(within: 15), app.debugDescription)
    other.tap()
    let words = otherWords(app)
    XCTAssertTrue(words.appears(within: 5), app.debugDescription)
    words.tap()
    words.typeText("half an answer")
    XCTAssertEqual(words.value as? String, "half an answer")
  }

  func askToClose(_ app: XCUIApplication) {
    let menu = app.buttons["decision-menu"].firstMatch
    XCTAssertTrue(menu.appears(within: 15), app.debugDescription)
    menu.tap()
    app.buttons["Close…"].tap()
    let reason = app.alerts["Close this decision"].textFields.firstMatch
    XCTAssertTrue(reason.appears(within: 5), app.debugDescription)
    reason.typeText("half a reason")
  }

  /// B's card, with Other shut; opened, its field is empty.
  func assertFreshCard(_ app: XCUIApplication) {
    XCTAssertTrue(app.staticTexts["Renew the gym for a year?"].appears(within: 15), app.debugDescription)
    XCTAssertFalse(app.staticTexts["Lunch on Friday: where?"].exists, "only B's card")
    XCTAssertTrue(otherWords(app).waitForNonExistence(timeout: 2), "B's Other is shut")
    app.buttons["decision-other"].tap()
    let words = otherWords(app)
    XCTAssertTrue(words.appears(within: 5), app.debugDescription)
    let value = words.value as? String ?? ""
    XCTAssertTrue(value.isEmpty || value == "Your own answer", "B's field is empty, not \(value)")
  }

  func assertCloseIsGone(_ app: XCUIApplication) {
    XCTAssertTrue(app.alerts["Close this decision"].waitForNonExistence(timeout: 5), "B's Close is shut")
    XCTAssertTrue(app.staticTexts["Renew the gym for a year?"].appears(within: 15), app.debugDescription)
  }

  private func otherWords(_ app: XCUIApplication) -> XCUIElement {
    app.textViews["decision-other-words"].exists
      ? app.textViews["decision-other-words"] : app.textFields["decision-other-words"]
  }
}
