//  #1620, stories 1788–1790: the share card from Safari's own share sheet, with the fake Cockpit's list slow or down.

import XCTest

final class ShareCardUITests: XCTestCase {
  private let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")

  override func setUp() { continueAfterFailure = false }

  private func cockpit() throws -> String {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    return cockpit
  }

  private func shot(_ name: String) {
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }

  private func tell(_ cockpit: String, _ path: String, _ body: String, expecting field: String, _ value: Int) {
    var request = URLRequest(url: URL(string: cockpit + path)!)
    request.httpMethod = "POST"
    request.httpBody = Data(body.utf8)
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(cockpit, forHTTPHeaderField: "Origin")
    let done = expectation(description: "the fake Cockpit took \(path)")
    URLSession.shared.dataTask(with: request) { data, response, error in
      defer { done.fulfill() }
      XCTAssertNil(error)
      XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
      let fields = data.flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: NSNumber] }
      XCTAssertEqual(fields?[field]?.doubleValue, Double(value))
    }.resume()
    wait(for: [done], timeout: 10)
  }

  /// The app's launch leaves the address for the card; Safari then shares the fake's own page.
  private func openCard(_ cockpit: String) {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    app.terminate()
    safari.terminate()
    safari.launch()
    safari.open(URL(string: cockpit + "/fake/page")!)
    let share = safari.buttons["Share"].firstMatch
    // An iPhone's Safari keeps Share in its page menu.
    if !share.waitForExistence(timeout: 5) { safari.buttons["MoreMenuButton"].firstMatch.tap() }
    XCTAssertTrue(share.waitForExistence(timeout: 10), safari.debugDescription)
    share.tap()
    let grabber = safari.descendants(matching: .any)
      .matching(NSPredicate(format: "label BEGINSWITH 'Grabber'")).firstMatch
    XCTAssertTrue(grabber.waitForExistence(timeout: 15), safari.debugDescription)
    grabber.tap()
  }

  /// The text box, not the heading of the same name; a field that grows is a text view.
  private var message: XCUIElement {
    let view = safari.textViews["Message"]
    return view.exists ? view : safari.textFields["Message"]
  }

  private var larry: XCUIElement { safari.buttons["share-chat-igor2-88g.1268"] }

  func testTheCardOpensReadyToTypeAndALateListLeavesItAlone() throws {
    let cockpit = try cockpit()
    tell(cockpit, "/fake/slow", #"{"list": 4}"#, expecting: "list", 4)
    defer { tell(cockpit, "/fake/slow", "{}", expecting: "list", 0) }
    openCard(cockpit)
    XCTAssertTrue(safari.keyboards.firstMatch.waitForExistence(timeout: 5), "the keyboard is up with no tap")
    XCTAssertTrue(safari.buttons["Start a chat"].isEnabled, "Send does not wait for the list")
    let pending = safari.descendants(matching: .any)["Reading your recent chats"].firstMatch
    XCTAssertTrue(pending.exists, "the list is still pending while Send is enabled")
    safari.typeText("first")
    XCTAssertEqual(message.value as? String, "first")
    XCTAssertTrue(pending.exists, "the first words were entered before the list arrived")
    shot("share-card-reading")
    XCTAssertTrue(larry.waitForExistence(timeout: 12), safari.debugDescription)
    safari.typeText(" second")
    XCTAssertEqual(message.value as? String, "first second")
    XCTAssertTrue(safari.buttons["Start a chat"].exists, "New chat is still the choice")
    shot("share-card-listed")
  }

  func testAFailedListIsRetriedWithTheWordsKept() throws {
    let cockpit = try cockpit()
    tell(cockpit, "/fake/down", #"{"status": 502}"#, expecting: "down", 502)
    defer { tell(cockpit, "/fake/down", "{}", expecting: "down", 0) }
    openCard(cockpit)
    XCTAssertTrue(safari.keyboards.firstMatch.waitForExistence(timeout: 5))
    safari.typeText("kept")
    let retry = safari.buttons["Retry"]
    XCTAssertTrue(retry.waitForExistence(timeout: 12), safari.debugDescription)
    XCTAssertTrue(safari.buttons["Copy"].exists)
    XCTAssertTrue(safari.buttons["Start a chat"].isEnabled)
    shot("share-card-failed")
    tell(cockpit, "/fake/down", "{}", expecting: "down", 0)
    if !retry.isHittable { safari.swipeUp() }
    retry.tap()
    XCTAssertTrue(retry.waitForNonExistence(timeout: 10))
    XCTAssertTrue(larry.waitForExistence(timeout: 10), safari.debugDescription)
    XCTAssertEqual(message.value as? String, "kept")
  }
}
