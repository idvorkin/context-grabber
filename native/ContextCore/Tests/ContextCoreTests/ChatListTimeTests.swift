// #1577, story 1711: an iPhone's chat list says how long ago in the fewest characters. The expected strings are the
// ones Igor's report asked for ("5m" rather than "5 minutes ago"); a wrong unit or a word left in fails them.
import ContextCore
import XCTest

final class ChatListTimeTests: XCTestCase {
  private let calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    return c
  }()
  private let en = Locale(identifier: "en_US")
  private let now = ISO8601DateFormatter().date(from: "2026-12-01T14:12:00Z")!

  private func ago(_ seconds: TimeInterval) -> String {
    ChatListTime.compact(now.addingTimeInterval(-seconds), now: now, calendar: calendar, locale: en)
  }

  func testUnderAMinuteIsNow() {
    XCTAssertEqual(ago(0), "now")
    XCTAssertEqual(ago(59), "now")
    XCTAssertEqual(ago(-30), "now", "a clock ahead of the phone's reads now, not a negative time")
  }

  func testMinutesHoursAndDaysAreOneNumberAndALetter() {
    XCTAssertEqual(ago(60), "1m")
    XCTAssertEqual(ago(4 * 60 + 59), "4m")
    XCTAssertEqual(ago(59 * 60), "59m")
    XCTAssertEqual(ago(3600), "1h")
    XCTAssertEqual(ago(20 * 3600), "20h")
    XCTAssertEqual(ago(86_400), "1d")
    XCTAssertEqual(ago(6 * 86_400), "6d")
  }

  func testAWeekOrMoreIsTheDate() {
    XCTAssertEqual(ago(7 * 86_400), "Nov 24")
    let lastYear = ISO8601DateFormatter().date(from: "2025-11-14T18:00:00Z")!
    XCTAssertEqual(ChatListTime.compact(lastYear, now: now, calendar: calendar, locale: en), "Nov 14, 25")
  }
}
