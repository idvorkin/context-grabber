// What the chat list and a thread show when the Cockpit can't be read (stories 1136, 1602, 1604–1606): the rules the
// chat model used to hold, here in milliseconds. The oracle is the chat spec's "The Cockpit down" and the UI test
// that drove it (ChatCockpitDownUITests).

import ContextCore
import XCTest

final class ChatReadProblemsTests: XCTestCase {
  private let utc = TimeZone(identifier: "UTC") ?? .current

  func testAnEmptyListShowsTheDownBannerAtOnceAndKeepsReading() {
    var reads = ChatReadProblems()
    let failure = reads.listDown("answered HTTP 502", loaded: false, now: 1_000, timeZone: utc)
    XCTAssertTrue(failure.shown)
    XCTAssertTrue(failure.retry)
    XCTAssertEqual(failure.failures, 1)
    XCTAssertEqual(reads.listProblem, failure.problem)
    XCTAssertTrue(failure.problem.hasPrefix(CockpitDown.title))
    XCTAssertTrue(reads.listQuiet, "an outage files nothing of its own")
    XCTAssertTrue(reads.listKeepsRetrying)
  }

  func testALoadedListKeepsItsRowsUntilTheSecondFailure() {
    var reads = ChatReadProblems()
    let first = reads.listDown("answered HTTP 502", loaded: true, now: 1_000, timeZone: utc)
    XCTAssertFalse(first.shown)
    XCTAssertNil(reads.listProblem)
    XCTAssertTrue(reads.listKeepsRetrying, "the list reads again while the Cockpit is down, banner or not")
    let second = reads.listDown("answered HTTP 502", loaded: true, now: 5_000, timeZone: utc)
    XCTAssertTrue(second.shown)
    XCTAssertEqual(second.failures, 2)
    XCTAssertEqual(reads.listProblem, second.problem)
  }

  func testAListReadClearsTheBannerAndEndsTheOutage() {
    var reads = ChatReadProblems()
    _ = reads.listDown("answered HTTP 502", loaded: false, now: 1_000, timeZone: utc)
    let ended = reads.listLanded(now: 31_000)
    XCTAssertEqual(ended?.ms, 30_000)
    XCTAssertEqual(ended?.failures, 1)
    XCTAssertEqual(ended?.filed, false)
    XCTAssertNil(reads.listProblem)
    XCTAssertFalse(reads.listQuiet)
    XCTAssertFalse(reads.listKeepsRetrying)
    XCTAssertNil(reads.listLanded(now: 32_000), "no outage, nothing ended")
  }

  func testAnOtherFailureShowsAtOnceFilesAndDoesNotRetry() {
    var reads = ChatReadProblems()
    let failure = reads.listFailed("Could not read the chats from the Cockpit: HTTP 404", kind: .other, now: 1_000)
    XCTAssertTrue(failure.shown)
    XCTAssertFalse(failure.retry)
    XCTAssertNil(failure.report)
    XCTAssertFalse(reads.listQuiet, "an ordinary failure's problem files")
  }

  func testThePhoneOfflineIsQuietAndRetries() {
    var reads = ChatReadProblems()
    let failure = reads.listFailed("The phone is offline", kind: .deviceOffline, now: 1_000)
    XCTAssertTrue(failure.retry)
    XCTAssertTrue(reads.listQuiet)
  }

  func testALongOutageFilesOneReportWithTheScreensContext() {
    // Story 1136: two minutes away files one report, quiet before and after.
    var reads = ChatReadProblems()
    // Reads a minute or less apart are one outage (CockpitOutage.gapMs); it files at two minutes.
    for now: Int64 in [0, 50_000, 100_000] {
      XCTAssertNil(reads.listDown("answered HTTP 502", loaded: false, now: now, timeZone: utc).report)
    }
    let late = reads.listDown("answered HTTP 502", loaded: false, now: 120_000, timeZone: utc)
    let report = late.report
    XCTAssertEqual(report?.context, ChatReadProblems.listContext)
    XCTAssertNil(report?.thread)
    XCTAssertEqual(report?.ms, 120_000)
    XCTAssertEqual(report?.failures, 4)
    XCTAssertEqual(
      report?.message, "\(late.problem) (the Cockpit has been away for 2 minutes, 4 reads failed)")
    XCTAssertTrue(reads.listQuiet)
    XCTAssertNil(reads.listDown("answered HTTP 502", loaded: false, now: 130_000, timeZone: utc).report)
    // A thread's read in the same outage files nothing more.
    XCTAssertNil(reads.threadFailed("t1", "x", kind: .away, now: 140_000).report)
  }

  func testAThreadsProblemIsANewProblemOncePerSpell() {
    var reads = ChatReadProblems()
    let first = reads.threadFailed("t1", "Could not read this chat from the Cockpit: HTTP 404", kind: .other, now: 0)
    XCTAssertTrue(first.newProblem)
    let again = reads.threadFailed("t1", "Could not read this chat from the Cockpit: HTTP 404", kind: .other, now: 4)
    XCTAssertFalse(again.newProblem, "a poll failing the same way again is logged once")
    XCTAssertEqual(reads.threadProblem["t1"], first.problem)
    XCTAssertFalse(reads.threadQuiet.contains("t1"))
    XCTAssertNil(reads.threadProblem["t2"])
    XCTAssertNil(reads.threadLanded("t1", now: 8))
    XCTAssertNil(reads.threadProblem["t1"])
  }

  func testAThreadWithMessagesKeepsThemUnderTheBannerFromTheSecondFailedPoll() {
    var reads = ChatReadProblems()
    let first = reads.threadDown("t1", "answered HTTP 503", loaded: true, now: 0, timeZone: utc)
    XCTAssertFalse(first.shown)
    XCTAssertFalse(first.newProblem)
    XCTAssertNil(reads.threadProblem["t1"])
    let second = reads.threadDown("t1", "answered HTTP 503", loaded: true, now: 4_000, timeZone: utc)
    XCTAssertTrue(second.shown)
    XCTAssertTrue(second.newProblem)
    XCTAssertEqual(second.failures, 2)
    XCTAssertTrue(reads.threadQuiet.contains("t1"))
    XCTAssertEqual(reads.threadProblem["t1"], second.problem)
    // The banner's words don't change while the spell lasts: the next poll is no new problem.
    XCTAssertFalse(reads.threadDown("t1", "answered HTTP 503", loaded: true, now: 8_000, timeZone: utc).newProblem)
    XCTAssertNotNil(reads.threadLanded("t1", now: 12_000))
    XCTAssertFalse(reads.threadQuiet.contains("t1"))
    XCTAssertNil(reads.threadProblem["t1"])
  }

  func testAThreadNeverReadShowsTheBannerAtOnce() {
    var reads = ChatReadProblems()
    let failure = reads.threadDown("t1", "failed (timed out)", loaded: false, now: 0, timeZone: utc)
    XCTAssertTrue(failure.shown)
    XCTAssertFalse(failure.retry, "a thread's poll goes on by itself")
  }
}
