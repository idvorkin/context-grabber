//  Bead context-grabber-4gg7: the app's side of `AudioArbiter` (ContextCore, host-tested). The arbiter decides who
//  plays and who records and in what order; these ports are the leaves: whether the call holds the session, whether a
//  recorder still records, and who pauses or stops. `wireAudio` connects the call and chat's dictation to it.

import Combine
import ContextCore
import Foundation

extension AppModel {
  /// #802: the floor's answer at `ask`, carried out; the holder that refuses the asker, nil when it may go ahead.
  @discardableResult
  func askAudio(_ ask: AudioAsk) -> AudioUser? { audio.ask(ask) }

  /// The call's start and its live edge, and chat's dictation, to `audio`. Called once in init, where these were set.
  func wireAudio() {
    call.willStart = { [weak self] in
      // The song pauses (#197), then the call takes the microphone and whoever had it stops (#448). Before the call
      // configures the session: chat dictation's restore must land first, or the call's mic is dead.
      self?.audio.callWillStart()
      self?.locateForCall()
    }
    // A call going live takes the mic too (it may not have come through willStart); an ended one lets it go, then the
    // gate (story 1071). No hop to the next run loop: a late stop would restore the session over the call's.
    callMicWatch = call.$snapshot.map(\.isActive).removeDuplicates().dropFirst().sink { [weak self] live in
      MainActor.assumeIsolated { self?.audio.callLive(live) }
    }
    chatVoice.askMic = { [weak self] in self?.audio.requestMic(.chatVoice) }
    chatVoice.micHeldElsewhere = { [weak self] in self?.audio.micHeld(otherThan: .chatVoice) }
  }

  /// What `audio` asks of the app and has it do. Each port reads what exists and makes nothing: the timer's yield goes
  /// to the timer only once it was made, the Cockpit's call is asked only when a rule asks about it.
  func audioPorts() -> AudioArbiter.Ports {
    AudioArbiter.Ports(
      holdsAudio: { [unowned self] user in
        // Whether a holder that refuses others (`AudioFloor.refusers`) has the session now.
        switch user {
        case .call: return self.call.snapshot.isActive
        case .cockpit: return self.cockpit.callLive
        case .timer, .breathe, .song, .card, .chatVoice, .reportDictation, .whiteboardMic: return false
        }
      },
      isRecording: { [unowned self] user in
        // Whether a holder on record is still recording: one that stopped without saying so holds nothing.
        switch user {
        case .call: return self.call.snapshot.isActive
        case .chatVoice: return self.chatVoice.recording
        case .reportDictation: return self.reporter.dictation.busy
        // ponytail: the board's screen neither asks the floor nor says its mic is on (WhiteboardView, rewritten by
        // #821), so the floor never records it as a holder. Wiring it: tapMic asks `audio.requestMic(.whiteboardMic)`,
        // its dictation's hostMicrophoneBusy asks `audio.micHeld(otherThan: .whiteboardMic)`, and this answers its
        // `micOn || micStarting`.
        case .whiteboardMic: return false
        case .timer, .breathe, .song, .card, .cockpit: return false
        }
      },
      yield: { [unowned self] holder, other in
        // Each of these returns at once when it is not sounding.
        switch holder {
        case .timer: self.gymModel?.yield(to: other)
        case .song: self.eulogySong.yield(to: other)
        // The recorders give way through the microphone's floor (`requestMic`), not here.
        case .call, .breathe, .card, .chatVoice, .reportDictation, .whiteboardMic, .cockpit: break
        }
      },
      chatVoiceYieldsToCall: { [unowned self] in self.chatVoice.yieldToCall() },
      stopReportDictation: { [unowned self] why in self.reporter.dictation.stop(why: why) },
      gate: { [unowned self] user, holding in self.audioGate.set(user, holding: holding) },
      log: { [log] type, fields in log.event(type, fields) })
  }
}
