//  Bead context-grabber-4gg7 (the 2026-12-14 review's fix #7): the audio floor carried out, in the order the app
//  carries it out. `AudioFloor` says who gives way to whom over the session and `MicFloor` who has the microphone;
//  this keeps the floor and does what they answer, through `Ports`, one step after another. Transcribed line for line
//  from AppModel (askAudio, requestMic, micHeld, the call's willStart and its live edge, the report's three mic hooks)
//  as of 27951d8ad; `AudioArbiterTests` pins every step's place, so a test that fails here is a change in behaviour.
//  Platform-free: no AVAudioSession, no Combine. AppModel says what each port does and calls it on the main actor.

/// Who keeps the phone's one audio session and its one microphone, and what each ask makes the others do.
public final class AudioArbiter {
  /// What the arbiter asks of the app, and what it has the app do.
  public struct Ports {
    /// Whether a holder that refuses others (`AudioFloor.refusers`: a call, the Cockpit's call) has the session now.
    public var holdsAudio: (AudioUser) -> Bool
    /// Whether a recorder on the floor's record is still recording: one that stopped without saying so holds nothing.
    public var isRecording: (AudioUser) -> Bool
    /// `holder` pauses or stops for `to` (the Gym Timer, the eulogy song). Each returns at once when it is not
    /// sounding, and must not make a holder that does not exist yet.
    public var yield: (_ holder: AudioUser, _ to: String) -> Void
    /// Chat's dictation stops for a call; it ignores this when idle.
    public var chatVoiceYieldsToCall: () -> Void
    /// The report's dictation stops (BugKit logs `why`).
    public var stopReportDictation: (_ why: String) -> Void
    /// The audio queues' gate (`AudioFloorGate`): who holds the session, for the timer's and breathing's cues.
    public var gate: (_ user: AudioUser, _ holding: Bool) -> Void
    /// A line in the session log.
    public var log: (_ type: String, _ fields: [String: String]) -> Void

    public init(
      holdsAudio: @escaping (AudioUser) -> Bool, isRecording: @escaping (AudioUser) -> Bool,
      yield: @escaping (_ holder: AudioUser, _ to: String) -> Void, chatVoiceYieldsToCall: @escaping () -> Void,
      stopReportDictation: @escaping (_ why: String) -> Void,
      gate: @escaping (_ user: AudioUser, _ holding: Bool) -> Void,
      log: @escaping (_ type: String, _ fields: [String: String]) -> Void
    ) {
      self.holdsAudio = holdsAudio
      self.isRecording = isRecording
      self.yield = yield
      self.chatVoiceYieldsToCall = chatVoiceYieldsToCall
      self.stopReportDictation = stopReportDictation
      self.gate = gate
      self.log = log
    }
  }

  private let ports: Ports
  /// Audit finding 4: who has the microphone, one holder or nobody.
  public private(set) var mic = MicFloor()

  public init(ports: Ports) {
    self.ports = ports
  }

  /// #802: `ask` at its moment. Every decision of `AudioFloor.decide` is carried out in the table's order; returns the
  /// holder that refuses the asker (and then nobody yields), nil when it may go ahead.
  @discardableResult
  public func ask(_ ask: AudioAsk) -> AudioUser? {
    for decision in AudioFloor.decide(ask, isHolding: ports.holdsAudio) {
      switch decision {
      case .refuse(let holder): return holder
      case .yield(let holder, let other): ports.yield(holder, other)
      }
    }
    return nil
  }

  /// `user` wants the microphone: nil when it may record, otherwise who has it. A call takes it from anyone; then
  /// chat's dictation yields (whether or not it held the floor) and the report's dictation stops if the call took the
  /// floor from it.
  @discardableResult
  public func requestMic(_ user: AudioUser) -> AudioUser? {
    let answer = mic.request(user, stillHolding: ports.isRecording)
    switch answer {
    case .refused(let holder):
      logRefusal(user, by: holder)
      return holder
    case .granted(let took):
      if let took { ports.log("mic_floor", ["action": "taken", "by": user.rawValue, "from": took.rawValue]) }
      if user == .call {
        // Chat's dictation yields to any call, as before the floor: it ignores this when idle, and a listing of the
        // microphones (which holds no floor) gives way too.
        ports.chatVoiceYieldsToCall()
        if took == .reportDictation { ports.stopReportDictation("call_started") }
      }
      return nil
    }
  }

  /// Who other than `user` has the microphone now, without asking for it.
  public func micHeld(otherThan user: AudioUser) -> AudioUser? {
    mic.heldByAnother(than: user, stillHolding: ports.isRecording)
  }

  /// A call is about to configure the session: the song pauses (#197), then the call takes the microphone and whoever
  /// had it stops (#448). Before the call's own setup, so chat dictation's restore lands first.
  public func callWillStart() {
    ask(.callStarts)
    requestMic(.call)
  }

  /// A call went live or ended. Live takes the mic (it may not have come through `callWillStart`), ended lets it go;
  /// then the gate, so the timer and breathing go silent while it holds the session (story 1071). At once, in the
  /// caller's turn: a late stop would restore the session over the call's.
  public func callLive(_ live: Bool) {
    if live { requestMic(.call) } else { mic.release(.call) }
    ports.gate(.call, live)
  }

  /// BugKit's `microphoneBusy` (context-grabber-m4ug): only a look; true when someone else records.
  public func reportLook() -> Bool {
    mic.reportLook(stillHolding: ports.isRecording) != nil
  }

  /// BugKit's `acquireMicrophone`: the report's dictation takes the floor just before its microphone opens. False
  /// (and logged) when a holder that is still recording keeps it.
  public func reportTake() -> Bool {
    guard let holder = mic.reportTake(stillHolding: ports.isRecording) else { return true }
    logRefusal(.reportDictation, by: holder)
    return false
  }

  /// BugKit's `releaseMicrophone` (context-grabber-z5hn): the dictation that took the floor gives it back as it ends.
  /// A call that took the mic from it keeps it, and nothing is logged.
  public func reportGiveBack() {
    if mic.reportGiveBack() {
      ports.log("mic_floor", ["action": "released", "by": AudioUser.reportDictation.rawValue])
    }
  }

  private func logRefusal(_ user: AudioUser, by holder: AudioUser) {
    ports.log("mic_floor", ["action": "refused", "asker": user.rawValue, "holder": holder.rawValue])
  }
}
