//  Bead context-grabber-t9yb (story 958): playback's ticker sleeps while paused or at the end.

import XCTest

@testable import ContextCore

@MainActor
final class BoardPlaybackTickerTests: XCTestCase {
  /// A ticker whose sleep only yields, so a test steps it quickly.
  private func ticker() -> BoardPlaybackTicker {
    BoardPlaybackTicker(interval: .milliseconds(1)) { _ in await Task.yield() }
  }

  /// Lets the loop run a while, for a check that nothing happens: a busy host only makes it see less.
  private func settle() async {
    for _ in 0..<200 { await Task.yield() }
  }

  /// Waits for a state the loop reaches; its sleep hops off the main actor, so a count of yields can end first on a
  /// loaded host (bead context-grabber-qret). Fails after `timeout` real seconds, which only a hang reaches.
  private func until(
    _ what: String, timeout: Duration = .seconds(30), file: StaticString = #filePath, line: UInt = #line,
    _ condition: () -> Bool
  ) async {
    let deadline = ContinuousClock.now + timeout
    while !condition() {
      guard ContinuousClock.now < deadline else {
        return XCTFail("\(what): not within \(timeout)", file: file, line: line)
      }
      try? await Task.sleep(for: .milliseconds(1))
    }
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
    await until("playing, it ticks") { ticks > 0 }
    XCTAssertTrue(ticker.isRunning, "playing, it ticks")
    clock.pause()
    await until("paused, the loop ends") { !ticker.isRunning }
    XCTAssertFalse(ticker.isRunning, "paused, the loop has ended")
    let whenPaused = ticks
    await settle()
    XCTAssertLessThanOrEqual(ticks - whenPaused, 0, "and nothing ticks while paused")
    clock.play()
    ticker.start(tick)
    await until("Play ticks again") { ticks > whenPaused }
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
    await until("the first loop ticks") { first > 0 }
    await settle()
    XCTAssertGreaterThan(first, 0)
    XCTAssertEqual(second, 0, "a running ticker is left alone")
    ticker.stop()
  }
}
