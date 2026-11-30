//  Story 445 (bug-kit#151): the cog's sheet offers *Updates* under About, and it opens BugKit's Updates screen. The
//  Cockpit is pointed at a bundled page's name, which has no address, so the screen shows "Can't reach the Cockpit"
//  with Retry every time, with no network.

import XCTest

final class SettingsUpdatesUITests: XCTestCase {
  func testUpdatesOpensFromTheCogSheet() throws {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_HOME"] = "settings"
    app.launchEnvironment["GRABBER_COCKPIT_URL"] = "cockpit-bridge-test"
    app.launch()
    XCTAssertTrue(app.navigationBars["Home screen"].appears(within: 10), app.debugDescription)
    let row = app.buttons["home-settings-updates"]
    for _ in 0..<10 where !row.isHittable { app.swipeUp() }  // the Settings list is long: launchers, then About
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "settings-updates-row"
    shot.lifetime = .keepAlways
    add(shot)
    row.tap()
    XCTAssertTrue(app.navigationBars["Updates"].appears(within: 5), app.debugDescription)
    XCTAssertTrue(app.staticTexts["Can't reach the Cockpit"].appears(within: 10), app.debugDescription)
    XCTAssertTrue(app.buttons["Retry"].exists, app.debugDescription)
    let screen = XCTAttachment(screenshot: app.screenshot())
    screen.name = "updates-no-cockpit"
    screen.lifetime = .keepAlways
    add(screen)
  }
}
