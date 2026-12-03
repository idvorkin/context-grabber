//  Story 1125 (#633) on the simulator: a PDF delivered to a thread, against the fake Cockpit
//  (scripts/native/test-chat-ui.sh starts it), shows as a file row with its name and opens in the system preview.
//  The name and the fetch's problems are `ChatTests`' (host).

import XCTest

final class ChatFileUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  func testADeliveredPDFIsARowThatOpensIt() throws {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    var request = URLRequest(url: try XCTUnwrap(URL(string: cockpit + "/fake/file-thread")))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = Data("{}".utf8)
    let done = expectation(description: "the fake Cockpit adds the thread")
    URLSession.shared.dataTask(with: request) { _, _, _ in done.fulfill() }.resume()
    wait(for: [done], timeout: 10)

    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_LINK"] = "grabbernative://chat?thread=igor2-88g.633"
    app.launch()
    let row = app.buttons["chat-file"]
    XCTAssertTrue(row.appears(within: 20), app.debugDescription)
    XCTAssertTrue(row.label.contains("Lease.pdf") && row.label.contains("PDF"), row.label)
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "The PDF's row in its thread"
    shot.lifetime = .keepAlways
    add(shot)

    row.tap()
    // The system preview names the file in its own bar; the thread's title is the chat's, so this is the preview.
    let preview = app.navigationBars.matching(NSPredicate(format: "identifier CONTAINS 'Lease'")).firstMatch
    let titled = app.staticTexts.matching(NSPredicate(format: "label == 'Lease.pdf'"))
    let deadline = Date().addingTimeInterval(15)
    while !preview.exists && titled.count < 2 && Date() < deadline { Thread.sleep(forTimeInterval: 0.5) }
    let opened = XCTAttachment(screenshot: app.screenshot())
    opened.name = "The PDF open in the preview"
    opened.lifetime = .keepAlways
    add(opened)
    XCTAssertTrue(preview.exists || titled.count >= 2, "the preview opened: \(app.debugDescription)")
  }

  /// Story 1762 (#1605): in one message a picture draws as a picture, a PDF as its row, and a download the Cockpit
  /// names (Trip.zip, 2.4 MB) as a file row, never a broken picture.
  func testADownloadIsAFileRowWithItsNameAndSize() throws {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    var request = URLRequest(url: try XCTUnwrap(URL(string: cockpit + "/fake/mixed-file-thread")))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = Data("{}".utf8)
    let done = expectation(description: "the fake Cockpit adds the thread")
    URLSession.shared.dataTask(with: request) { _, _, _ in done.fulfill() }.resume()
    wait(for: [done], timeout: 10)

    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = cockpit
    app.launchEnvironment["GRABBER_LINK"] = "grabbernative://chat?thread=igor2-88g.1605"
    app.launch()
    let rows = app.buttons.matching(identifier: "chat-file")
    let deadline = Date().addingTimeInterval(20)
    while rows.count < 2 && Date() < deadline { Thread.sleep(forTimeInterval: 0.5) }
    let labels = rows.allElementsBoundByIndex.map(\.label)
    XCTAssertEqual(labels.count, 2, "the PDF and the download are rows: \(labels)")
    // The message's words aren't the PDF's name, so it shows the name the Cockpit minted (story 1125).
    XCTAssertTrue(labels.contains { $0 == "0000000000000633.pdf, PDF" }, "\(labels)")
    XCTAssertTrue(labels.contains { $0.contains("Trip.zip") && $0.contains("ZIP file · 2.4 MB") }, "\(labels)")
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "A picture, a PDF and a download in one message"
    shot.lifetime = .keepAlways
    add(shot)
  }
}
