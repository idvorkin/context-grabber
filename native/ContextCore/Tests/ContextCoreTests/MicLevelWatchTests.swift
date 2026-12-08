import XCTest

@testable import ContextCore

/// Story 1823 (#1698): one line a second for 10 s after a call starts, a rebuild, a re-arm or a route change.
final class MicLevelWatchTests: XCTestCase {
  private let silence = [Float](repeating: 0, count: 2400)
  private let tone = [Float](repeating: 0.5, count: 2400)

  /// Ten buffers a second, from `from` for `seconds`, each `buffer`.
  private func feed(_ w: inout MicLevelWatch, _ buffer: [Float], from: Double, seconds: Int) -> [[String: Any]] {
    var lines: [[String: Any]] = []
    for i in 0..<(seconds * 10) { lines += w.add(buffer, at: from + Double(i) * 100) }
    return lines
  }

  func testNothingIsSaidBeforeAWatchOpens() {
    var w = MicLevelWatch()
    XCTAssertTrue(feed(&w, silence, from: 0, seconds: 3).isEmpty)
  }

  func testASilentStartReadsAsExactZerosEverySecondForTenSeconds() {
    var w = MicLevelWatch()
    XCTAssertTrue(w.open(why: "start", at: 0).isEmpty)
    let lines = feed(&w, silence, from: 0, seconds: 12)
    XCTAssertEqual(lines.map { $0["second"] as? Int }, Array(1...10).map { $0 }, "ten lines, then the watch closes")
    for line in lines {
      XCTAssertEqual(line["action"] as? String, "level")
      XCTAssertEqual(line["why"] as? String, "start")
      XCTAssertEqual(line["rms_db"] as? Double, MicLevelWatch.silenceDb)
      XCTAssertEqual(line["peak_db"] as? Double, MicLevelWatch.silenceDb)
      XCTAssertEqual(line["zero_share"] as? Double, 1)
      XCTAssertEqual(line["buffers"] as? Int, 10)
    }
    XCTAssertFalse(w.isOpen)
  }

  func testASecondThatComesBackSaysHowLoudAndHowMuchWasZeros() {
    var w = MicLevelWatch()
    _ = w.open(why: "start", at: 0)
    var lines = feed(&w, silence, from: 0, seconds: 1)
    // Half a second of zeros, then half of a steady 0.5 (−6 dBFS).
    for i in 0..<5 { lines += w.add(silence, at: 1000 + Double(i) * 100) }
    for i in 5..<10 { lines += w.add(tone, at: 1000 + Double(i) * 100) }
    lines += w.add(tone, at: 2000)
    XCTAssertEqual(lines.count, 2)
    let back = lines[1]
    XCTAssertEqual(back["second"] as? Int, 2)
    XCTAssertEqual(back["zero_share"] as? Double, 0.5)
    XCTAssertEqual(back["peak_db"] as? Double, -6)
    XCTAssertEqual(back["rms_db"] as? Double, -9, "RMS of half zeros, half 0.5")
  }

  func testAnotherReasonStartsTenSecondsAgainAndSaysTheOpenSecondFirst() {
    var w = MicLevelWatch()
    _ = w.open(why: "start", at: 0)
    var lines = feed(&w, silence, from: 0, seconds: 8)
    for i in 0..<5 { lines += w.add(silence, at: 8000 + Double(i) * 100) }
    let said = w.open(why: "route: override", at: 8500)
    XCTAssertEqual(said.count, 1, "the half second in progress is said")
    XCTAssertEqual(said.first?["why"] as? String, "start")
    XCTAssertEqual(said.first?["second"] as? Int, 9)
    lines = feed(&w, silence, from: 8500, seconds: 11)
    XCTAssertEqual(lines.count, 10)
    XCTAssertEqual(Set(lines.map { $0["why"] as? String }), ["route: override"])
  }

  func testASecondWithNoBuffersHasNoLine() {
    var w = MicLevelWatch()
    _ = w.open(why: "start", at: 0)
    var lines = feed(&w, silence, from: 0, seconds: 1)
    lines += feed(&w, silence, from: 3000, seconds: 1)
    lines += w.add(silence, at: 4000)
    XCTAssertEqual(lines.map { $0["second"] as? Int }, [1, 4], "seconds 2 and 3 delivered nothing")
  }

  func testTheEndOfTheCallSaysTheSecondInProgress() {
    var w = MicLevelWatch()
    _ = w.open(why: "rearm", at: 0)
    _ = w.add(tone, at: 0)
    XCTAssertEqual(w.close().first?["why"] as? String, "rearm")
    XCTAssertFalse(w.isOpen)
    XCTAssertTrue(w.close().isEmpty)
  }

  // MARK: the call

  private func levels(_ t: CallHarness) -> [[String: Any]] {
    t.events.filter { $0.0 == "call_mic" && $0.1["action"] as? String == "level" }.map(\.1)
  }

  func testACallsFirstSecondsAreSaidWithWhatCouldGateTheMic() {
    let t = CallHarness()
    t.audio.gate = ["app_state": "inactive", "app_input_muted": false, "vp_input_muted": false]
    t.audio.statsValue = PlaybackStats(scheduledS: 2.6, playedS: 0.4, clockRunning: true, pendingS: 0)
    t.goLive()
    for _ in 0..<12 {
      t.audio.mic(2400, rate: 24000)
      t.clock.advance(100)
    }
    let lines = levels(t)
    XCTAssertEqual(lines.count, 1)
    XCTAssertEqual(lines.first?["why"] as? String, "start")
    XCTAssertEqual(lines.first?["zero_share"] as? Double, 1)
    XCTAssertEqual(lines.first?["app_state"] as? String, "inactive")
    XCTAssertEqual(lines.first?["larry_playing"] as? Bool, true)
    XCTAssertEqual(lines.first?["muted"] as? Bool, false)
  }

  func testMutedSecondsAreMeasuredToo() {
    let t = CallHarness()
    t.goLive()
    t.session.setMuted(true)
    for _ in 0..<11 {
      t.audio.mic(2400, rate: 24000, value: 0.1)
      t.clock.advance(100)
    }
    XCTAssertEqual(levels(t).first?["muted"] as? Bool, true)
    XCTAssertEqual(levels(t).first?["zero_share"] as? Double, 0)
  }

  func testARouteChangeAndARebuildEachStartTheirOwnSeconds() {
    let t = CallHarness()
    t.goLive()
    t.audio.mic(2400, rate: 24000, value: 0.1)
    let usb = CallRoute(input: CallRoutePort(name: "S70-RX-C", type: "USBAudio"), outputs: [])
    t.session.routeChanged(usb, audio: nil, reason: "override")
    for _ in 0..<11 {
      t.audio.mic(2400, rate: 48000)
      t.clock.advance(100)
    }
    t.audio.onMicReopened?("engine configuration change")
    for _ in 0..<11 {
      t.audio.mic(2400, rate: 48000)
      t.clock.advance(100)
    }
    let whys = levels(t).map { $0["why"] as? String ?? "" }
    XCTAssertEqual(whys.first, "start", "the call's own first buffer")
    XCTAssertTrue(whys.contains("route: override"))
    XCTAssertTrue(whys.contains("rebuild: engine configuration change"))
  }

  func testTheZeroWatchsReArmStartsItsOwnSeconds() {
    let t = CallHarness()
    t.goLive()
    for _ in 0..<12 {
      t.audio.mic(4800)
      t.clock.advance(100)
    }
    XCTAssertEqual(t.audio.restarts, 1, "ten buffers of zeros re-arm the mic")
    for _ in 0..<11 {
      t.audio.mic(4800)
      t.clock.advance(100)
    }
    XCTAssertTrue(levels(t).contains { $0["why"] as? String == "rearm" })
  }

  func testNoLinesBeforeTheCallIsLive() {
    let t = CallHarness()
    let usb = CallRoute(input: CallRoutePort(name: "S70-RX-C", type: "USBAudio"), outputs: [])
    t.session.routeChanged(usb, audio: nil, reason: "override")
    t.audio.onMicReopened?("clock")
    XCTAssertTrue(levels(t).isEmpty)
  }
}
