//  Stories 1707 and 1708 (server-driven pieces, slice 1; #1564 option A) on the simulator, against the fake Cockpit
//  (scripts/native/test-chat-ui.sh starts it): a thread the Cockpit describes shows both its chips, its long press offers
//  the Cockpit's actions (and not one of a kind this build lacks), and its Archive and then Unarchive reach the Cockpit
//  and take effect (the Cockpit's story 362). Decoding, the three-chip cap, the queue's waiting, ordering and refusals are host tests
//  (`ChatThreadPiecesTests`, `ChatActionQueueTests`). The test leaves the thread live: the fake outlives a test.

import XCTest

final class ChatThreadPiecesUITests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  private let key = "igor2-88g.1707"

  func testADescribedThreadShowsItsChipsAndItsActionsTakeEffect() throws {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    let app = SharedApp.open(
      ["GRABBER_CHAT_URL": cockpit, "GRABBER_INBOX": "open", "GRABBER_SILENT": "1"], for: self
    ) { app in
      for _ in 0..<3 where !app.buttons["inbox-add"].exists {
        app.navigationBars.buttons.element(boundBy: 0).tap()
      }
    }
    let row = app.buttons["chat-thread-\(key)"]
    // Beads context-grabber-ad0w, context-grabber-8m55: the fake Cockpit outlives a class, so the threads earlier
    // classes made (a skill's pinned thread, new chats) sort above this one and push it below the fold, where the list
    // hasn't built its row yet. Wait for the list, then scroll until the row is there.
    XCTAssertTrue(app.buttons["chat-thread-igor2-88g.1268"].appears(within: 20), app.debugDescription)
    for _ in 0..<8 where !row.exists { app.swipeUp() }
    XCTAssertTrue(row.appears(within: 5), app.debugDescription)
    reveal(row, in: app)

    // Story 1707: both chips, in the Cockpit's order, on the row.
    XCTAssertTrue(row.label.contains("Page"), row.label)
    XCTAssertTrue(row.label.contains("ig-mbp-home"), row.label)

    // Story 1708: the long press offers the described actions; a kind this build lacks is left out.
    row.press(forDuration: 1.2)
    XCTAssertTrue(app.buttons["Open PR #1707"].appears(within: 5), app.debugDescription)
    XCTAssertFalse(app.buttons["Teleport"].exists, "an action of a kind this build doesn't know is not offered")
    let archive = app.buttons["chat-thread-action-archive"]
    XCTAssertTrue(archive.exists, app.debugDescription)
    archive.tap()

    // The Cockpit took it: the thread goes to the Done fold.
    let done = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Done (")).firstMatch
    for _ in 0..<8 where !done.exists { app.swipeUp() }
    XCTAssertTrue(done.appears(within: 15), app.debugDescription)
    done.tap()
    let archived = app.buttons["chat-thread-\(key)"]
    XCTAssertTrue(archived.appears(within: 5), app.debugDescription)
    reveal(archived, in: app)
    XCTAssertFalse(archived.label.contains("Not sent yet"), "nothing is left waiting once taken: \(archived.label)")

    // The Cockpit now offers Unarchive in Archive's place: through it, back to live, as the next test expects.
    archived.press(forDuration: 1.2)
    let unarchive = app.buttons["chat-thread-action-unarchive"]
    XCTAssertTrue(unarchive.appears(within: 5), app.debugDescription)
    unarchive.tap()
    XCTAssertTrue(done.waitForNonExistence(timeout: 15), app.debugDescription)
  }

  /// #1576, story 1710: on an iPhone a row takes the screen's width (the inset card's margins left it about 370 of 402
  /// points), and a described thread's chips show their labels whole. GRABBER_SHOTS keeps the list's picture.
  func testOnAnIPhoneTheRowsTakeTheWidth() throws {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    let app = SharedApp.open(
      ["GRABBER_CHAT_URL": cockpit, "GRABBER_INBOX": "open", "GRABBER_SILENT": "1"], for: self
    ) { app in
      for _ in 0..<3 where !app.buttons["inbox-add"].exists {
        app.navigationBars.buttons.element(boundBy: 0).tap()
      }
    }
    guard app.windows.firstMatch.horizontalSizeClass == .compact else {
      throw XCTSkip("an iPad keeps the roomier margins")
    }
    let row = app.buttons["chat-thread-\(key)"]
    for _ in 0..<8 where !row.isHittable { app.swipeUp() }
    XCTAssertTrue(row.appears(within: 20), app.debugDescription)
    shot("chat-list-density-1576")
    let screen = app.windows.firstMatch.frame.width
    XCTAssertGreaterThanOrEqual(row.frame.width, screen * 0.95, "the row is \(row.frame.width) of \(screen) points")
    let title = row.staticTexts["A described page chat"]
    let chip = row.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "ig-mbp-home"))
      .matching(identifier: "chat-thread-chip").firstMatch
    XCTAssertTrue(title.exists && chip.exists, app.debugDescription)
    XCTAssertGreaterThanOrEqual(chip.frame.minY, title.frame.maxY - 1, "chip \(chip.frame), title \(title.frame)")
    XCTAssertTrue(row.frame.contains(chip.frame), "chip \(chip.frame), row \(row.frame)")
    XCTAssertGreaterThanOrEqual(chip.frame.width, 70, "the chip reads whole: \(chip.frame)")
  }

  /// #1577, story 1711: on an iPhone a row's time is compact ("4m", not "4 min. ago"), and *Review* is one small button
  /// on the picker's line rather than a row of its own.
  func testOnAnIPhoneTimesAreCompactAndReviewSitsByThePicker() throws {
    guard let cockpit = ProcessInfo.processInfo.environment["GRABBER_FAKE_COCKPIT"], !cockpit.isEmpty else {
      throw XCTSkip("needs the fake Cockpit: run scripts/native/test-chat-ui.sh")
    }
    let app = SharedApp.open(
      ["GRABBER_CHAT_URL": cockpit, "GRABBER_INBOX": "open", "GRABBER_SILENT": "1"], for: self
    ) { app in
      for _ in 0..<3 where !app.buttons["inbox-add"].exists {
        app.navigationBars.buttons.element(boundBy: 0).tap()
      }
    }
    guard app.windows.firstMatch.horizontalSizeClass == .compact else {
      throw XCTSkip("an iPad keeps the words and the Review line")
    }
    let filter = app.segmentedControls["chat-inbox-filter"]
    for _ in 0..<4 where !filter.isHittable { app.swipeDown() }
    XCTAssertTrue(filter.appears(within: 20), app.debugDescription)
    let review = app.buttons["chat-review-done"]
    XCTAssertTrue(review.appears(within: 10), app.debugDescription)
    XCTAssertEqual(review.frame.midY, filter.frame.midY, accuracy: 6, "Review sits on the picker's line")
    XCTAssertTrue(review.label.contains("look"), "Review says how many look done: \(review.label)")
    XCTAssertTrue(
      review.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]+")).firstMatch.exists,
      "the count shows on the button: \(review.debugDescription)")
    shot("chat-list-density-1577")
    let row = app.buttons["chat-thread-\(key)"]
    for _ in 0..<8 where !row.isHittable { app.swipeUp() }
    XCTAssertTrue(row.appears(within: 10), app.debugDescription)
    XCTAssertFalse(row.label.contains(" ago"), "the time is compact: \(row.label)")
  }

  /// Scrolls until the whole row is on screen and clear of the floating buttons. `isHittable` is true while only a sliver
  /// of a row shows, and a press at its centre then lands off the screen (#1577: a shorter list left this row at y 864
  /// of 874, and its long press opened the thread instead of the menu).
  /// The bottom is the floating buttons' top where they show (bead context-grabber-46no: on the iPad the list's last row
  /// ended at 1114, clear of the buttons at 1118 but past an iPhone-sized 100-point margin, and can't scroll higher).
  private func reveal(_ row: XCUIElement, in app: XCUIApplication) {
    let buttons = app.otherElements["chat-new-bar"]
    let bottom = buttons.exists ? buttons.frame.minY : app.windows.firstMatch.frame.maxY - 100
    for _ in 0..<8 where !row.isHittable || row.frame.maxY > bottom { app.swipeUp() }
    XCTAssertLessThanOrEqual(row.frame.maxY, bottom, "the row is on screen: \(row.frame)")
  }

  private func shot(_ name: String) {
    guard let dir = ProcessInfo.processInfo.environment["GRABBER_SHOTS"] else { return }
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
  }
}
