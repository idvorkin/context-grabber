import XCTest

@testable import ContextCore

/// #802: the audio floor's rule table, one test per rule, named for the line it was transcribed from (as of
/// 7e64571e). These pin what the app did before the table existed, gaps included: a failing test here is a change in
/// behaviour, which needs a story first.
final class AudioFloorTests: XCTestCase {
  private let everyone = Set(AudioUser.allCases)

  private func decide(_ ask: AudioAsk, _ holding: Set<AudioUser>) -> [AudioDecision] {
    AudioFloor.decide(ask, holding: holding)
  }

  // MARK: the timer gives way (story 191)

  /// AppModel.swift:767 openCall.
  func testCallScreenOpeningPausesTheTimer() {
    XCTAssertEqual(decide(.callScreenOpens, [.timer]), [.yield(.timer, to: "call")])
  }

  /// AppModel.swift:503 openBreathe.
  func testBreatheOpeningPausesTheTimer() {
    XCTAssertEqual(decide(.breatheOpens, [.timer]), [.yield(.timer, to: "breathe")])
  }

  /// AppModel.swift:644 playEulogySong (34902620).
  func testSongTilePausesTheTimer() {
    XCTAssertEqual(decide(.songOpens, [.timer]), [.yield(.timer, to: "eulogy_song")])
  }

  /// AppModel.swift:718 openCockpit (34902620).
  func testCockpitOpeningPausesTheTimer() {
    XCTAssertEqual(decide(.cockpitOpens, [.timer]), [.yield(.timer, to: "cockpit")])
  }

  /// AppModel.swift:644 then EulogySong.swift:47: the tile's yield comes before the play's own check, so during a
  /// call the song's tile pauses a running workout and then the song waits.
  func testSongTileDuringACallStillPausesTheTimerThenTheSongWaits() {
    XCTAssertEqual(decide(.songOpens, [.timer, .call]), [.yield(.timer, to: "eulogy_song")])
    XCTAssertEqual(decide(.songPlays, [.timer, .call]), [.refuse(by: .call)])
  }

  // MARK: a call takes the session

  /// AppModel.swift:184 call.willStart: the song (#197). Chat's dictation stopping next is the microphone's (below).
  func testCallStartingPausesTheSong() {
    XCTAssertEqual(decide(.callStarts, [.song, .chatVoice]), [.yield(.song, to: "call")])
  }

  // MARK: a live call refuses

  /// AppModel.swift:82 song.heldBy, EulogySong.swift:47 (#197); the same answer guards EulogySong.swift:122.
  func testSongWaitsForACall() {
    XCTAssertEqual(decide(.songPlays, [.call]), [.refuse(by: .call)])
    XCTAssertEqual(decide(.songPlays, []), [])
  }

  /// AppModel.swift:566 mayTheCardSpeak (#219): silent, and the song is left alone.
  func testCardIsSilentDuringACall() {
    XCTAssertEqual(decide(.cardSpeaks, [.call, .song]), [.refuse(by: .call)])
    XCTAssertEqual(decide(.cardSpeaks, [.cockpit, .song]), [.refuse(by: .cockpit)])
  }

  /// AppModel.swift:567 mayTheCardSpeak (#219).
  func testCardSpeakingPausesTheSong() {
    XCTAssertEqual(decide(.cardSpeaks, [.song]), [.yield(.song, to: "card")])
  }

  /// AppModel.swift:694 resetAudio, DiagnosticsView.swift:472 (story 149).
  func testResetAudioRefusedDuringACall() {
    XCTAssertEqual(decide(.audioReset, [.call]), [.refuse(by: .call)])
    XCTAssertEqual(decide(.audioReset, everyone.subtracting([.call])), [])
  }

  // MARK: the call keeps the mic (context-grabber-2r55, story 1071)

  /// Igor, 2026-11-21: the call keeps the mic. A workout or a breathing session asking for the session while a call
  /// is connecting or live goes without it (silent, with a note), at START and at every cue and session change
  /// after; without a call it goes ahead. Opening breathing still pauses a workout, call or no call.
  func testTimerAndBreathingAreSilentDuringACall() {
    XCTAssertEqual(decide(.timerStarts, [.call]), [.refuse(by: .call)])
    XCTAssertEqual(decide(.breatheStarts, [.call]), [.refuse(by: .call)])
    XCTAssertEqual(decide(.timerStarts, everyone), [.refuse(by: .call)])
    XCTAssertEqual(decide(.breatheStarts, everyone), [.refuse(by: .call)])
    XCTAssertEqual(decide(.timerStarts, everyone.subtracting([.call])), [])
    XCTAssertEqual(decide(.breatheStarts, everyone.subtracting([.call])), [])
    XCTAssertEqual(decide(.breatheOpens, [.call]), [.yield(.timer, to: "breathe")])
  }

  /// The gate the audio queues read: it follows the call as AppModel reports it, and answers from the table.
  func testTheGateFollowsTheCall() {
    let gate = AudioFloorGate()
    var changes: [Bool] = []
    gate.onChange { changes.append($0.contains(.call)) }
    XCTAssertNil(gate.refusal(.timerStarts))
    gate.set(.call, holding: true)
    XCTAssertEqual(gate.refusal(.timerStarts), .call)
    XCTAssertEqual(gate.refusal(.breatheStarts), .call)
    gate.set(.call, holding: true)  // no change, no news
    gate.set(.call, holding: false)
    XCTAssertNil(gate.refusal(.breatheStarts))
    XCTAssertEqual(changes, [true, false])
  }

  /// Nothing else gives way either: a call starting leaves a workout started since, or a breathing session, alone;
  /// the song plays over breathing and the Cockpit.
  func testPairsWithNoRuleCoexist() {
    XCTAssertFalse(decide(.callStarts, everyone).contains(.yield(.timer, to: "call")))
    XCTAssertFalse(decide(.callStarts, everyone).contains(.yield(.breathe, to: "call")))
    XCTAssertEqual(decide(.songPlays, everyone.subtracting([.call])), [])
  }

  // MARK: the whole table

  /// Every ask with everyone holding: a rule added, dropped or reordered shows here.
  func testEveryAskWithEveryoneHolding() {
    let expected: [AudioAsk: [AudioDecision]] = [
      .callScreenOpens: [.yield(.timer, to: "call")],
      .callStarts: [.yield(.song, to: "call")],
      .timerStarts: [.refuse(by: .call)],
      .breatheOpens: [.yield(.timer, to: "breathe")],
      .breatheStarts: [.refuse(by: .call)],
      .songOpens: [.yield(.timer, to: "eulogy_song")],
      .songPlays: [.refuse(by: .call)],
      .cardSpeaks: [.refuse(by: .call)],
      .cockpitOpens: [.yield(.timer, to: "cockpit")],
      .audioReset: [.refuse(by: .call)],
    ]
    XCTAssertEqual(Set(expected.keys), Set(AudioAsk.allCases))
    for ask in AudioAsk.allCases {
      XCTAssertEqual(decide(ask, everyone), expected[ask], ask.rawValue)
    }
    XCTAssertTrue(AudioFloor.rules.allSatisfy { !$0.source.isEmpty })
  }

  /// A yield is asked of the holder whoever has the session: GymTimerModel.yield, EulogySongPlayer.yield and
  /// ChatVoiceModel.yieldToCall each return at once when they are not sounding, as the pairwise lines relied on.
  func testYieldsAreAskedWhetherOrNotTheHolderIsKnownToHold() {
    XCTAssertEqual(decide(.breatheOpens, []), [.yield(.timer, to: "breathe")])
    XCTAssertEqual(decide(.callStarts, []), [.yield(.song, to: "call")])
  }

  func testOnlyRefusingHoldersAreAskedAbout() {
    let expected: [AudioAsk: [AudioUser]] = [
      .timerStarts: [.call],
      .breatheStarts: [.call],
      .songPlays: [.call],
      .cardSpeaks: [.call, .cockpit],
      .audioReset: [.call],
    ]
    for ask in AudioAsk.allCases {
      var asked: [AudioUser] = []
      _ = AudioFloor.decide(ask) {
        asked.append($0)
        return false
      }
      XCTAssertEqual(asked, expected[ask] ?? [], ask.rawValue)
    }
  }

  func testNativeAndCockpitCallsAreTheRefusers() {
    XCTAssertEqual(AudioFloor.refusers, [.call, .cockpit])
  }

  /// The one raw value that reaches the session log: AppModel's `song.heldBy` hands a refusing holder's raw value to
  /// EulogySong.swift:49, which logs it as `play_held`'s `by`. Only a call refuses the song. The names in
  /// `timer_yield`'s `to` and the song's `pause` `from` are the rules' own strings, pinned in the tests above.
  func testRawValuesThatReachTheLog() {
    XCTAssertEqual(AudioUser.call.rawValue, "call")
    XCTAssertEqual(decide(.songPlays, everyone), [.refuse(by: .call)])
  }

  // MARK: - the microphone: one holder or nobody (audit finding 4, spec 2026-11-10-microphone-floor-design.md)

  private let recorders = MicFloor.recorders
  private let nobodyElse: (AudioUser) -> Bool = { _ in true }

  /// Audit test 4: three dictations and a call, and the floor arbitrated one pair. Every ordered pair has a row now,
  /// a recorder asking again included.
  func testEveryMicPairHasARow() {
    XCTAssertEqual(recorders, [.call, .chatVoice, .reportDictation, .whiteboardMic])
    XCTAssertEqual(MicFloor.rules.count, 16)
    for asker in recorders {
      for holder in recorders {
        let rows = MicFloor.rules.filter { $0.asker == asker && $0.holder == holder }
        XCTAssertEqual(rows.count, 1, "\(asker) asking while \(holder) holds")
      }
    }
    // The pairs nothing arbitrated before: the board against either dictation, and the two dictations' other way.
    for (asker, holder) in [
      (AudioUser.whiteboardMic, AudioUser.chatVoice), (.whiteboardMic, .reportDictation), (.chatVoice, .whiteboardMic),
      (.chatVoice, .reportDictation), (.reportDictation, .whiteboardMic),
    ] {
      XCTAssertEqual(MicFloor.rule(asker, holder).outcome, .refused, "\(asker) asking while \(holder) holds")
    }
  }

  /// The whole table: a call beats all three, anyone else waits for whoever has it, a holder asking again keeps it.
  func testTheMicTable() {
    for asker in recorders {
      for holder in recorders {
        let expected: MicRule.Outcome = asker == holder ? .keeps : asker == .call ? .takes : .refused
        XCTAssertEqual(MicFloor.rule(asker, holder).outcome, expected, "\(asker) asking while \(holder) holds")
      }
    }
  }

  func testNobodyHoldingGrantsTheAsker() {
    for user in recorders {
      var floor = MicFloor()
      XCTAssertEqual(floor.request(user, stillHolding: nobodyElse), .granted(took: nil))
      XCTAssertEqual(floor.holder, user)
    }
  }

  /// A call starting takes the mic from whoever has it: AppModel stops that one, as #448 and #546 did for chat.
  func testACallTakesTheMicFromAnyone() {
    for holder in [AudioUser.chatVoice, .reportDictation, .whiteboardMic] {
      var floor = MicFloor()
      _ = floor.request(holder, stillHolding: nobodyElse)
      XCTAssertEqual(floor.request(.call, stillHolding: nobodyElse), .granted(took: holder))
      XCTAssertEqual(floor.holder, .call)
    }
  }

  /// #239, #559 and the audit's gaps: the first one keeps it, and a refusal changes nothing.
  func testAnyoneElseWaitsForWhoeverHasIt() {
    for holder in recorders {
      for asker in recorders where asker != holder && asker != .call {
        var floor = MicFloor()
        _ = floor.request(holder, stillHolding: nobodyElse)
        XCTAssertEqual(floor.request(asker, stillHolding: nobodyElse), .refused(by: holder), "\(asker) vs \(holder)")
        XCTAssertEqual(floor.holder, holder)
      }
    }
  }

  func testAskingAgainKeepsIt() {
    var floor = MicFloor()
    _ = floor.request(.chatVoice, stillHolding: nobodyElse)
    XCTAssertEqual(floor.request(.chatVoice, stillHolding: nobodyElse), .granted(took: nil))
    XCTAssertEqual(floor.holder, .chatVoice)
  }

  /// Only the holder's letting go frees it; after that the next to ask gets it.
  func testTheHolderLetsGo() {
    var floor = MicFloor()
    _ = floor.request(.call, stillHolding: nobodyElse)
    floor.release(.chatVoice)
    XCTAssertEqual(floor.holder, .call)
    floor.release(.call)
    XCTAssertNil(floor.holder)
    XCTAssertEqual(floor.request(.reportDictation, stillHolding: nobodyElse), .granted(took: nil))
  }

  /// A recorder that stopped without saying so (a dictation that never started, the report dialog closed) holds
  /// nothing: the next ask finds it gone.
  func testAHolderNoLongerRecordingIsLetGo() {
    var floor = MicFloor()
    _ = floor.request(.chatVoice, stillHolding: nobodyElse)
    XCTAssertEqual(floor.request(.reportDictation) { $0 != .chatVoice }, .granted(took: nil))
    XCTAssertEqual(floor.holder, .reportDictation)
    XCTAssertNil(floor.heldByAnother(than: .chatVoice) { _ in false }, "stale: nobody really has it")
    XCTAssertEqual(floor.heldByAnother(than: .chatVoice, stillHolding: nobodyElse), .reportDictation)
    XCTAssertNil(floor.heldByAnother(than: .reportDictation, stillHolding: nobodyElse), "its own hold")
  }

  /// context-grabber-m4ug (BugKit 0.4.8): the report's every ask only looks (the mic button, the checks while its
  /// dictation starts, a rebuild's check, the stop's check): an empty floor stays empty, a call's hold stays the call's,
  /// and a stale holder is neither taken nor cleared. `reportLook` is non-mutating, so it cannot take.
  func testTheReportsLookNeverTakesTheFloor() {
    var floor = MicFloor()
    XCTAssertNil(floor.reportLook(stillHolding: nobodyElse))
    XCTAssertNil(floor.holder, "a look at an empty floor takes nothing")
    _ = floor.request(.call, stillHolding: nobodyElse)
    XCTAssertEqual(floor.reportLook(stillHolding: nobodyElse), .call)
    XCTAssertEqual(floor.holder, .call, "a look leaves the call holding it")
    XCTAssertNil(floor.reportLook { _ in false })
    XCTAssertEqual(floor.holder, .call, "a look at a stale holder neither takes nor clears it")
  }

  /// context-grabber-m4ug (BugKit 0.4.8): the report's dictation takes the floor once, just before its mic opens: a
  /// free floor becomes the report's, a live call refuses it and keeps the floor, a stale holder gives way.
  func testTheReportsTakeIsTheOnlyAskThatTakesTheFloor() {
    var floor = MicFloor()
    XCTAssertNil(floor.reportTake(stillHolding: nobodyElse))
    XCTAssertEqual(floor.holder, .reportDictation)
    XCTAssertNil(floor.reportLook(stillHolding: nobodyElse), "its own hold is not busy")
    _ = floor.request(.call, stillHolding: nobodyElse)
    XCTAssertEqual(floor.reportTake(stillHolding: nobodyElse), .call)
    XCTAssertEqual(floor.holder, .call, "a live call keeps it")
    XCTAssertNil(floor.reportTake { _ in false })
    XCTAssertEqual(floor.holder, .reportDictation, "a stale holder gives way")
  }

  /// context-grabber-z5hn (BugKit 0.4.10): the report's dictation gives the floor back the moment it ends. Its holder
  /// still counts as recording here, so only the give-back can free it: chat is let in straight after.
  func testTheReportsGiveBackFreesTheFloorAtOnce() {
    var floor = MicFloor()
    XCTAssertNil(floor.reportTake(stillHolding: nobodyElse))
    XCTAssertEqual(
      floor.request(.chatVoice, stillHolding: nobodyElse), .refused(by: .reportDictation),
      "held until it gives it back")
    XCTAssertTrue(floor.reportGiveBack())
    XCTAssertNil(floor.holder)
    XCTAssertEqual(floor.request(.chatVoice, stillHolding: nobodyElse), .granted(took: nil))
    XCTAssertFalse(floor.reportGiveBack(), "chat's hold is not the report's to give back")
    XCTAssertEqual(floor.holder, .chatVoice)
  }

  /// context-grabber-z5hn: a call that took the mic from the report's dictation stops it; that stop's give-back
  /// arrives after the call has the floor and leaves the call holding it.
  func testAGiveBackAfterACallTookTheMicLeavesTheCallHoldingIt() {
    var floor = MicFloor()
    XCTAssertNil(floor.reportTake(stillHolding: nobodyElse))
    XCTAssertEqual(floor.request(.call, stillHolding: nobodyElse), .granted(took: .reportDictation))
    XCTAssertFalse(floor.reportGiveBack())
    XCTAssertEqual(floor.holder, .call)
  }

  /// Who enforces each row: the floor for the call and the two dictations; the board still checks the call for itself;
  /// and nobody yet for the board against either dictation, because the board's screen doesn't ask (#821 rewrites it).
  func testWhoEnforcesEachMicRow() {
    let nobodyYet = MicFloor.rules.filter { $0.enforcedBy == .nobodyYet }.map { "\($0.asker)/\($0.holder)" }
    XCTAssertEqual(
      Set(nobodyYet),
      [
        "chatVoice/whiteboardMic", "reportDictation/whiteboardMic", "whiteboardMic/chatVoice",
        "whiteboardMic/reportDictation",
      ])
    let board = MicFloor.rules.filter { $0.enforcedBy == .theBoard }.map { "\($0.asker)/\($0.holder)" }
    XCTAssertEqual(Set(board), ["whiteboardMic/call", "call/whiteboardMic", "whiteboardMic/whiteboardMic"])
    XCTAssertEqual(MicFloor.rules.filter { $0.enforcedBy == .floor }.count, 9)
  }
}
