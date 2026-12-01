// #1574, story 088: the route-change log says when the armed tap's format no longer matches the input.
import XCTest

@testable import ContextCore

final class MicTapFormatTests: XCTestCase {
  func testTheSameFormatIsNotStale() {
    XCTAssertEqual(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 48000, channels: 1)), false)
  }

  /// The 2026-11-30 call: armed at 48000 Hz on the USB receiver, the AirPods headset then ran at 24000 Hz.
  func testAHeadsetAtAnotherRateIsStale() {
    XCTAssertEqual(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 24000, channels: 1)), true)
  }

  func testAnotherChannelCountIsStale() {
    XCTAssertEqual(MicTapFormat(rate: 48000, channels: 1).isStale(against: .init(rate: 48000, channels: 2)), true)
  }

  /// Mid-switch the input can report no format at all; that is not a verdict either way.
  func testAnInputWithNoFormatYetIsNotJudged() {
    let armed = MicTapFormat(rate: 48000, channels: 1)
    XCTAssertNil(armed.isStale(against: .init(rate: 0, channels: 0)))
    XCTAssertNil(armed.isStale(against: .init(rate: 0, channels: 1)))
    XCTAssertNil(armed.isStale(against: .init(rate: 24000, channels: 0)))
    XCTAssertNil(armed.isStale(against: .init(rate: .infinity, channels: 1)))
  }
}
