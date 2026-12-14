//  Story 183 (#148): upright, a tap on the time pauses and resumes the workout, as it does on its side.
//  Story 188 (#791), a workout surviving leaving the timer, is a host test now (TimerSessionTests).
//  Story 194: every control at least 44 pt for sweaty hands, and RESET well clear of START/STOP.

import XCTest

final class GymTimerUITests: XCTestCase {
  func testTapTheTimeUprightPausesAndResumes() throws {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_TIMER"] = "30,10,3"
    app.launchEnvironment["GRABBER_TURN"] = "upright"
    app.launch()
    let face = app.descendants(matching: .any).matching(identifier: "timer-face").firstMatch
    XCTAssertTrue(face.appears(within: 15), app.debugDescription)
    XCTAssertTrue(app.buttons["STOP"].appears(within: 10), "the hook starts the workout")
    face.tap()
    XCTAssertTrue(app.buttons["RESUME"].appears(within: 5), "a tap on the time pauses")
    face.tap()
    XCTAssertTrue(app.buttons["STOP"].appears(within: 5), "a second tap resumes")
  }

  func testEveryControlIsBigEnoughAndResetIsClearOfStop() throws {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_TIMER"] = "30,10,3"
    app.launchEnvironment["GRABBER_TURN"] = "upright"
    app.launch()
    let stop = app.buttons["STOP"]
    XCTAssertTrue(stop.appears(within: 15), app.debugDescription)

    let controls: [(String, XCUIElement)] = [
      ("Done", app.buttons["Done"]), ("gear", app.buttons["timer-settings"]), ("Log", app.buttons["Copy timer log"]),
      ("30 SEC", app.buttons["30 SEC"]), ("1 MIN", app.buttons["1 MIN"]), ("2 MIN", app.buttons["2 MIN"]),
      ("5-1", app.buttons["5-1"]), ("CUSTOM", app.buttons["CUSTOM"]), ("RESET", app.buttons["RESET"]),
      ("STOP", stop), ("ROUNDS", app.buttons["ROUNDS"]), ("STOPWATCH", app.buttons["STOPWATCH"]),
      ("SETS", app.buttons["SETS"]),
      (
        "Log Accessory Work",
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Log Accessory Work'")).firstMatch
      ),
    ]
    for (name, control) in controls {
      XCTAssertTrue(control.exists, "\(name) is on screen: \(app.debugDescription)")
      XCTAssertGreaterThanOrEqual(control.frame.height, 44, "\(name) is tall enough: \(control.frame)")
      XCTAssertGreaterThanOrEqual(control.frame.width, 44, "\(name) is wide enough: \(control.frame)")
    }
    let reset = app.buttons["RESET"]
    XCTAssertGreaterThanOrEqual(
      stop.frame.minX - reset.frame.maxX, 48, "RESET \(reset.frame) is clear of STOP \(stop.frame)")

    // The same behaviour as before: STOP pauses, RESET makes the workout ready again.
    stop.tap()
    XCTAssertTrue(app.buttons["RESUME"].appears(within: 5), "STOP pauses")
    reset.tap()
    XCTAssertTrue(app.buttons["START"].appears(within: 5), "RESET makes it ready")
  }
}
