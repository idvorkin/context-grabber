//  Story 082 (2026-12-14): a live call's mute, restart and hang-up are one row of big buttons at the bottom, in thumb
//  reach: each at least 44 pt, in the screen's lower part, mute and hang-up at the row's two ends. A synthetic call
//  (GRABBER_CALL_AUDIO=synthetic) never opens the mic, so this runs on a locked Mac.

import XCTest

final class ChatCallControlsUITests: XCTestCase {
  func testTheCallsControlsAreBigAndAtTheBottomWithHangUpFarFromMute() throws {
    guard let bridge = ProcessInfo.processInfo.environment["GRABBER_FAKE_BRIDGE"], !bridge.isEmpty else {
      throw XCTSkip("needs the fake bridge: run scripts/native/test-chat-ui.sh")
    }
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = "http://127.0.0.1:9"
    app.launchEnvironment["GRABBER_CALL"] = bridge
    app.launchEnvironment["GRABBER_CALL_AUDIO"] = "synthetic"
    app.launchEnvironment["GRABBER_CALL_SECONDS"] = "120"
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launchEnvironment["GRABBER_LIVE_HR_CALLS"] = "0"
    app.launch()
    let status = app.staticTexts["call-status"]
    XCTAssertTrue(status.appears(within: 20), app.debugDescription)
    wait(for: [expectation(for: NSPredicate(format: "label BEGINSWITH 'live'"), evaluatedWith: status)], timeout: 20)

    let mute = app.buttons["call-mute"]
    let restart = app.buttons["call-restart"]
    let hangUp = app.buttons["call-hang-up"]
    for button in [mute, restart, hangUp] { XCTAssertTrue(button.appears(within: 5), app.debugDescription) }
    let screen = app.windows.firstMatch.frame
    for button in [mute, restart, hangUp] {
      let f = button.frame
      XCTAssertGreaterThanOrEqual(f.width, 44, "\(button.identifier) is wide enough: \(f)")
      XCTAssertGreaterThanOrEqual(f.height, 44, "\(button.identifier) is tall enough: \(f)")
      XCTAssertGreaterThan(f.minY, screen.height * 0.6, "\(button.identifier) is in thumb reach: \(f) in \(screen)")
      XCTAssertLessThanOrEqual(f.maxY, screen.maxY, "\(button.identifier) is on screen: \(f)")
    }
    XCTAssertGreaterThan(hangUp.frame.minX - mute.frame.maxX, 120, "hang-up is far from mute")
    XCTAssertLessThan(mute.frame.midX, restart.frame.midX)
    XCTAssertLessThan(restart.frame.midX, hangUp.frame.midX)
    XCTAssertEqual(hangUp.label, "Hang up")
    XCTAssertEqual(restart.label, "Restart call")

    // Mute answers and keeps the call; a second tap unmutes.
    XCTAssertEqual(mute.label, "Mute")
    mute.tap()
    XCTAssertTrue(app.buttons["Unmute"].appears(within: 5), app.debugDescription)
    XCTAssertTrue(status.label.hasPrefix("live"), "muting keeps the call: \(status.label)")
    app.buttons["Unmute"].tap()
    XCTAssertTrue(app.buttons["Mute"].appears(within: 5), app.debugDescription)

    hangUp.tap()
    XCTAssertTrue(app.buttons["call-larry"].appears(within: 10), app.debugDescription)
    XCTAssertFalse(app.buttons["call-hang-up"].exists, "the row goes with the call")
  }
}
