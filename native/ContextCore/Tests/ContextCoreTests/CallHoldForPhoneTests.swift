import XCTest

@testable import ContextCore

/// Story 1816 (bead context-grabber-6rkw): with the iPhone's call screen on, a phone call puts Larry on hold.
final class CallHoldForPhoneTests: XCTestCase {
  func testOnHoldNothingIsSentOrPlayedAndTheBridgeHearsTheMicIsOff() {
    let t = CallHarness()
    t.goLive()
    t.audio.mic()
    let sent = t.socket.binaries.count
    t.session.setOnHold(true)
    XCTAssertTrue(t.session.snapshot.onHold)
    XCTAssertEqual(t.socket.frames.last?["type"] as? String, "mic")
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, true)
    XCTAssertEqual(t.audio.flushes, 1, "Larry's audio stops")
    t.audio.mic()
    XCTAssertEqual(t.socket.binaries.count, sent, "nothing Igor says goes while on hold")
    let played = t.audio.played.count
    t.socket.speak()
    XCTAssertEqual(t.audio.played.count, played, "nothing of Larry's plays while on hold")
    XCTAssertEqual(t.session.snapshot.state, .live, "the call carries on")
  }

  func testBackFromHoldCarriesOnAsIgorLeftIt() {
    let t = CallHarness()
    t.goLive()
    t.audio.mic()
    t.session.setOnHold(true)
    t.session.setOnHold(false)
    XCTAssertFalse(t.session.snapshot.onHold)
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, false)
    let sent = t.socket.binaries.count
    t.audio.mic()
    XCTAssertEqual(t.socket.binaries.count, sent + 1, "the mic goes again")
    t.socket.speak()
    XCTAssertFalse(t.audio.played.isEmpty)
  }

  func testMutedStaysMutedThroughAHold() {
    let t = CallHarness()
    t.goLive()
    t.session.setMuted(true)
    t.session.setOnHold(true)
    t.session.setOnHold(false)
    XCTAssertTrue(t.session.snapshot.muted)
    XCTAssertEqual(t.socket.frames.last?["muted"] as? Bool, true)
  }

  func testAHoldWithNoCallDoesNothing() {
    let t = CallHarness()
    t.session.setOnHold(true)
    XCTAssertFalse(t.session.snapshot.onHold)
    XCTAssertTrue(t.socket.texts.isEmpty)
  }

  func testAHangUpOnHoldEndsTheCall() {
    let t = CallHarness()
    t.goLive()
    t.session.setOnHold(true)
    t.session.stop()
    XCTAssertEqual(t.session.snapshot.state, .ended)
    XCTAssertEqual(t.session.snapshot.endedReason, CallProtocol.stopped)
  }
}
