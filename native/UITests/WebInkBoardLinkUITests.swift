//  Story 569 (#1354): a link to a board of the Cockpit's web ink page opens that page in Safari, not a problem saying
//  the board isn't on this device.

import XCTest

final class WebInkBoardLinkUITests: XCTestCase {
  func testAWebInkBoardsLinkOpensItsPageInSafari() {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_LINK"] = "grabbernative://whiteboard?board=ink-wasn-t"
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launch()
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), "the web board opens in Safari")
    app.activate()
    // Story 1376: by its words, since the list's sync card has Copy error too when the simulator's iCloud fails.
    let missing = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "isn't on this device")).firstMatch
    XCTAssertFalse(missing.appears(within: 3), "no board-missing problem: \(app.debugDescription)")
  }
}
