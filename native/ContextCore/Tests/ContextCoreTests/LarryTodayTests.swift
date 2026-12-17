// Stories 2061–2064: the Larry today widget's reading of the Cockpit's /widget/larry.json. The oracle is the spec's
// *What Igor sees*, *Taps*, *How fresh it is* and *Never a made-up number*; the fixture is the shape of cockpit PR #98.

import ContextCore
import XCTest

final class LarryTodayTests: XCTestCase {
  private let cockpit = URL(string: "https://c-5004.squeaker-teeth.ts.net")
  private let readAt = Date(timeIntervalSince1970: 1_797_000_000)

  private var pacific: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
    return calendar
  }

  private func fixture() throws -> Data {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent(
      "Fixtures/larry-today.json")
    return try Data(contentsOf: url)
  }

  private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) throws -> Date {
    try XCTUnwrap(pacific.date(from: DateComponents(year: y, month: m, day: d, hour: hour)))
  }

  private func read(_ json: String) throws -> LarryToday {
    try LarryToday.read(Data(json.utf8), at: readAt, cockpit: cockpit)
  }

  // MARK: Reading the feed

  func testTheFixtureReadsAsTheWidgetShowsIt() throws {
    let today = try LarryToday.read(fixture(), at: readAt, cockpit: cockpit)
    XCTAssertEqual(today.top, ["Ship the Larry today widget", "Walk after lunch", "Call Mom"], "three, none blank")
    XCTAssertEqual(today.asks.map(\.title), ["Lunch on Friday: where?", "Decision", "A link elsewhere"])
    XCTAssertEqual(today.asks.map(\.thread), ["igor2-88g.878", "igor2-88g.881", nil])
    XCTAssertNil(today.asks[2].url, "a link off the Cockpit is dropped")
    XCTAssertEqual(today.body.weightLb, 185)
    XCTAssertEqual(today.body.goalLb, 180)
    XCTAssertEqual(today.body.lastWorkout, "2026-12-13")
    XCTAssertEqual(today.weightText, "185 lb")
    XCTAssertEqual(today.weightLabel, "Weight, goal 180")
    XCTAssertEqual(
      today.prioritiesURL?.absoluteString, "https://c-5004.squeaker-teeth.ts.net:8444/session/7d7f837c3898ed37")
    XCTAssertEqual(today.readAt, readAt)
    XCTAssertEqual(LarryToday.countText(today), "3")
    XCTAssertEqual(LarryToday.decisionsText(today), "3 decisions")
  }

  func testAnEmptyBodyAndNullsAreDashesNeverZero() throws {
    let today = try read(#"{"ok":true,"top":[],"asks":[],"body":{"weight_lb":null,"days_since_workout":"x"}}"#)
    XCTAssertEqual(today.weightText, "–")
    XCTAssertEqual(today.weightLabel, "Weight")
    XCTAssertEqual(today.workoutText(now: readAt, calendar: pacific), "–")
    XCTAssertEqual(LarryToday.decisionsText(today), "0 decisions", "a real read of none is 0")
    let bare = try read(#"{"top":[1,"One"],"asks":["not an object"],"body":[]}"#)
    XCTAssertEqual(bare.top, ["One"])
    XCTAssertEqual(bare.asks.map(\.title), ["Decision"])
    XCTAssertEqual(bare.body, LarryToday.Body())
  }

  func testAnotherShapeIsAFailedReadNotAnEmptyOne() {
    for json in [#"{"ok":false}"#, "<html>404</html>", #"{"top":"one","asks":[]}"#, ""] {
      XCTAssertThrowsError(try read(json), json)
    }
  }

  func testBeforeAnyReadTheCountIsADash() {
    XCTAssertEqual(LarryToday.countText(nil), "–")
    XCTAssertEqual(LarryToday.decisionsText(nil), "– decisions")
  }

  func testOneDecisionAndOneDayAreSingular() throws {
    let today = try read(#"{"top":[],"asks":[{"title":"A"}],"body":{"days_since_workout":1}}"#)
    XCTAssertEqual(LarryToday.decisionsText(today), "1 decision")
    XCTAssertEqual(today.workoutText(now: readAt), "1 day")
  }

  // MARK: How fresh it is

  func testTheDaysSinceTheWorkoutCountOnFromItsDate() throws {
    let today = try LarryToday.read(fixture(), at: readAt, cockpit: cockpit)
    XCTAssertEqual(today.daysSinceWorkout(now: try day(2026, 12, 16), calendar: pacific), 3)
    XCTAssertEqual(today.daysSinceWorkout(now: try day(2026, 12, 17, hour: 0), calendar: pacific), 4, "next day")
    XCTAssertEqual(today.daysSinceWorkout(now: try day(2026, 12, 13, hour: 23), calendar: pacific), 0)
    XCTAssertEqual(today.workoutText(now: try day(2026, 12, 16), calendar: pacific), "3 days")
  }

  func testAReadingOverTwoHoursOldIsOld() throws {
    let today = try LarryToday.read(fixture(), at: readAt, cockpit: cockpit)
    XCTAssertFalse(today.isOld(now: readAt.addingTimeInterval(2 * 60 * 60)))
    XCTAssertTrue(today.isOld(now: readAt.addingTimeInterval(2 * 60 * 60 + 1)))
  }

  func testAKeptReadingComesBackTheSame() throws {
    let today = try LarryToday.read(fixture(), at: readAt, cockpit: cockpit)
    XCTAssertEqual(LarryToday.decode(today.encoded()), today)
    XCTAssertNil(LarryToday.decode(Data("junk".utf8)))
    XCTAssertNil(LarryToday.decode(nil))
  }

  // MARK: Where a tap goes

  func testADecisionOpensItsThreadAndOneWithoutOpensDecisions() throws {
    let today = try LarryToday.read(fixture(), at: readAt, cockpit: cockpit)
    XCTAssertEqual(LarryToday.link(for: today.asks[0]), "grabbernative://larry?open=chat&id=igor2-88g.878")
    XCTAssertEqual(LarryToday.link(for: today.asks[2]), "grabbernative://larry?open=decisions")
    XCTAssertEqual(LarryToday.decisionsLink, "grabbernative://larry?open=decisions")
    for link in [LarryToday.link(for: today.asks[0]), LarryToday.decisionsLink] {
      XCTAssertTrue(AppLink.parse(link).understood, link)
    }
  }

  func testAPriorityOpensThePrioritiesPageOrDecisionsWithout() throws {
    let today = try LarryToday.read(fixture(), at: readAt, cockpit: cockpit)
    XCTAssertEqual(today.prioritiesLink, "https://c-5004.squeaker-teeth.ts.net:8444/session/7d7f837c3898ed37")
    let none = try read(#"{"top":["One"],"asks":[],"priorities_url":"https://elsewhere.example/p"}"#)
    XCTAssertNil(none.prioritiesURL, "off the Cockpit")
    XCTAssertEqual(none.prioritiesLink, LarryToday.decisionsLink)
  }

  func testTheCockpitASimulatorWasGivenCountsAsTheCockpit() throws {
    let local = try LarryToday.read(
      Data(#"{"top":[],"asks":[{"title":"A","url":"http://localhost:8798/#thread/igor2-88g.629"}]}"#.utf8),
      at: readAt, cockpit: URL(string: "http://localhost:8798"))
    XCTAssertEqual(local.asks.first?.thread, "igor2-88g.629")
    let real = try read(#"{"top":[],"asks":[{"title":"A","url":"http://localhost:8798/#thread/igor2-88g.629"}]}"#)
    XCTAssertNil(real.asks.first?.url, "localhost is not the real Cockpit")
  }

  func testAThreadLinkNeedsTheThreadFragment() throws {
    let today = try read(
      #"{"top":[],"asks":[{"title":"A","url":"https://c-5004.squeaker-teeth.ts.net/x#thread/k"},"#
        + #"{"title":"B","url":"https://c-5004.squeaker-teeth.ts.net/#thread/"},"#
        + #"{"title":"C","url":"https://c-5004.squeaker-teeth.ts.net/#thread/a%20b"}]}"#)
    XCTAssertEqual(today.asks.map(\.thread), [nil, nil, nil])
  }

  // MARK: Where it asks

  func testAPhoneAsksTheCockpitAndASimulatorOnlyWhatItWasGiven() throws {
    XCTAssertEqual(LarryToday.cockpit(simulator: false, left: "http://localhost:1")?.absoluteString, CockpitPage.url)
    XCTAssertNil(LarryToday.cockpit(simulator: true, left: nil))
    XCTAssertNil(LarryToday.cockpit(simulator: true, left: ""))
    XCTAssertNil(LarryToday.cockpit(simulator: true, left: "https://no-address.invalid"))
    let fake = try XCTUnwrap(LarryToday.cockpit(simulator: true, left: "http://localhost:8798"))
    XCTAssertEqual(LarryToday.feedURL(cockpit: fake)?.absoluteString, "http://localhost:8798/widget/larry.json")
    let real = try XCTUnwrap(URL(string: CockpitPage.url + "/"))
    XCTAssertEqual(
      LarryToday.feedURL(cockpit: real)?.absoluteString, "https://c-5004.squeaker-teeth.ts.net/widget/larry.json")
  }

  func testTheSimulatorsKeyIsTheShareCardsOwn() {
    XCTAssertEqual(LarryToday.simulatorCockpitKey, ShareCardHook.cockpitKey)
  }
}
