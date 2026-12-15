//  Bead context-grabber-dev, #897, story 1837: a sentence sent for 8 seconds that the agent still doesn't have says
//  *not heard yet*; heard after all, it drops in marked heard, and the wait is logged.

import XCTest

@testable import ContextCore

final class CallUnheardTests: XCTestCase {
  /// Live with the mic delivering, so the first-frame watchdog never resets the call under the test.
  private func live(_ t: CallHarness) {
    t.goLive()
    t.audio.mic(value: 0.1)
  }

  private func sent(_ t: CallHarness, _ text: String = "Are you there?") {
    t.socket.say(["type": "stt_final", "text": text, "speech_final": true])
  }

  func testASentSentenceTheAgentDoesNotHaveSaysNotHeardYetAfterEightSeconds() {
    let t = CallHarness()
    live(t)
    sent(t)
    XCTAssertEqual(t.texts, ["igor?+:Are you there?"])
    t.clock.advance(7_999)
    XCTAssertEqual(t.texts, ["igor?+:Are you there?"], "not yet: nine in ten are heard within 4.4 s")
    t.clock.advance(1)
    XCTAssertEqual(t.texts, ["igor?+~:Are you there?"])
    XCTAssertEqual(t.last("call_caption_unheard")?["waited_ms"] as? Double, 8_000)
    XCTAssertEqual(t.last("call_caption_unheard")?["text"] as? String, "Are you there?")
  }

  func testHeardAfterAllDropsInMarkedHeardAndTheWaitIsLogged() {
    let t = CallHarness()
    live(t)
    sent(t)
    t.clock.advance(11_000)
    t.socket.say(["type": "transcript", "who": "igor", "text": "Are you there?"])
    XCTAssertEqual(t.texts, ["igor!:Are you there?"], "heard, and the not-heard mark is gone")
    let wait = t.last("call_caption_wait")
    XCTAssertEqual(wait?["outcome"] as? String, "heard")
    XCTAssertEqual(wait?["waited_ms"] as? Double, 11_000)
    XCTAssertEqual(wait?["unheard_shown"] as? Bool, true)
  }

  func testASentenceHeardInTimeNeverShowsTheMarkAndLogsItsWait() {
    let t = CallHarness()
    live(t)
    sent(t)
    t.clock.advance(1_500)
    t.socket.say(["type": "transcript", "who": "igor", "text": "Are you there?"])
    t.clock.advance(20_000)
    XCTAssertEqual(t.texts, ["igor!:Are you there?"])
    XCTAssertFalse(t.eventTypes().contains("call_caption_unheard"))
    XCTAssertEqual(t.last("call_caption_wait")?["waited_ms"] as? Double, 1_500)
    XCTAssertEqual(t.last("call_caption_wait")?["unheard_shown"] as? Bool, false)
  }

  func testSpeakingAgainTakesTheMarkAwayAndTheEightSecondsStartOverWhenHeStops() {
    let t = CallHarness()
    live(t)
    sent(t, "Call my")
    t.clock.advance(6_000)
    t.socket.say(["type": "stt_partial", "text": "mother"])
    XCTAssertEqual(t.texts, ["igor?:Call my mother"])
    t.clock.advance(6_000)
    XCTAssertEqual(t.texts, ["igor?:Call my mother"], "talking: neither sent nor not heard")
    t.socket.say(["type": "stt_final", "text": "mother", "speech_final": true])
    t.clock.advance(7_999)
    XCTAssertEqual(t.texts, ["igor?+:Call my mother"], "the 8 seconds started over when he stopped")
    t.clock.advance(1)
    XCTAssertEqual(t.texts, ["igor?+~:Call my mother"])
    t.socket.say(["type": "stt_partial", "text": "please"])
    XCTAssertEqual(t.texts, ["igor?:Call my mother please"], "the mark goes the moment he speaks again")
    let waits = t.events.filter { $0.0 == "call_caption_wait" }
    XCTAssertEqual(waits.count, 1, "only the wait whose mark showed: the first, carried on with at 6 s, isn't one")
    XCTAssertEqual(waits.first?.1["outcome"] as? String, "spoke_again")
  }

  func testLarryAnsweringOrTheTurnEndingSettlesTheSentenceAndStopsTheClock() {
    let t = CallHarness()
    live(t)
    sent(t)
    t.clock.advance(9_000)
    t.socket.say(["type": "transcript", "who": "larry", "text": "Yes."])
    XCTAssertEqual(t.texts, ["igor:Are you there?", "larry:Yes."])
    XCTAssertEqual(t.last("call_caption_wait")?["outcome"] as? String, "settled")

    sent(t, "Good.")
    t.clock.advance(2_000)
    t.socket.say(["type": "turn_end"])
    t.clock.advance(20_000)
    XCTAssertEqual(t.texts.last, "igor:Good.")
    XCTAssertEqual(t.events.filter { $0.0 == "call_caption_unheard" }.count, 1, "only the first one showed")
  }

  func testMutedOnHoldOrReconnectingNeverShowsTheMark() {
    let t = CallHarness()
    live(t)
    sent(t)
    t.session.setMuted(true)
    t.clock.advance(9_000)
    XCTAssertFalse(t.session.snapshot.captions.contains { $0.unheard }, "muted: the bridge was told the mic is off")
    t.session.setMuted(false)
    t.clock.advance(7_999)
    XCTAssertFalse(t.session.snapshot.captions.contains { $0.unheard }, "unmuted, the 8 seconds start over")
    t.clock.advance(1)
    XCTAssertEqual(t.texts.last, "igor?+~:Are you there?")

    t.session.setOnHold(true)
    XCTAssertFalse(t.session.snapshot.captions.contains { $0.unheard }, "on hold the mark goes")
    t.clock.advance(20_000)
    XCTAssertFalse(t.session.snapshot.captions.contains { $0.unheard }, "and stays away while held")
    t.session.setOnHold(false)
    t.clock.advance(7_999)
    XCTAssertFalse(t.session.snapshot.captions.contains { $0.unheard })
    t.clock.advance(1)
    XCTAssertTrue(t.session.snapshot.captions.contains { $0.unheard }, "back from hold, 8 s more and it says so again")
    XCTAssertEqual(t.events.filter { $0.0 == "call_caption_unheard" }.count, 1, "one sentence, one not-heard event")
  }

  func testAShortMuteStartsTheEightSecondsOverWhenItEnds() {
    let t = CallHarness()
    live(t)
    sent(t)
    t.clock.advance(1_000)
    t.session.setMuted(true)
    t.clock.advance(2_000)
    t.session.setMuted(false)
    t.clock.advance(7_999)
    XCTAssertEqual(t.texts, ["igor?+:Are you there?"], "11 s from sent, not 8: the mute stopped the clock")
    t.clock.advance(1)
    XCTAssertEqual(t.texts, ["igor?+~:Are you there?"])
    XCTAssertEqual(t.last("call_caption_unheard")?["waited_ms"] as? Double, 11_000, "counted from *sent*")
  }

  func testAShortHoldStartsTheEightSecondsOverWhenItEnds() {
    let t = CallHarness()
    live(t)
    sent(t)
    t.clock.advance(5_000)
    t.session.setOnHold(true)
    t.clock.advance(2_000)
    t.session.setOnHold(false)
    t.clock.advance(7_999)
    XCTAssertFalse(t.session.snapshot.captions.contains { $0.unheard }, "15 s from sent, not 8: the hold stopped it")
    t.clock.advance(1)
    XCTAssertTrue(t.session.snapshot.captions.contains { $0.unheard })
    XCTAssertEqual(t.last("call_caption_unheard")?["waited_ms"] as? Double, 15_000)
  }

  func testADroppedConnectionNeverShowsTheMarkAndHangingUpStopsTheClock() {
    let t = CallHarness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "tok-1",
    ])
    t.audio.mic(value: 0.1)
    _ = t.nextSocket()
    sent(t)
    t.socket.drop()
    XCTAssertTrue(t.session.snapshot.reconnecting)
    t.clock.advance(8_000)
    XCTAssertFalse(t.session.snapshot.captions.contains { $0.unheard }, "reconnecting: the bridge couldn't answer")

    let u = CallHarness()
    live(u)
    sent(u)
    u.session.stop()
    u.clock.advance(20_000)
    XCTAssertFalse(u.eventTypes().contains("call_caption_unheard"))
  }
}
