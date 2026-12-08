//  Bead context-grabber-t9yb (story 958): playback's ticker sleeps while paused or at the end.

import XCTest

@testable import ContextCore

@MainActor
final class BoardPlaybackTickerTests: XCTestCase {
  /// A ticker whose sleep only yields, so a test steps it quickly.
  private func ticker() -> BoardPlaybackTicker {
    BoardPlaybackTicker(interval: .milliseconds(1)) { _ in await Task.yield() }
  }

  private func settle() async {
    for _ in 0..<200 { await Task.yield() }
  }

  func testPausedThePlayerStopsTickingUntilPlay() async {
    let ticker = ticker()
    var clock = BoardPlaybackClock(length: 100)
    var ticks = 0
    let tick: @MainActor (TimeInterval) -> Bool = { seconds in
      ticks += 1
      clock.advance(seconds)
      return clock.playing
    }
    clock.play()
    ticker.start(tick)
    await settle()
    XCTAssertTrue(ticker.isRunning, "playing, it ticks")
    clock.pause()
    await settle()
    XCTAssertFalse(ticker.isRunning, "paused, the loop has ended")
    let whenPaused = ticks
    await settle()
    XCTAssertLessThanOrEqual(ticks - whenPaused, 0, "and nothing ticks while paused")
    clock.play()
    ticker.start(tick)
    await settle()
    XCTAssertTrue(ticker.isRunning, "Play starts it again")
    ticker.stop()
    XCTAssertFalse(ticker.isRunning)
  }

  func testAtTheEndItStops() async {
    let ticker = BoardPlaybackTicker(interval: .milliseconds(1))
    var clock = BoardPlaybackClock(length: 0.05)
    clock.play()
    ticker.start { seconds in
      clock.advance(seconds)
      return clock.playing
    }
    for _ in 0..<100 where ticker.isRunning { try? await Task.sleep(for: .milliseconds(5)) }
    XCTAssertTrue(clock.atEnd)
    XCTAssertFalse(clock.playing, "the clock stops itself at the end")
    XCTAssertFalse(ticker.isRunning, "and so does the ticker")
  }

  func testAStartWhileRunningKeepsOneLoop() async {
    let ticker = ticker()
    var first = 0
    var second = 0
    ticker.start { _ in
      first += 1
      return true
    }
    ticker.start { _ in
      second += 1
      return true
    }
    await settle()
    XCTAssertGreaterThan(first, 0)
    XCTAssertEqual(second, 0, "a running ticker is left alone")
    ticker.stop()
  }
}
