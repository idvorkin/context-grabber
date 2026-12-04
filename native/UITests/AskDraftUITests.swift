//  Stories 2015 and 2016 (context-grabber-rr2y): words typed for one decision never reach another that an alert or a
//  link opens in its place. An alert's tap and its link take the same route (`AppRoute.ask`), so the link is opened
//  through iOS; the tap itself is `AskPush`'s host tests. The fake Cockpit's /fake/answers says what was sent.

import XCTest

final class AskDraftUITests: XCTestCase {
  private let first = "igor2-88g.881"
  private let second = "igor2-88g.879"

  private struct AnswerLog: Decodable {
    struct Request: Decodable, Equatable {
      let path: String
      let id: String
      let action: String?
      let response: String?
    }

    let answers: [Request]
  }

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

  private func answers(_ cockpit: String) throws -> [AnswerLog.Request] {
    try JSONDecoder().decode(AnswerLog.self, from: call(cockpit, "/fake/answers", nil)).answers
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

  private func launch(tapGuard: TimeInterval? = nil) throws -> (XCUIApplication, String) {
    let cockpit = try XCTUnwrap(ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"])
    _ = try call(cockpit, "/fake/asks", ["open": true])
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launchEnvironment["GRABBER_DECISION_FOLDS"] = "reset"
    if let tapGuard { app.launchEnvironment["GRABBER_DECISION_TAP_GUARD"] = String(tapGuard) }
    app.launch()
    return (app, cockpit)
  }

  func testAnotherDecisionOpenedInPlaceNeverTakesTheWords() throws {
    let (app, cockpit) = try launch()
    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    let field = openOther(app)
    field.tap()
    field.typeText("Thai at noon")

    open(second)
    XCTAssertTrue(card(app, second).waitForExistence(timeout: 15), app.debugDescription)
    let words = app.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'Thai at noon'"))
    XCTAssertEqual(words.count, 0, "the second decision shows the first one's words")

    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    XCTAssertEqual(openOther(app).value as? String, "Thai at noon", "the words are still with their decision")
    XCTAssertEqual(try answers(cockpit), [])
  }

  func testWordsTypedOnTheThreadsCardAreKeptOnTheAlertsCard() throws {
    let (app, cockpit) = try launch()
    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    app.descendants(matching: .any)["ask-open-chat"].tap()
    XCTAssertTrue(
      app.descendants(matching: .any)["ask-open-chat"].waitForNonExistence(timeout: 10), app.debugDescription)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    let threadField = openOther(app)
    threadField.tap()
    threadField.typeText("Thai at noon")

    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(app.descendants(matching: .any)["ask-open-chat"].waitForExistence(timeout: 10), app.debugDescription)
    let field = openOther(app)
    XCTAssertEqual(field.value as? String, "Thai at noon", "the alert's card has the thread card's words")
    field.tap()
    field.typeText("!")
    let words = try XCTUnwrap(field.value as? String)
    XCTAssertEqual(words.filter { $0 != "!" }, "Thai at noon", "typing on keeps them")
    XCTAssertTrue(words.contains("!"), words)
    XCTAssertEqual(try answers(cockpit), [])
  }

  private func closePrompt(_ app: XCUIApplication) -> XCUIElement {
    app.buttons["decision-menu"].firstMatch.tap()
    app.buttons["Close…"].tap()
    let field = app.alerts["Close this decision"].textFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
    return field
  }

  func testACloseReasonStaysWithItsDecision() throws {
    let (app, cockpit) = try launch()
    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    closePrompt(app).typeText("Booked it")
    open(second)
    XCTAssertTrue(card(app, second).waitForExistence(timeout: 15), app.debugDescription)
    let value = closePrompt(app).value as? String
    XCTAssertFalse((value ?? "").contains("Booked"), "the second decision's reason: \(value ?? "")")
    app.alerts.buttons["Cancel"].tap()
    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    XCTAssertEqual(closePrompt(app).value as? String, "Booked it")
    XCTAssertEqual(try answers(cockpit), [])
  }

  func testAnOptionAfterASwapAnswersTheDecisionOnScreen() throws {
    let (app, cockpit) = try launch()
    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    open(second)
    XCTAssertTrue(card(app, second).waitForExistence(timeout: 15), app.debugDescription)
    Thread.sleep(forTimeInterval: 0.6)
    try answerSecond(app, cockpit)
  }

  private func answerSecond(_ app: XCUIApplication, _ cockpit: String) throws {
    let shown = card(app, second)
    let option = shown.buttons["decision-option-yes"]
    XCTAssertTrue(option.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertEqual(try answers(cockpit), [])
    option.tap()
    XCTAssertTrue(shown.waitForNonExistence(timeout: 10), app.debugDescription)
    XCTAssertEqual(
      try answers(cockpit), [.init(path: "/act", id: second, action: "respond", response: "DECISION: Renew")])
  }

  /// Story 1763: taps at the option's spot while another decision swaps in under it. With the guard (stretched here, as
  /// a test's taps are slower than a finger's) nothing is sent; `ASK_DRAFT_TAP_GUARD=0` shows what a tap does
  /// without it. A deliberate tap after the guard answers the new decision.
  func testATapAsTheDecisionSwapsSendsNothing() throws {
    let environment = ProcessInfo.processInfo.environment
    let guardSeconds = try XCTUnwrap(Double(environment["ASK_DRAFT_TAP_GUARD"] ?? "3"))
    XCTAssertTrue(guardSeconds.isFinite && (guardSeconds == 0 || guardSeconds >= 0.6))
    let (app, cockpit) = try launch(tapGuard: guardSeconds)
    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    let option = card(app, first).buttons["decision-option-tacos"]
    XCTAssertTrue(option.waitForExistence(timeout: 5), app.debugDescription)
    // A fixed point on the screen, not the button: the button goes when its decision does.
    let frame = option.frame
    let spot = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY))
    Thread.sleep(forTimeInterval: guardSeconds + 1)

    XCUIDevice.shared.system.open(URL(string: "grabbernative://ask?id=\(second)")!)
    let confirm = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
    if confirm.waitForExistence(timeout: 1) { confirm.tap() }
    let deadline = ContinuousClock.now + .milliseconds(1500)
    var taps = 0
    var dimmed = false
    let dim = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier == %@ AND value == %@", "decision-card-\(second)", "Tap too soon"))
    while ContinuousClock.now < deadline {
      spot.tap()
      taps += 1
      if !dimmed { dimmed = dim.count > 0 }
    }
    Thread.sleep(forTimeInterval: guardSeconds + 1)
    let sent = try answers(cockpit)
    if guardSeconds == 0 {
      XCTAssertEqual(sent.count, 1, "the unguarded swap should send exactly one answer (\(taps) taps): \(sent)")
      let answer = try XCTUnwrap(sent.first)
      XCTAssertEqual(answer.id, second)
      XCTAssertEqual(answer.path, "/act")
      XCTAssertEqual(answer.action, "respond")
      XCTAssertTrue(["DECISION: Renew", "DECISION: Let it lapse"].contains(answer.response ?? ""))
      return
    }
    XCTAssertEqual(sent, [], "a tap during the swap sent a request (\(taps) taps)")
    XCTAssertTrue(dimmed, "a refused tap dimmed the card (\(taps) taps)")
    XCTAssertTrue(card(app, second).waitForExistence(timeout: 15), app.debugDescription)
    try answerSecond(app, cockpit)
  }

  /// Story 1763: the same decision's card coming back (here Back from its chat) starts no new window.
  func testAnOptionAnswersAtOnceAfterBackFromItsChat() throws {
    let guardSeconds: TimeInterval = 3
    let (app, cockpit) = try launch(tapGuard: guardSeconds)
    open(first)
    XCTAssertTrue(card(app, first).waitForExistence(timeout: 15), app.debugDescription)
    Thread.sleep(forTimeInterval: guardSeconds + 0.5)
    app.descendants(matching: .any)["ask-open-chat"].tap()
    XCTAssertTrue(
      app.descendants(matching: .any)["ask-open-chat"].waitForNonExistence(timeout: 10), app.debugDescription)
    app.navigationBars.buttons.element(boundBy: 0).tap()
    let shown = card(app, first)
    let option = shown.buttons["decision-option-tacos"]
    XCTAssertTrue(option.waitForExistence(timeout: 10), app.debugDescription)
    option.tap()
    XCTAssertTrue(shown.waitForNonExistence(timeout: 10), app.debugDescription)
    XCTAssertEqual(
      try answers(cockpit), [.init(path: "/act", id: first, action: "respond", response: "DECISION: Tacos")])
  }
}
