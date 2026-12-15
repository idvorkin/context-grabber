//  Story 1837 (bead context-grabber-dev, #897): a sentence the agent doesn't have 8 seconds after it was sent says
//  *not heard yet*, and drops in marked *heard* when the agent has it after all. The fake bridge's `/unheard` path is a
//  slow agent: the sentence is finished 5 s into the call (*sent*), and heard only 18 s after that. A synthetic call
//  (GRABBER_CALL_AUDIO=synthetic) never opens the mic, so this runs on a locked Mac.

import XCTest

final class ChatCallTurnMarkUITests: XCTestCase {
  func testASentSentenceSaysNotHeardYetThenHeardWhenTheAgentHasIt() throws {
    guard let bridge = ProcessInfo.processInfo.environment["GRABBER_FAKE_BRIDGE"], !bridge.isEmpty else {
      throw XCTSkip("needs the fake bridge: run scripts/native/test-chat-ui.sh")
    }
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_CHAT_URL"] = "http://127.0.0.1:9"
    app.launchEnvironment["GRABBER_CALL"] = bridge + "/unheard"
    app.launchEnvironment["GRABBER_CALL_AUDIO"] = "synthetic"
    app.launchEnvironment["GRABBER_CALL_SECONDS"] = "120"
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launchEnvironment["GRABBER_LIVE_HR_CALLS"] = "0"
    app.launch()

    let sent = app.staticTexts["call-live-sent"]
    XCTAssertTrue(sent.appears(within: 20), "the finished sentence shows sent: \(app.debugDescription)")
    XCTAssertTrue(app.staticTexts["are you there"].firstMatch.exists, "beside his words in the live line")

    let unheard = app.staticTexts["call-live-unheard"]
    XCTAssertTrue(unheard.appears(within: 15), "8 s on, the agent still without it: \(app.debugDescription)")
    XCTAssertEqual(unheard.label, "not heard yet")
    XCTAssertFalse(sent.exists, "the mark replaces sent")
    XCTAssertTrue(app.staticTexts["are you there"].firstMatch.isHittable, "his words stay readable")
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "not heard yet"
    shot.lifetime = .keepAlways
    add(shot)

    // The fake agent has it 18 s after it was sent: an Igor row marked heard, the live line empty again.
    XCTAssertTrue(app.staticTexts["Sorry, I'm here now."].appears(within: 20), app.debugDescription)
    XCTAssertFalse(unheard.exists, "the mark goes when the agent has the sentence")
    XCTAssertTrue(app.staticTexts["listening…"].exists, "the live line is empty again")

    app.buttons["call-hang-up"].tap()
    XCTAssertTrue(app.buttons["call-larry"].appears(within: 10), app.debugDescription)
  }
}
