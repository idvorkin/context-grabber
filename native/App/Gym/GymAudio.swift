//  The Gym Timer's audio: the session, the background keepalive and the cues (stories 104, 105, 107).
//
//  The session is `playback` mixed with others, so a workout never pauses the music. Around each cue the duck
//  window (ContextCore's DuckWindow) adds `duckOthers` + `interruptSpokenAudioAndMixWithOthers` to the live
//  session, then lets go with a deactivate-and-reactivate: a paused podcast resumes only on deactivation, and
//  only when told (`notifyOthersOnDeactivation`). The keepalive is a looping second of -66 dB noise — real
//  samples, which iOS counts as live output — so the app keeps running, and speaking, with the screen locked.
//  The cues are sound files, never synthesis, in the chosen count voice (stories 182, 187): Adam, Igor's own clone
//  (scripts/make-timer-words.sh) or an Australian woman (scripts/make-timer-voice.sh).
//
//  Everything runs in order on one queue: a session call can block for a moment and must not stall the face.

import AVFoundation
import ContextCore

final class GymAudio: TimerAudio, @unchecked Sendable {
  private let log: SessionLog
  private let queue = DispatchQueue(label: "grabber.gym.audio")
  private let session = AVAudioSession.sharedInstance()
  private let gate: AudioFloorGate

  // Touched only on `queue`.
  private var wanted = false
  /// context-grabber-2r55: a call held the session at the last ask, so the timer let go of nothing it did not own.
  private var heldByCall = false
  private var active = false
  /// context-grabber-42r: iOS restarted its audio system since the last activation, so `active` is only cached.
  private var mediaReset = false
  private var loop: AVAudioPlayer?
  private var cues: [TimerCue: AVAudioPlayer] = [:]
  private var voice = CountVoice.default
  private var sampler: AVAudioPlayer?
  private var interruptionObserver: NSObjectProtocol?
  private var resetObserver: NSObjectProtocol?
  private var routeObserver: NSObjectProtocol?

  /// Music and podcasts play on, untouched, while the timer runs.
  private static let baseOptions: AVAudioSession.CategoryOptions = [.mixWithOthers]
  /// Around a cue: music turned down, spoken audio paused (and resumed when the window lets go).
  private static let duckOptions: AVAudioSession.CategoryOptions = [
    .mixWithOthers, .duckOthers, .interruptSpokenAudioAndMixWithOthers,
  ]

  init(log: SessionLog, gate: AudioFloorGate) {
    self.log = log
    self.gate = gate
    // The call let go: a workout still running takes the session back, after the call's own letting go.
    // A call starting under a running workout: the timer goes quiet at once, not at its next cue.
    gate.onChange { [weak self] holding in
      guard holding.contains(.call) else {
        self?.queue.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.takeBack() }
        return
      }
      self?.queue.async { [weak self] in
        guard let self, self.wanted || self.active else { return }
        _ = self.held("call_started")
      }
    }
    // A phone call takes the session; when it gives it back the keepalive has to be started again or the app
    // is suspended at the next lock.
    interruptionObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification, object: session, queue: nil
    ) { [weak self] note in
      let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
      let ended = AVAudioSession.InterruptionType(rawValue: raw) == .ended
      // context-grabber-42r: why iOS took the session, and whether it said to resume.
      let reason = (note.userInfo?[AVAudioSessionInterruptionReasonKey] as? UInt).map(TimerAudioLog.interruptionReason)
      let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
      let shouldResume = AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume)
      self?.queue.async {
        guard let self else { return }
        var fields: [String: Any] = ["kind": ended ? "ended" : "began", "wanted": self.wanted]
        if let reason { fields["reason"] = reason }
        if ended { fields["should_resume"] = shouldResume }
        self.log.event("timer_interruption", fields)
        if ended, self.wanted, !self.held("interruption_ended") {
          self.active = false
          self.activateAndLoop()
        } else if !ended {
          self.active = false
        }
      }
    }
    // context-grabber-42r: iOS restarting its audio system kills every player the timer made; logged, not yet healed,
    // so a workout gone silent says so.
    resetObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: nil
    ) { [weak self] _ in
      self?.queue.async {
        guard let self else { return }
        self.mediaReset = true
        self.log.event("timer_session", ["action": "media_reset", "wanted": self.wanted, "cached_active": self.active])
      }
    }
    // context-grabber-42r: headphones coming or going mid-workout, not the category change each duck window makes.
    routeObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.routeChangeNotification, object: session, queue: nil
    ) { [weak self] note in
      let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0
      guard AVAudioSession.RouteChangeReason(rawValue: raw) != .categoryChange, let self else { return }
      let route = self.route()
      self.queue.async {
        guard self.wanted || self.active else { return }
        self.log.event("timer_route", ["reason": AudioRouting.reasonName(raw), "route": route])
      }
    }
  }

  deinit {
    for observer in [interruptionObserver, resetObserver, routeObserver].compactMap({ $0 }) {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  /// Make every cue's player ahead of time, so the first count is not the first load.
  func loadCues() {
    queue.async { [self] in
      for cue in TimerCue.allCases where cues[cue] == nil { cues[cue] = player(voice.fileName(for: cue)) }
    }
  }

  /// The next cue is in this voice. A word still sounding in the old one stops, so the two never overlap.
  func setVoice(_ next: CountVoice) {
    queue.async { [self] in
      guard next != voice else { return }
      for player in cues.values where player.isPlaying { player.stop() }
      voice = next
      cues = [:]
      for cue in TimerCue.allCases { cues[cue] = player(voice.fileName(for: cue)) }
    }
  }

  /// The voice's "go", once, as a sample for the settings sheet. Mixed with the music like a cue; when the timer
  /// is not holding the session it is taken for the sample and let go after it.
  func sample(_ sampleVoice: CountVoice) {
    queue.async { [self] in
      guard let player = player(sampleVoice.fileName(for: .go)) else {
        log.event("timer_voice_sample", ["voice": sampleVoice.rawValue, "ok": false, "message": "no player"])
        return
      }
      guard !held("sample") else { return }
      sampler?.stop()
      sampler = player
      let borrowed = !active
      if borrowed {
        applyOptions(ducking: false)
        do {
          try session.setActive(true)
        } catch {
          log.event("timer_session", ["action": "active", "for": "sample", "ok": false, "message": "\(error)"])
        }
      }
      let ok = player.play()
      log.event("timer_voice_sample", ["voice": sampleVoice.rawValue, "ok": ok])
      guard borrowed else { return }
      queue.asyncAfter(deadline: .now() + player.duration + 0.3) { [self] in
        // The timer may have started meanwhile, or another sample be playing: then the session stays.
        guard !active, !(sampler?.isPlaying ?? false) else { return }
        do {
          try session.setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
          log.event("timer_session", ["action": "inactive", "for": "sample", "ok": false, "message": "\(error)"])
        }
      }
    }
  }

  /// START: the session goes active and the keepalive loops. Idempotent.
  func start() {
    queue.async { [self] in
      wanted = true
      guard !held("start"), !active else { return }
      applyOptions(ducking: false)
      activateAndLoop()
    }
  }

  /// RESET or leaving: stop the loop and let go of the session now, telling others they may resume.
  func stop() {
    queue.async { [self] in
      wanted = false
      guard !held("stop") else { return }
      deactivate()
    }
  }

  /// The finish: the timer no longer needs the session, but "done" is still playing. The duck window's own
  /// release, a moment after the cue, is the letting go.
  func stopWhenReleased() {
    queue.async { [self] in wanted = false }
  }

  func play(_ cue: TimerCue) {
    queue.async { [self] in
      // context-grabber-42r: whether the session and the keepalive were still up, and where the word went.
      var fields: [String: Any] = [
        "cue": cue.rawValue, "voice": voice.rawValue, "active": active && !mediaReset,
        "keepalive": loop?.isPlaying ?? false, "route": route(),
      ]
      if let holder = refuser() {
        standDown()
        fields.merge(["ok": false, "held_by": holder.rawValue]) { $1 }
        log.event("timer_cue", fields)
        return
      }
      guard let player = cues[cue] ?? player(voice.fileName(for: cue)) else {
        fields.merge(["ok": false, "message": "no player"]) { $1 }
        log.event("timer_cue", fields)
        return
      }
      cues[cue] = player
      player.currentTime = 0
      fields["ok"] = player.play()
      log.event("timer_cue", fields)
    }
  }

  // MARK: - DuckSession

  func setDucking(_ on: Bool) {
    queue.async { [self] in
      guard !held("options") else { return }
      applyOptions(ducking: on)
    }
  }

  func release() {
    queue.async { [self] in
      guard !held("release") else { return }
      // context-grabber-42r: a window letting go of a session the timer no longer held says so.
      if !active || mediaReset {
        log.event("timer_session", ["action": "release_idle", "wanted": wanted, "deactivation_attempted": active])
      }
      deactivate()
      if wanted { activateAndLoop() }
    }
  }

  // MARK: - on the queue

  /// Whether a call holds the session (story 1071): then the timer stands down without touching it, and logs what it
  /// held back.
  private func held(_ what: String) -> Bool {
    guard let holder = refuser() else { return false }
    standDown()
    log.event("timer_session", ["action": "held", "what": what, "held_by": holder.rawValue])
    return true
  }

  /// Who refuses the timer now: the floor, or the call it stood down for until the take-back.
  private func refuser() -> AudioUser? {
    gate.refusal(.timerStarts) ?? (heldByCall ? .call : nil)
  }

  /// The call has the session: stop what the timer plays and forget it was active, so the session is taken again
  /// (category and all) once the call lets go. No `setActive` or `setCategory` here: either would reach the call.
  private func standDown() {
    loop?.pause()
    for player in cues.values where player.isPlaying { player.stop() }
    sampler?.stop()
    active = false
    heldByCall = true
  }

  /// The call ended: a workout still running takes the session back with its keepalive.
  private func takeBack() {
    guard heldByCall, gate.refusal(.timerStarts) == nil else { return }
    heldByCall = false
    log.event("timer_session", ["action": "taken_back", "wanted": wanted])
    guard wanted, !active else { return }
    applyOptions(ducking: false)
    activateAndLoop()
  }

  /// The outputs sound goes to now, by port type.
  private func route() -> String {
    TimerAudioLog.route(session.currentRoute.outputs.map(\.portType.rawValue))
  }

  private func player(_ name: String) -> AVAudioPlayer? {
    guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
      log.event("error", ["where": "timer_audio", "message": "\(name).wav is not in the bundle"])
      return nil
    }
    do {
      let player = try AVAudioPlayer(contentsOf: url)
      player.volume = TestAudio.volume()
      player.prepareToPlay()
      return player
    } catch {
      log.event("error", ["where": "timer_audio", "message": "\(name).wav: \(error.localizedDescription)"])
      return nil
    }
  }

  private func applyOptions(ducking: Bool) {
    let options = ducking ? Self.duckOptions : Self.baseOptions
    let names = ducking ? "mixWithOthers,duckOthers,interruptSpokenAudioAndMixWithOthers" : "mixWithOthers"
    do {
      try session.setCategory(.playback, mode: .default, options: options)
      log.event("timer_session", ["action": "options", "options": names, "ok": true])
    } catch {
      log.event("timer_session", ["action": "options", "options": names, "ok": false, "message": "\(error)"])
    }
  }

  private func activateAndLoop() {
    do {
      try session.setActive(true)
      active = true
      mediaReset = false
      log.event("timer_session", ["action": "active", "ok": true, "other_audio": session.isOtherAudioPlaying])
    } catch {
      log.event("timer_session", ["action": "active", "ok": false, "message": "\(error)"])
    }
    if loop == nil {
      loop = player("keepalive")
      loop?.numberOfLoops = -1
    }
    loop?.currentTime = 0
    let ok = loop?.play() ?? false
    log.event("timer_keepalive", ["action": "start", "ok": ok])
  }

  private func deactivate() {
    guard active else { return }
    active = false
    loop?.pause()
    // A cue still sounding would make the deactivation fail as busy; the window's holds are longer than any cue.
    for player in cues.values where player.isPlaying { player.stop() }
    sampler?.stop()
    log.event("timer_keepalive", ["action": "stop", "ok": true])
    do {
      try session.setActive(false, options: .notifyOthersOnDeactivation)
      log.event("timer_session", ["action": "inactive", "ok": true])
    } catch {
      log.event("timer_session", ["action": "inactive", "ok": false, "message": "\(error)"])
    }
  }
}
