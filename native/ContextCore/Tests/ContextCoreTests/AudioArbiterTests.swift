import XCTest

@testable import ContextCore

/// Bead context-grabber-4gg7: the order AppModel carried the audio floor out in, as of 27951d8ad (askAudio,
/// requestMic, micHeld, the call's willStart and live edge, the report's mic hooks), pinned step by step. Each test
/// reads the trace of what the arbiter had the app do. The order is only audible on the phone, so a failing test here
/// is a change in behaviour: it needs a story first.
final class AudioArbiterTests: XCTestCase {
  /// Stands in for the app: answers the arbiter's questions and writes down each thing it is told to do, in order.
  private final class FakeApp {
    var holding: Set<AudioUser> = []
    var recording: Set<AudioUser> = []
    var trace: [String] = []
    /// Asked of `holdsAudio`, in order.
    var asked: [AudioUser] = []
    /// What the report's stop does besides (BugKit's stop calls releaseMicrophone as the dictation ends).
    var onReportStop: () -> Void = {}

    lazy var arbiter = AudioArbiter(
      ports: AudioArbiter.Ports(
        holdsAudio: { [unowned self] user in
          self.asked.append(user)
          return self.holding.contains(user)
        },
        isRecording: { [unowned self] in self.recording.contains($0) },
        yield: { [unowned self] holder, to in self.trace.append("yield \(holder.rawValue) to \(to)") },
        chatVoiceYieldsToCall: { [unowned self] in self.trace.append("chatVoice yields to call") },
        stopReportDictation: { [unowned self] why in
          self.trace.append("report stops \(why)")
          self.recording.remove(.reportDictation)
          self.onReportStop()
        },
        gate: { [unowned self] user, on in self.trace.append("gate \(user.rawValue) \(on ? "on" : "off")") },
        log: { [unowned self] type, fields in
          let line = fields.keys.sorted().map { "\($0)=\(fields[$0] ?? "")" }.joined(separator: " ")
          self.trace.append("log \(type) \(line)")
        }))
  }

  // MARK: call.willStart (AppModel.swift:293)

  /// The song pauses (#197), then the call takes the mic and chat's dictation yields; nothing was recording.
  func testACallStartingPausesTheSongThenTakesTheMicThenChatYields() {
    let app = FakeApp()
    app.arbiter.callWillStart()
    XCTAssertEqual(app.trace, ["yield song to call", "chatVoice yields to call"])
    XCTAssertEqual(app.arbiter.mic.holder, .call)
  }

  /// #448: a call started while chat records takes the floor: the taken line, then chat's yield.
  func testACallStartingWhileChatRecordsTakesTheMicFromChat() {
    let app = FakeApp()
    app.recording = [.chatVoice]
    XCTAssertNil(app.arbiter.requestMic(.chatVoice))
    app.arbiter.callWillStart()
    XCTAssertEqual(
      app.trace,
      [
        "yield song to call", "log mic_floor action=taken by=call from=chatVoice", "chatVoice yields to call",
      ])
  }

  /// #239: a call started while the report dictates stops it after chat's yield, and keeps the mic when that stop
  /// gives the floor back (context-grabber-z5hn: no `released` logged).
  func testACallStartingWhileTheReportDictatesStopsItAndKeepsTheMic() {
    let app = FakeApp()
    app.recording = [.reportDictation]
    app.onReportStop = { app.arbiter.reportGiveBack() }
    XCTAssertTrue(app.arbiter.reportTake())
    app.arbiter.callWillStart()
    XCTAssertEqual(
      app.trace,
      [
        "yield song to call", "log mic_floor action=taken by=call from=reportDictation", "chatVoice yields to call",
        "report stops call_started",
      ])
    XCTAssertEqual(app.arbiter.mic.holder, .call)
  }

  /// A report that stopped without saying so holds nothing: the call takes a free floor and stops no one.
  func testAStaleReportHolderIsLetGoWithoutAStop() {
    let app = FakeApp()
    app.recording = [.reportDictation]
    XCTAssertTrue(app.arbiter.reportTake())
    app.recording = []
    app.arbiter.callWillStart()
    XCTAssertEqual(app.trace, ["yield song to call", "chatVoice yields to call"])
  }

  // MARK: the call's live edge (AppModel.swift:302)

  /// Going live takes the mic before the gate shuts the timer and breathing out.
  func testACallGoingLiveTakesTheMicThenShutsTheGate() {
    let app = FakeApp()
    app.recording = [.chatVoice]
    app.arbiter.requestMic(.chatVoice)
    app.arbiter.callLive(true)
    XCTAssertEqual(
      app.trace,
      ["log mic_floor action=taken by=call from=chatVoice", "chatVoice yields to call", "gate call on"])
  }

  /// Ending lets the mic go before the gate opens; the next recorder gets it.
  func testACallEndingLetsTheMicGoThenOpensTheGate() {
    let app = FakeApp()
    app.arbiter.callLive(true)
    app.trace = []
    app.arbiter.callLive(false)
    XCTAssertEqual(app.trace, ["gate call off"])
    XCTAssertNil(app.arbiter.mic.holder)
    XCTAssertNil(app.arbiter.requestMic(.chatVoice))
  }

  /// A call that went live through willStart and then the edge asks once more and keeps the mic: nothing new logged.
  func testWillStartThenLiveKeepsTheMicWithoutASecondTake() {
    let app = FakeApp()
    app.recording = [.call]
    app.arbiter.callWillStart()
    app.arbiter.callLive(true)
    XCTAssertEqual(
      app.trace, ["yield song to call", "chatVoice yields to call", "chatVoice yields to call", "gate call on"])
  }

  // MARK: askAudio (AppModel.swift:790)

  /// A refusal is the whole answer: nobody yields, and `holdsAudio` is asked no further than the first yes.
  func testARefusalYieldsNobodyAndAsksNoFurther() {
    let app = FakeApp()
    app.holding = [.call, .cockpit]
    XCTAssertEqual(app.arbiter.ask(.cardSpeaks), .call)
    XCTAssertEqual(app.trace, [])
    XCTAssertEqual(app.asked, [.call])
  }

  /// Without a refuser holding, every yield row is carried out in the table's order, sounding or not.
  func testWithoutARefusalEveryYieldRunsInTableOrder() {
    let app = FakeApp()
    XCTAssertNil(app.arbiter.ask(.cardSpeaks))
    XCTAssertEqual(app.trace, ["yield song to card"])
    XCTAssertEqual(app.asked, [.call, .cockpit])
  }

  /// The openers' asks: each pauses the timer by its own name, and asks nobody whether they hold the session.
  func testEachOpenerPausesTheTimerByName() {
    let names: [(AudioAsk, String)] = [
      (.callScreenOpens, "call"), (.breatheOpens, "breathe"), (.songOpens, "eulogy_song"), (.cockpitOpens, "cockpit"),
    ]
    for (ask, name) in names {
      let app = FakeApp()
      XCTAssertNil(app.arbiter.ask(ask), "\(ask)")
      XCTAssertEqual(app.trace, ["yield timer to \(name)"], "\(ask)")
      XCTAssertEqual(app.asked, [], "\(ask)")
    }
  }

  /// Reset audio and the song's play are refused during a call and yield nothing otherwise.
  func testResetAndTheSongWaitForACall() {
    for ask in [AudioAsk.audioReset, .songPlays] {
      let app = FakeApp()
      app.holding = [.call]
      XCTAssertEqual(app.arbiter.ask(ask), .call, "\(ask)")
      app.holding = []
      XCTAssertNil(app.arbiter.ask(ask), "\(ask)")
      XCTAssertEqual(app.trace, [], "\(ask)")
    }
  }

  // MARK: the recorders (AppModel.swift:818, 840)

  /// Chat's dictation asking while the report records is refused and logged; the report keeps it.
  func testChatAskingWhileTheReportRecordsIsRefused() {
    let app = FakeApp()
    app.recording = [.reportDictation]
    XCTAssertTrue(app.arbiter.reportTake())
    XCTAssertEqual(app.arbiter.requestMic(.chatVoice), .reportDictation)
    XCTAssertEqual(app.trace, ["log mic_floor action=refused asker=chatVoice holder=reportDictation"])
    XCTAssertEqual(app.arbiter.mic.holder, .reportDictation)
  }

  /// Chat's look while it starts names the call holding the mic, and takes nothing.
  func testChatsLookNamesTheCallAndTakesNothing() {
    let app = FakeApp()
    app.recording = [.call]
    app.arbiter.callLive(true)
    app.trace = []
    XCTAssertEqual(app.arbiter.micHeld(otherThan: .chatVoice), .call)
    XCTAssertNil(app.arbiter.micHeld(otherThan: .call))
    XCTAssertEqual(app.trace, [])
    XCTAssertEqual(app.arbiter.mic.holder, .call)
  }

  // MARK: the report's hooks (AppModel.swift:751-763)

  /// The look never takes; the take is refused and logged during a call; a give-back after a refusal logs nothing.
  func testTheReportsHooksDuringACall() {
    let app = FakeApp()
    app.recording = [.call]
    app.arbiter.callLive(true)
    app.trace = []
    XCTAssertTrue(app.arbiter.reportLook())
    XCTAssertFalse(app.arbiter.reportTake())
    app.arbiter.reportGiveBack()
    XCTAssertEqual(app.trace, ["log mic_floor action=refused asker=reportDictation holder=call"])
    XCTAssertEqual(app.arbiter.mic.holder, .call)
  }

  /// With the floor free: the look is false and takes nothing, the take gets it, the give-back frees it and says so.
  func testTheReportsHooksWithTheFloorFree() {
    let app = FakeApp()
    XCTAssertFalse(app.arbiter.reportLook())
    XCTAssertNil(app.arbiter.mic.holder)
    app.recording = [.reportDictation]
    XCTAssertTrue(app.arbiter.reportTake())
    XCTAssertEqual(app.arbiter.mic.holder, .reportDictation)
    app.arbiter.reportGiveBack()
    XCTAssertEqual(app.trace, ["log mic_floor action=released by=reportDictation"])
    XCTAssertNil(app.arbiter.mic.holder)
  }
}
