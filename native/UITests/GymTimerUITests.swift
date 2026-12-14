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

  func testUprightTargetSizesAndControlRowGaps() throws {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_TIMER_DIAL"] = "sliders"
    app.launch()
    let buttons = app.buttons
    let start = buttons["START"]
    let stop = buttons["STOP"]
    let reset = buttons["RESET"]
    let gear = buttons["timer-settings"]
    let log = buttons["Copy timer log"]
    XCTAssertTrue(start.appears(within: 15), app.debugDescription)

    let chips = ["30 SEC", "1 MIN", "2 MIN", "5-1", "CUSTOM"].map { buttons[$0] }
    let accessory = buttons.matching(NSPredicate(format: "label CONTAINS 'Log Accessory Work'")).firstMatch
    let controls =
      chips + [
        buttons["Done"], gear, log, start, reset, buttons["ROUNDS"], buttons["STOPWATCH"], buttons["SETS"], accessory,
      ]
    for control in controls { assertLargeTarget(control) }
    for chip in chips {
      XCTAssertTrue(chip.isEnabled, chip.label)
      XCTAssertEqual(chip.frame.width, chips[0].frame.width, accuracy: 1, chip.label)
    }
    XCTAssertEqual(log.frame.size, CGSize(width: 44, height: 44))
    XCTAssertEqual(gear.frame.size, log.frame.size)
    tapNearTop(of: gear)
    let settings = app.navigationBars["Timer settings"]
    XCTAssertTrue(settings.appears(within: 5), "the top of the gear opens settings")
    settings.buttons["Done"].tap()

    checkCustomSliders(in: app)
    tapNearTop(of: buttons["30 SEC"])
    XCTAssertTrue(app.descendants(matching: .any)["0:30"].firstMatch.appears(within: 5), "30 SEC changes the face")
    tapNearTop(of: buttons["1 MIN"])
    XCTAssertTrue(app.descendants(matching: .any)["1:00"].firstMatch.appears(within: 5), "1 MIN changes the face")

    assertSideGaps(around: start, leading: reset)
    tapNearTop(of: start)
    XCTAssertTrue(stop.appears(within: 5), "START begins the workout")
    assertSideGaps(around: stop, leading: reset)
    tapNearTop(of: stop)
    XCTAssertTrue(buttons["RESUME"].appears(within: 5), "STOP pauses")
    tapNearTop(of: reset)
    XCTAssertTrue(start.appears(within: 5), "RESET makes it ready")

    tapNearTop(of: buttons["STOPWATCH"])
    tapNearTop(of: start)
    XCTAssertTrue(stop.appears(within: 5), "the stopwatch starts")
    let lap = buttons["LAP"]
    assertSideGaps(around: stop, leading: lap, trailing: reset)
    tapNearTop(of: lap)
    XCTAssertTrue(app.staticTexts["Lap 1"].appears(within: 5), "LAP records a lap")
    tapNearTop(of: reset)
    XCTAssertTrue(start.appears(within: 5), "RESET stops and clears the stopwatch")

    tapNearTop(of: buttons["SETS"])
    if reset.isEnabled { reset.tap() }
    let add = buttons["+1"]
    let undo = buttons["UNDO"]
    tapNearTop(of: add)
    let oneSet = buttons["Sets: 1. Tap to add one."]
    let zeroSets = buttons["Sets: 0. Tap to add one."]
    XCTAssertTrue(oneSet.appears(within: 5), "+1 counts one set")
    assertSideGaps(around: add, leading: undo, trailing: reset)
    tapNearTop(of: undo)
    XCTAssertTrue(zeroSets.appears(within: 5), "UNDO removes the set")
    tapNearTop(of: add)
    tapNearTop(of: reset)
    XCTAssertTrue(zeroSets.appears(within: 5), "RESET clears the sets")
  }

  func testTurnedResetAnswersAnOffCentreTap() throws {
    let app = XCUIApplication.forTests()
    app.launchEnvironment["GRABBER_TIMER"] = "1min"
    app.launchEnvironment["GRABBER_TURN"] = "left"
    app.launch()
    let running = turnedHint("tap to stop", in: app)
    XCTAssertTrue(running.appears(within: 15), app.debugDescription)
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

    let reset = app.buttons["timer-turned-reset"]
    XCTAssertTrue(reset.appears(within: 5), "a tap on the turned face pauses the workout")
    assertLargeTarget(reset)
    tapNearTop(of: reset)
    XCTAssertTrue(turnedHint("tap to start", in: app).appears(within: 5), "RESET readies the workout")
  }

  private func checkCustomSliders(in app: XCUIApplication) {
    for label in ["Work", "Rest", "Rounds"] {
      assertLargeTarget(app.buttons["\(label) less"])
      assertLargeTarget(app.buttons["\(label) more"])
    }
    let work = app.sliders["Work"]
    let before = work.value as? String
    let direction = before == "10:00" ? "less" : "more"
    tapNearTop(of: app.buttons["Work \(direction)"])
    XCTAssertNotEqual(work.value as? String, before, "the Work stepper changes the duration")
    tapNearTop(of: app.buttons[direction == "more" ? "Work less" : "Work more"])
    XCTAssertEqual(work.value as? String, before, "the other Work button restores the duration")
  }

  private func turnedHint(_ label: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
  }

  private func assertLargeTarget(_ control: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    guard control.exists else {
      XCTFail("Missing target: \(control)", file: file, line: line)
      return
    }
    XCTAssertGreaterThanOrEqual(control.frame.height, 44, control.label, file: file, line: line)
    XCTAssertGreaterThanOrEqual(control.frame.width, 44, control.label, file: file, line: line)
  }

  private func assertSideGaps(around center: XCUIElement, leading: XCUIElement, trailing: XCUIElement? = nil) {
    assertLargeTarget(center)
    assertLargeTarget(leading)
    XCTAssertGreaterThanOrEqual(center.frame.minX - leading.frame.maxX, 48, leading.label)
    if let trailing {
      assertLargeTarget(trailing)
      XCTAssertGreaterThanOrEqual(trailing.frame.minX - center.frame.maxX, 48, trailing.label)
    }
  }

  private func tapNearTop(of control: XCUIElement) {
    control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18)).tap()
  }
}
