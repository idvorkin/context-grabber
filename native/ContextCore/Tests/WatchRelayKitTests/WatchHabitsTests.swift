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

  func testACheckCountsOnlyByThePhonesResolvedValue() {
    let habits = WatchHabits(
      day: "d", items: strip, values: ["gym": 1, "journal": 1], daysSince: ["gym": 0, "journal": 0, "meditation": 0],
      fixed: ["gym"])
    XCTAssertEqual(habit(habits, "gym")?.value, 1, "the phone sends the timer's or Health's day as the value")
    XCTAssertEqual(habit(habits, "gym")?.fixed, true)
    XCTAssertEqual(habit(habits, "journal")?.value, 1)
    XCTAssertEqual(habit(habits, "journal")?.fixed, false)
    XCTAssertEqual(habit(habits, "meditation")?.value, 0, "a day count of 0 alone doesn't make it count")
    XCTAssertEqual(habit(habits, "meditation")?.counts, false)
    XCTAssertEqual(habit(habits, "meditation")?.note, "0d")
    let decoded = WatchHabit(item: "journal", isCounter: false, value: 0, daysSince: 0, fixed: false)
    XCTAssertFalse(decoded.counts, "the watch draws the phone's value, never a check of its own")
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

  func testOnlyTheWatchsOwnTodayIsToday() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
    // 2026-12-06 23:30 in Los Angeles is 2026-12-07 07:30 UTC.
    let lateEvening = Date(timeIntervalSince1970: 1_796_628_600)
    XCTAssertEqual(WatchHabits.day(of: lateEvening, calendar: calendar), "2026-12-06")
    XCTAssertTrue(WatchHabits(day: "2026-12-06", habits: []).isToday(lateEvening, calendar: calendar))
    XCTAssertFalse(
      WatchHabits(day: "2026-12-05", habits: []).isToday(lateEvening, calendar: calendar),
      "a kept read from yesterday is never today's")
  }

  func testACounterAtZeroSaysTheDaysSinceItsLastDay() {
    let habits = WatchHabits(day: "d", items: strip, values: [:], daysSince: ["magic": 4], fixed: [])
    XCTAssertEqual(habit(habits, "magic")?.note, "4d")
  }

  func testTheReadAndTheTapUseTheWatchConnectivityBody() throws {
    let cases: [(WatchRequest, String)] = [
      (.habits, #"{"habits":{}}"#),
      (.habit(item: "journal"), #"{"habit":{"item":"journal"}}"#),
    ]
    for (request, json) in cases {
      XCTAssertEqual(try WatchRelay.request(from: ["body": Data(json.utf8)]), request)
      try assertBody(WatchRelay.message(request), equals: json)
    }
    XCTAssertEqual(WatchRequest.habits.kind, "habits")
    XCTAssertEqual(WatchRequest.habit(item: "journal").kind, "habit", "the log names the kind, never the habit")
  }

  func testThePhonesAnswerUsesTheWatchConnectivityBody() throws {
    let json = """
      {"habits":{"_0":{"day":"2026-12-06","habits":[
        {"item":"gym","isCounter":false,"value":1,"daysSince":0,"fixed":true},
        {"item":"magic","isCounter":true,"value":0,"fixed":false}
      ]}}}
      """
    let habits = WatchHabits(
      day: "2026-12-06",
      habits: [
        WatchHabit(item: "gym", isCounter: false, value: 1, daysSince: 0, fixed: true),
        WatchHabit(item: "magic", isCounter: true, value: 0, daysSince: nil, fixed: false),
      ])
    XCTAssertEqual(try WatchRelay.reply(from: ["body": Data(json.utf8)]), .habits(habits))
    try assertBody(WatchRelay.message(WatchReply.habits(habits)), equals: json)
  }

  private func assertBody(
    _ message: [String: Any], equals json: String, file: StaticString = #filePath, line: UInt = #line
  ) throws {
    XCTAssertEqual(Array(message.keys), ["body"], file: file, line: line)
    let data = try XCTUnwrap(message["body"] as? Data, file: file, line: line)
    let actual = try JSONSerialization.jsonObject(with: data) as? NSDictionary
    let expected = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary)
    XCTAssertEqual(actual, expected, file: file, line: line)
  }
}
