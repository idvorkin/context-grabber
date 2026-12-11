//  Stories 1237, 1240, 1242–1246 on the iPad simulator (spec 2026-11-23-board-interaction-review-design.md, bead
//  context-grabber-8ao5.2): a session reviewed after idle (`GRABBER_WHITEBOARD_REVIEW_IDLE` shortens five minutes to
//  seconds) shows its quiet note only for a finding, here one `GRABBER_WHITEBOARD_REVIEW_FINDING` stands in (a Keep that
//  changed the pen, which the simulator can't make); the note opens the findings, each copyable with *Show me*; a clean
//  review shows nothing, and the Board menu has no review row. The checks themselves are `BoardReviewTests` and the recorder
//  `BoardReviewRecorderTests`, on the host; a real session reviewed after idle is the iPad's.

import XCTest

final class WhiteboardReviewUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  private func launch(_ env: [String: String]) -> XCUIApplication {
    let app = XCUIApplication.forTests(animated: true)
    app.launchEnvironment["GRABBER_WHITEBOARD"] = "open"
    app.launchEnvironment["GRABBER_SILENT"] = "1"
    app.launchEnvironment["GRABBER_CHAT_URL"] = "http://127.0.0.1:65530"
    for (key, value) in env { app.launchEnvironment[key] = value }
    app.launch()
    return app
  }

  /// A new board with the pen picked and one stroke on it.
  private func strokeOnANewBoard(_ app: XCUIApplication) {
    let new = app.buttons["whiteboard-new"]
    XCTAssertTrue(new.appears(within: 20), app.debugDescription)
    new.tap()
    let send = app.buttons["whiteboard-send"]
    XCTAssertTrue(send.appears(within: 10), app.debugDescription)
    sleep(2)
    let pen = app.buttons["Pen"]
    XCTAssertTrue(pen.appears(within: 10), "the tool picker: \(app.debugDescription)")
    if !pen.isSelected {
      pen.tap()
      sleep(1)
    }
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.4))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.4)))
    waitUntil(NSPredicate(format: "label == %@", "Send to Larry, 1 strokes"), send, timeout: 10)
  }

  private func keep(_ app: XCUIApplication, _ name: String) {
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }

  func testAFindingAfterIdleShowsTheNoteAndOpensCopyableWithShowMe() {
    let app = launch(["GRABBER_WHITEBOARD_REVIEW_IDLE": "3", "GRABBER_WHITEBOARD_REVIEW_FINDING": "1"])
    strokeOnANewBoard(app)
    let note = app.buttons["whiteboard-review-note"]
    XCTAssertTrue(note.appears(within: 20), "story 1243: the note after idle: \(app.debugDescription)")
    XCTAssertEqual(note.label, "Reviewed · 1 to look at")
    keep(app, "the review's note")
    note.tap()
    let finding = app.descendants(matching: .any)["whiteboard-review-finding"].firstMatch
    XCTAssertTrue(finding.appears(within: 5), app.debugDescription)
    XCTAssertTrue(finding.label.contains("pen changed"), finding.label)
    let copy = app.buttons["whiteboard-review-copy"].firstMatch
    copy.tap()
    waitUntil(NSPredicate(format: "label == 'Copied'"), copy, timeout: 5)
    app.buttons["whiteboard-review-show"].firstMatch.tap()
    let step = app.descendants(matching: .any)["whiteboard-review-step"]
    XCTAssertTrue(step.appears(within: 5), "story 1245: Show me: \(app.debugDescription)")
    XCTAssertEqual(step.label, "the board before the step")
    app.segmentedControls["whiteboard-review-before-after"].buttons["After"].tap()
    waitUntil(NSPredicate(format: "label == 'the board after the step'"), step, timeout: 5)
    keep(app, "Show me, after")
    app.buttons["Done"].firstMatch.tap()
    app.buttons["whiteboard-review-done"].tap()
    XCTAssertTrue(app.buttons["whiteboard-send"].appears(within: 5), app.debugDescription)
    XCTAssertFalse(note.exists, "story 1243: opened, the note goes")
  }

  /// Stories 1240, 1242: a clean session reviewed after idle shows no note, and the Board menu has no review row.
  /// Story 1254 (bead context-grabber-8ao5.5): a real refold is no finding. A header of two words and an underline is
  /// folded and opened, a line is added at its section's end, a line at the header's indent ends the section, and a
  /// line under that is written; folding again takes the added line and leaves the rest, so the review is clean. The
  /// fold steps name the header's own strokes, so its second word and underline are never read as ink under it.
  func testARefoldOfAnUnderlinedHeaderWithInkAddedAtItsEndIsClean() {
    let app = launch(["GRABBER_WHITEBOARD_REVIEW_IDLE": "20"])
    let new = app.buttons["whiteboard-new"]
    XCTAssertTrue(new.appears(within: 20), app.debugDescription)
    new.tap()
    let send = app.buttons["whiteboard-send"]
    XCTAssertTrue(send.appears(within: 10), app.debugDescription)
    let ghosts = app.buttons["whiteboard-ghosts"]
    if ghosts.appears(within: 5), ghosts.label.hasPrefix("Ask at my pauses: on") { ghosts.tap() }
    sleep(1)
    let pen = app.buttons["Pen"]
    if pen.appears(within: 5), !pen.isSelected { pen.tap() }
    let at = { (x: CGFloat, y: CGFloat) in app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    let line = { (x: CGFloat, to: CGFloat, y: CGFloat, dy: CGFloat) in
      at(x, y).press(forDuration: 0.05, thenDragTo: at(to, y + dy))
    }
    let count = { (n: Int) in
      self.waitUntil(NSPredicate(format: "label == %@", "Send to Larry, \(n) strokes"), send, timeout: 10)
    }
    line(0.15, 0.24, 0.30, 0.02)  // the header's two words, slanted so neither is an underline
    line(0.27, 0.36, 0.30, 0.02)
    line(0.22, 0.40, 0.38, 0.02)  // its section, indented
    count(3)
    line(0.14, 0.37, 0.33, 0)  // the underline that makes it a header
    count(4)
    let marks = { (label: String) in
      app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }
    XCTAssertTrue(marks("Header").appears(within: 5), "a ▾ in the margin: \(app.debugDescription)")
    at(0.025, 0.31).tap()
    XCTAssertTrue(marks("Folded header").appears(within: 5), "it folds: \(app.debugDescription)")
    at(0.025, 0.31).tap()
    XCTAssertTrue(marks("Header").appears(within: 5), "it opens: \(app.debugDescription)")
    line(0.22, 0.38, 0.44, 0.02)  // added at the section's end, indented
    line(0.10, 0.30, 0.52, 0.02)  // at the header's indent: the section ends here
    line(0.22, 0.38, 0.60, 0.02)  // past the end
    count(7)
    at(0.025, 0.31).tap()
    XCTAssertTrue(marks("Folded header").appears(within: 5), "it folds again: \(app.debugDescription)")
    keep(app, "refolded: the added line inside, the rest outside")
    let note = app.buttons["whiteboard-review-note"]
    XCTAssertFalse(note.appears(within: 40), "story 1254: a refold the rules call for is no finding: \(note)")
  }

  func testACleanReviewAfterIdleShowsNothingAndTheMenuHasNoReviewRow() {
    let app = launch(["GRABBER_WHITEBOARD_REVIEW_IDLE": "3"])
    strokeOnANewBoard(app)
    let note = app.buttons["whiteboard-review-note"]
    XCTAssertFalse(note.appears(within: 10), "story 1242: a clean review shows nothing: \(app.debugDescription)")
    app.buttons["whiteboard-board"].tap()
    XCTAssertTrue(app.buttons["whiteboard-tidy"].firstMatch.appears(within: 5), app.debugDescription)
    XCTAssertFalse(
      app.descendants(matching: .any)["whiteboard-review-session"].exists, "story 1240: no review row in the menu")
    keep(app, "the Board menu, no review row")
  }

  /// Stories 1237, 1238 (bead context-grabber-8ao5.3): a board left right after writing is reviewed as it closes, and
  /// the note shows when it opens again, though the board that started the review was gone; the board opens with its
  /// ink, and the next stroke puts the note away.
  func testAReviewStartedOnCloseShowsOnTheNextOpen() {
    let app = launch(["GRABBER_WHITEBOARD_REVIEW_IDLE": "600", "GRABBER_WHITEBOARD_REVIEW_FINDING": "1"])
    strokeOnANewBoard(app)
    sleep(1)
    app.navigationBars.buttons.element(boundBy: 0).tap()
    let card = app.buttons.matching(identifier: "whiteboard-card").firstMatch
    XCTAssertTrue(card.appears(within: 10), app.debugDescription)
    card.tap()
    let note = app.buttons["whiteboard-review-note"]
    XCTAssertTrue(note.appears(within: 15), "the close's review on the next open: \(app.debugDescription)")
    XCTAssertEqual(note.label, "Reviewed · 1 to look at")
    keep(app, "the close's review, shown on the next open")
    let send = app.buttons["whiteboard-send"]
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.6))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.6)))
    waitUntil(NSPredicate(format: "label == %@", "Send to Larry, 2 strokes"), send, timeout: 10)
    // The helper waits for an element to be there; this waits for it to go.
    let gone = Date().addingTimeInterval(5)
    while note.exists, Date() < gone { RunLoop.current.run(until: Date().addingTimeInterval(0.1)) }
    XCTAssertFalse(note.exists, "story 1243: his next stroke puts the note away")
  }
}
