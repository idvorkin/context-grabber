//  Stories 1799, 2039 and 2040 (bead context-grabber-m6fn): the watch's habit line, what the phone answers and what
//  the line says.

import XCTest

@testable import WatchRelayKit

final class WatchHabitsTests: XCTestCase {
  private let strip: [(name: String, isCounter: Bool)] = [
    ("gym", false), ("meditation", false), ("journal", false), ("balloons", true), ("magic", true),
  ]

  private func habit(_ habits: WatchHabits, _ item: String) -> WatchHabit? {
    habits.habits.first { $0.item == item }
  }

  func testThePhoneAnswersEveryHabitInTheStripsOrder() {
    let habits = WatchHabits(day: "2026-12-06", items: strip, values: [:], daysSince: [:], fixed: [])
    XCTAssertEqual(habits.habits.map(\.item), ["gym", "meditation", "journal", "balloons", "magic"])
    XCTAssertEqual(habits.habits.map(\.isCounter), [false, false, false, true, true])
    XCTAssertEqual(habits.day, "2026-12-06")
  }

  func testACheckCountsFromATapOrFromTodayCountingElsewhere() {
    let habits = WatchHabits(
      day: "d", items: strip, values: ["journal": 1], daysSince: ["gym": 0, "journal": 0, "meditation": 2],
      fixed: ["gym"])
    XCTAssertEqual(habit(habits, "gym")?.value, 1, "the timer's or Health's day counts with no tap")
    XCTAssertEqual(habit(habits, "gym")?.fixed, true)
    XCTAssertEqual(habit(habits, "journal")?.value, 1)
    XCTAssertEqual(habit(habits, "journal")?.fixed, false)
    XCTAssertEqual(habit(habits, "meditation")?.value, 0)
  }

  func testACounterKeepsItsCountAndIsNeverFixed() {
    let habits = WatchHabits(
      day: "d", items: strip, values: ["balloons": 2, "magic": -1], daysSince: ["balloons": 0], fixed: ["balloons"])
    XCTAssertEqual(habit(habits, "balloons")?.value, 2)
    XCTAssertEqual(habit(habits, "balloons")?.fixed, false, "only a check can be supplied by the timer or Health")
    XCTAssertEqual(habit(habits, "magic")?.value, 0, "never below 0")
  }

  func testTheLineSaysDoneCountOrDaysSinceAsThePhonesStripDoes() {
    let habits = WatchHabits(
      day: "d", items: strip, values: ["gym": 1, "balloons": 2],
      daysSince: ["gym": 0, "meditation": 1, "journal": 3, "balloons": 0], fixed: [])
    XCTAssertEqual(habits.habits.map(\.note), ["✓", "1d", "3d", "2", "–"])
    XCTAssertEqual(habits.habits.map(\.counts), [true, false, false, true, false])
  }

  func testACounterAtZeroSaysTheDaysSinceItsLastDay() {
    let habits = WatchHabits(day: "d", items: strip, values: [:], daysSince: ["magic": 4], fixed: [])
    XCTAssertEqual(habit(habits, "magic")?.note, "4d")
  }

  func testTheReadAndTheTapTravelAsTheirOwnRequests() throws {
    for request in [WatchRequest.habits, .habit(item: "journal")] {
      let message = try WatchRelay.message(request)
      XCTAssertEqual(try WatchRelay.request(from: message), request)
    }
    XCTAssertEqual(WatchRequest.habits.kind, "habits")
    XCTAssertEqual(WatchRequest.habit(item: "journal").kind, "habit", "the log names the kind, never the habit")
  }

  func testThePhonesAnswerTravelsWhole() throws {
    let habits = WatchHabits(
      day: "2026-12-06", items: strip, values: ["gym": 1, "balloons": 2], daysSince: ["gym": 0, "journal": 3],
      fixed: ["gym"])
    let message = try WatchRelay.message(WatchReply.habits(habits))
    XCTAssertEqual(try WatchRelay.reply(from: message), .habits(habits))
  }
}
