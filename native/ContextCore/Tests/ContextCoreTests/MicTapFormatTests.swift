// #1574, story 088: the route-change log says when the armed tap's format no longer matches the input.
import XCTest

@testable import ContextCore

final class MicTapFormatTests: XCTestCase {
  func testTheSameFormatIsNotStale() {
    XCTAssertFalse(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 48000, channels: 1)))
  }

  /// The 2026-11-30 call: armed at 48000 Hz on the USB receiver, the AirPods headset then ran at 24000 Hz.
  func testAHeadsetAtAnotherRateIsStale() {
    XCTAssertTrue(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 24000, channels: 1)))
  }

  func testAnotherChannelCountIsStale() {
    XCTAssertTrue(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 48000, channels: 2)))
  }

  /// Mid-switch the input can report no format at all; that is not a verdict either way.
  func testAnInputWithNoFormatYetIsNotJudged() {
    XCTAssertFalse(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 0, channels: 0)))
    XCTAssertFalse(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 24000, channels: 0)))
  }
}
