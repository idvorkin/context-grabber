//  The call's audio on AVAudioEngine: the session, echo cancellation, the microphone and Larry's voice.
//
//  The session is `.playAndRecord` / `.voiceChat`, out of the speaker unless a headset is on. Echo cancellation is
//  iOS's voice-processing unit, switched on with `setVoiceProcessingEnabled(true)` on a stopped engine at prepare —
//  before anything starts, every call, so the first call after launch is built exactly like the tenth (#80, #88).
//  The mic is a tap on the input node at the hardware rate; CallSession resamples to 16 kHz. Larry's PCM16 is
//  scheduled on a player node at the rate `ready` named; the mixer converts it to the hardware's.
//
//  The watchdog (ContextCore's CallWatchdog) looks at both directions twice a second: a tap that goes quiet is
//  re-armed up to three times, a clock that stops with audio due is reopened, and a clock that never starts is
//  reopened once. Interruptions (a phone call, Siri) pause and resume; a route or configuration change rebuilds the
//  graph. Every boundary is a `call_audio` or `call_heal` event (docs/DEBUGGING.md).
//
//  Everything that touches AVAudio* runs in order on one queue; completions, buffers and health go to main.

import AVFoundation
import ContextCore
import Darwin
import UIKit

final class CallAudioEngine: CallAudio, @unchecked Sendable {
  var onHealth: ((String?) -> Void)?
  var onMicReopened: ((String) -> Void)?

  private let log: @Sendable (String, [String: Any]) -> Void
  private let queue = DispatchQueue(label: "grabber.call.audio")
  private let session = AVAudioSession.sharedInstance()

  // Touched only on `queue`.
  private var engine: AVAudioEngine?
  private var player: AVAudioPlayerNode?
  /// Story 1814: this call's audio session is the iPhone's to activate (a CallKit call). Set from the main thread
  /// before `prepare`; read on `queue`.
  var systemActivates: Bool {
    get { lock.withLock { systemActivation } }
    set { lock.withLock { systemActivation = newValue } }
  }
  private var systemActivation = false
  private var playerFormat: AVAudioFormat?
  /// Story 1813: the reconnect tones' own player on the call's mixer, so they go out through voice processing as
  /// Larry's audio does (the echo cancelling keeps hearing them as the call's output), and the files once read.
  private var cuePlayer: AVAudioPlayerNode?
  private var cueBuffers: [CallCue: AVAudioPCMBuffer] = [:]
  private var pendingCues: [UUID: CallCue] = [:]
  private var queuedCues: [CallCue] = []
  /// Under Larry's level: a tone is a cue, never a voice.
  private static let cueVolume: Float = 0.35
  private var outRate = 24000.0
  private var micListener: CallMicBufferHandler?
  /// #1574: the format the microphone's tap was armed with, for the route-change log.
  private var tapFormat: MicTapFormat?
  private var loggedMicRoute: MicRoute?
  private var outgoingTap: (previousPorts: [[String]], ports: [[String]], fields: [String: Any])?
  private var paused = false
  private var armedAt = 0.0
  private var lastBufferAt = 0.0
  private var micDeadline = MicStartupDeadline()
  private var micStalls = 0
  private var micStallRearm = false
  private var watchdog: DispatchSourceTimer?
  private var observers: [NSObjectProtocol] = []
  /// Which heal a queued retry belongs to (#198).
  private var healGate = HealGate()
  private var health: String?
  private var openedAt = 0.0
  private var clockLive = false
  private var clockReopened = false
  private var clockPrev = 0.0
  private var clockAdvancedAt = 0.0
  private var lastScheduledAt = 0.0
  private var lastReopenAt = 0.0
  private var firstBufferLogged = false
  /// #146 (a call that "played" Tony with nothing heard): per five seconds, the loudest sample the bridge sent and
  /// the loudest the mixer rendered, so the log says whether silence came in or sound got lost on the way out.
  private var rxPeak: Float = 0
  /// When this window's first audible frame from Larry arrived (#186).
  private var firstLoudRxAt: Double?
  private var mixPeak: Float = 0
  private var mixBuffers = 0
  /// #903: this window's samples of Larry's that the soft knee rounded down, so the mixer's peak stays under 1.0.
  private var limitedSamples = 0
  private var mixTapInstalled = false
  /// #442: Larry's bytes as one stream across frames (an odd frame's last byte waits for the next), and five seconds
  /// of how his frames arrived and were queued, logged as `call_playback`.
  private var rxStream = PCM16Stream()
  private var window = PlaybackWindow()
  /// #578: a copy of what is scheduled, so a heal's rebuild can play what the old player had not reached.
  private var tail = PlaybackTail(rate: 16000)
  /// The player's last running time: a stopped engine reads 0, and a rebuild after an OS stop must not replay what
  /// was heard (Fable on #578).
  private var heardPlayerS = 0.0
  /// A failed rebuild is waiting to be tried again: Larry's frames go to the tail, not the floor (Fable on #578).
  private var rebuildRetryPending = false

  /// The output, read from main for the stats line: guarded by `lock`.
  private let lock = NSLock()
  private var scheduledS = 0.0
  private var playhead = 0.0
  private var playerTimeS = 0.0
  private var playbackOpen = false
  private var oddFrames = 0
  private var underruns = 0
  private var publishedMicDeadline = MicStartupDeadline()
  /// Story 1073: the engine's echo cancellation, published for the main thread; nil with no engine.
  private var publishedVoiceProcessing: Bool?
  /// Story 1823: the echo canceller's input mute at the last mic arm, for the main thread's level lines.
  private var publishedVPInputMuted: Bool?
  /// Bead context-grabber-el3k: the tap's liveness, published for the main thread. The tap's last buffer is on an
  /// elapsed clock (bead context-grabber-4016), and the engine counts as running from what the tap last saw.
  private let elapsedClock = CallElapsedClock()
  private var publishedLastBufferAt: Double?
  private var publishedEngineRunning = false
  private var publishedPaused = false

  /// #441, #582: whether the app was in front when a start was tried, read on the audio queue without waiting on main.
  private var appState = "unknown"
  private var appObservers: [NSObjectProtocol] = []

  init(log: @escaping @Sendable (String, [String: Any]) -> Void) {
    self.log = log
    let center = NotificationCenter.default
    let states: [(Notification.Name, String)] = [
      (UIApplication.didBecomeActiveNotification, "active"), (UIApplication.willResignActiveNotification, "inactive"),
      (UIApplication.didEnterBackgroundNotification, "background"),
    ]
    for (name, state) in states {
      appObservers.append(
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
          self?.lock.withLock { self?.appState = state }
        })
    }
    DispatchQueue.main.async { [weak self] in
      let state = MainActor.assumeIsolated { UIApplication.shared.applicationState }
      let name = state == .active ? "active" : state == .background ? "background" : "inactive"
      self?.lock.withLock { self?.appState = name }
    }
  }

  private var nowMs: Double { Date().timeIntervalSince1970 * 1000 }
  var micCaptureTime: UInt64 { mach_absolute_time() }

  // MARK: - CallAudio

  func prepare(_ done: @escaping (Error?) -> Void) {
    AVAudioApplication.requestRecordPermission { [self] granted in
      queue.async { [self] in
        healGate.invalidate()
        guard granted else {
          log("call_audio", ["action": "permission", "ok": false])
          return main { done(CallAudioError("microphone permission denied — Settings → Grabber Native")) }
        }
        do {
          try configureSession()
          try buildEngine()
          observe()
          main { done(nil) }
        } catch {
          log("call_audio", ["action": "prepare", "ok": false, "message": describe(error)])
          teardown()
          main { done(error) }
        }
      }
    }
  }

  func openPlayback(outRate: Double) {
    queue.async { [self] in
      self.outRate = outRate
      rxStream = PCM16Stream()
      window = PlaybackWindow()
      tail = PlaybackTail(rate: outRate)
      heardPlayerS = 0
      do {
        try connectPlayer()
        try startEngine(why: "playback")
        player?.play()
        lock.withLock {
          playbackOpen = true
          scheduledS = 0
          playhead = 0
          playerTimeS = 0
          oddFrames = 0
          underruns = 0
        }
        openedAt = nowMs
        clockLive = false
        clockReopened = false
        lastScheduledAt = 0
        log(
          "call_audio",
          [
            "action": "playback_open", "out_rate": outRate, "ok": true,
            "hw_rate": engine?.outputNode.outputFormat(forBus: 0).sampleRate ?? 0,
            "io_buffer_ms": (session.ioBufferDuration * 1000).rounded(),
          ])
        startWatchdog()
      } catch {
        // #582: the app's state rides every refusal, so a held call's are told from real failures.
        log(
          "call_audio",
          [
            "action": "playback_open", "out_rate": outRate, "ok": false, "message": describe(error),
            "app_state": lock.withLock { appState },
          ])
      }
    }
  }

  func startMic(_ onBuffer: @escaping CallMicBufferHandler, _ done: @escaping (Error?) -> Void) {
    queue.async { [self] in
      micListener = onBuffer
      micStalls = 0
      micStallRearm = false
      do {
        try armTap()
        main { done(nil) }
      } catch {
        log(
          "call_audio",
          ["action": "mic_arm", "ok": false, "message": describe(error), "app_state": lock.withLock { appState }])
        main { done(error) }
      }
    }
  }

  /// A heal: the whole graph down and up again — the second call is the one that always worked (#88) — with the
  /// session re-asserted. Larry's unheard audio plays on the new graph after a short gap (#578).
  func restartMic(_ done: @escaping (Error?) -> Void) {
    queue.async { [self] in
      log("call_audio", ["action": "restart", "why": "heal"])
      do {
        try rebuild(why: "restart", micWait: false)
        main { done(nil) }
      } catch {
        log("call_audio", ["action": "restart", "ok": false, "message": describe(error)])
        main { done(error) }
      }
    }
  }

  func play(_ pcm: Data) {
    queue.async { [self] in
      guard let player, let format = playerFormat, let engine, engine.isRunning else {
        if rebuildRetryPending {
          // #578: the retry's new player plays it after what the old one had not reached.
          var samples = rxStream.decode(pcm)
          limitedSamples += PlaybackLimiter.apply(&samples)
          let duration = Double(samples.count) / outRate
          tail.append(samples, at: tail.durationS)
          lock.withLock {
            scheduledS += duration
            playhead += duration
          }
          return
        }
        // Nowhere to put it: the frame is lost, but its bytes still say where the next sample starts (#442).
        rxStream.skip(pcm)
        window.dropped()
        return
      }
      var samples = rxStream.decode(pcm)
      let now = currentPlayerTime()
      let head = lock.withLock { playhead }
      let queued = head - now
      let underrunsBefore = window.underruns
      window.scheduled(bytes: pcm.count, at: nowMs, queuedS: queued, previousAt: lastScheduledAt)
      lock.withLock {
        oddFrames = rxStream.oddFrames
        if window.underruns > underrunsBefore { underruns += 1 }
      }
      var framePeak: Float = 0
      for x in samples { framePeak = max(framePeak, abs(x)) }
      rxPeak = max(rxPeak, framePeak)
      if framePeak > 0.01, firstLoudRxAt == nil { firstLoudRxAt = nowMs }
      // #903: rx_peak above is what the bridge sent; headroom for the mixer's rate conversion is made here.
      limitedSamples += PlaybackLimiter.apply(&samples)
      guard schedule(samples, on: player, format: format) else { return }
      tail.prune(before: now)
      tail.append(samples, at: max(head, now))
      let duration = Double(samples.count) / outRate
      lock.withLock {
        scheduledS += duration
        playhead = max(playhead, now) + duration
      }
      lastScheduledAt = nowMs
      if !player.isPlaying { player.play() }
    }
  }

  /// One buffer of Larry's samples onto the player; false when there is nothing to schedule.
  private func schedule(_ samples: [Float], on player: AVAudioPlayerNode, format: AVAudioFormat) -> Bool {
    guard !samples.isEmpty,
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))
    else { return false }
    buffer.frameLength = AVAudioFrameCount(samples.count)
    samples.withUnsafeBufferPointer { src in
      // An empty chunk has no base address; a float buffer always has channel data.
      guard let channels = buffer.floatChannelData, let base = src.baseAddress else { return }
      channels[0].update(from: base, count: samples.count)
    }
    player.scheduleBuffer(buffer, completionHandler: nil)
    return true
  }

  /// Story 1813: a reconnect tone from its bundled file, mixed quietly into the call's audio.
  func playCue(_ cue: CallCue) {
    queue.async { [self] in
      queuedCues.append(cue)
      drainCues()
    }
  }

  private func drainCues() {
    guard !queuedCues.isEmpty, let engine, engine.isRunning, !paused else { return }
    let cues = queuedCues
    queuedCues.removeAll()
    for cue in cues {
      guard let buffer = cueBuffer(cue) else {
        log("call_cue", ["cue": cue.rawValue, "ok": false, "message": "call-\(cue.rawValue).wav is not in the app"])
        continue
      }
      if cuePlayer == nil {
        let tones = AVAudioPlayerNode()
        engine.attach(tones)
        engine.connect(tones, to: engine.mainMixerNode, format: buffer.format)
        tones.volume = Self.cueVolume
        cuePlayer = tones
      }
      guard let cuePlayer else { continue }
      let id = UUID()
      pendingCues[id] = cue
      cuePlayer.scheduleBuffer(buffer, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
        self?.queue.async { [weak self] in self?.pendingCues[id] = nil }
      }
      if !cuePlayer.isPlaying { cuePlayer.play() }
      log(
        "call_cue",
        [
          "cue": cue.rawValue, "ok": true, "seconds": Double(buffer.frameLength) / buffer.format.sampleRate,
          "voice_processing": engine.inputNode.isVoiceProcessingEnabled,
        ])
    }
  }

  private func cueBuffer(_ cue: CallCue) -> AVAudioPCMBuffer? {
    if let buffer = cueBuffers[cue] { return buffer }
    guard let url = Bundle.main.url(forResource: "call-\(cue.rawValue)", withExtension: "wav"),
      let file = try? AVAudioFile(forReading: url),
      let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
      (try? file.read(into: buffer)) != nil
    else { return nil }
    cueBuffers[cue] = buffer
    return buffer
  }

  /// Story 1816: the iPhone took the call's audio (a phone call answered over it) or gave it back. A pause and a
  /// rebuild, as an interruption is for an ordinary call; the first hand-over, before the engine exists, is the call's
  /// start and does nothing here.
  func systemAudio(active: Bool) {
    queue.async { [self] in
      log("call_audio", ["action": "system_audio", "active": active, "engine": engine != nil])
      if active {
        if paused { onInterruption(ended: true) }
      } else {
        onInterruption(ended: false)
      }
    }
  }

  /// Barge-in: everything of Larry's not yet heard goes. The player's clock restarts from zero.
  func flush() {
    queue.async { [self] in
      // #442: what follows is a new stream, even when a failed rebuild left no player to stop.
      rxStream.reset()
      tail.reset()
      heardPlayerS = 0
      // #576: the audio this flushed will never render, so the mixer's silence afterwards isn't a silent mixer.
      firstLoudRxAt = nil
      guard let player else { return }
      let now = currentPlayerTime()
      player.stop()
      lock.withLock {
        scheduledS -= max(0, playhead - now)
        playhead = 0
        playerTimeS = 0
      }
      clockPrev = 0
      clockAdvancedAt = nowMs
      // Its first frame finds an empty queue by design.
      lastScheduledAt = 0
      if engine?.isRunning == true { player.play() }
    }
  }

  func stop() {
    queue.async { [self] in
      healGate.invalidate()
      micListener = nil
      teardown()
      // Story 1814: a CallKit call's session is deactivated by the iPhone when its call ends.
      if !systemActivates {
        do {
          try session.setActive(false, options: .notifyOthersOnDeactivation)
          log("call_audio", ["action": "inactive", "ok": true])
        } catch {
          log("call_audio", ["action": "inactive", "ok": false, "message": describe(error)])
        }
      }
      setHealth(nil)
    }
  }

  func stats() -> PlaybackStats? {
    lock.withLock {
      guard playbackOpen else { return nil }
      let queued = max(0, playhead - playerTimeS)
      return PlaybackStats(
        scheduledS: scheduledS, playedS: max(0, scheduledS - queued), clockRunning: playerTimeS > 0, pendingS: 0,
        oddFrames: oddFrames, underruns: underruns)
    }
  }

  // #423, story 204: the deadline the queue last published (armTap and the watchdog tick), read without waiting
  // on the queue.
  func micStartupDeadline() -> MicStartupDeadline {
    lock.withLock { publishedMicDeadline }
  }

  func voiceProcessing() -> Bool? {
    lock.withLock { publishedVoiceProcessing }
  }

  /// Story 1823: on the main thread, from what the audio queue published.
  func micGate() -> [String: Any] {
    let (state, vpMuted, vp) = lock.withLock { (appState, publishedVPInputMuted, publishedVoiceProcessing) }
    var fields = Self.micGateFields(session: session, input: nil, appState: state, publishedVPMuted: vpMuted)
    if let vp { fields["vp"] = vp }
    return fields
  }

  /// Story 1829 (#1698): on the audio queue, lifts the mutes the rule names off what it reads now; no reset, no gap.
  func liftMicMutes(callKit: Bool, muted: Bool, _ done: @escaping CallMicMutesLifted) {
    queue.async { [self] in
      let input = engine?.inputNode
      let before = queueMicGate()
      let lifted = CallReopenRules.unmute(
        appInputMuted: AVAudioApplication.shared.isInputMuted, vpInputMuted: input?.isVoiceProcessingInputMuted,
        callKit: callKit, muted: muted)
      let failure = Self.lift(lifted, input: input)
      if let input {
        let vpMuted = input.isVoiceProcessingInputMuted
        lock.withLock { publishedVPInputMuted = vpMuted }
      }
      var after = queueMicGate()
      if let failure { after["message"] = failure }
      main { done(lifted, before, after) }
    }
  }

  /// Story 1823: on the audio queue, read off the engine itself.
  private func queueMicGate() -> [String: Any] {
    Self.micGateFields(
      session: session, input: engine?.inputNode, appState: lock.withLock { appState }, publishedVPMuted: nil)
  }

  /// Bead context-grabber-el3k: read on main when the bridge refuses a resume, without waiting on the audio queue.
  func micLiveness() -> CallMicLiveness {
    let now = elapsedClock.ms
    return lock.withLock {
      CallMicLiveness(
        engineRunning: publishedEngineRunning, interrupted: publishedPaused,
        lastBufferAgeMs: publishedLastBufferAt.map { max(0, now - $0) })
    }
  }

  private func currentMicDeadline() -> MicStartupDeadline {
    let route = session.currentRoute
    let bluetooth = (route.inputs + route.outputs).contains {
      $0.portType == .bluetoothHFP || $0.portType.rawValue.lowercased().contains("bluetooth")
    }
    return MicStartupDeadline(bluetooth: bluetooth, sampleRate: engine?.inputNode.outputFormat(forBus: 0).sampleRate)
  }

  /// The route as the devices line names it: `iPhone Microphone · Speaker`.
  static func describeRoute(
    _ route: AVAudioSessionRouteDescription = AVAudioSession.sharedInstance().currentRoute
  ) -> String {
    let input = route.inputs.map(\.portName).joined(separator: ", ")
    let output = route.outputs.map(\.portName).joined(separator: ", ")
    return "\(input.isEmpty ? "no microphone" : input) · \(output.isEmpty ? "no output" : output)"
  }

  // MARK: - on the queue

  /// The call's session category, also set by CallKit's start before it hands the audio over (story 1814).
  static func configureCategory(_ session: AVAudioSession = .sharedInstance()) throws {
    let options = AVAudioSession.CategoryOptions(rawValue: callShape.options)
    try session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
  }

  private func configureSession() throws {
    // Story 1828: setting the category again moves the route (back to AirPods after the USB mic was chosen, #1698),
    // so a reopen sets it only when it differs.
    if CallReopenRules.setsCategory(current: Self.sessionShape(session), wanted: Self.callShape) {
      try Self.configureCategory(session)
    } else {
      log("call_audio", ["action": "category_kept"])
    }
    // Story 1814: a CallKit call's session is activated by the iPhone, never by the app.
    if !systemActivates { try session.setActive(true) }
    log(
      "call_audio",
      [
        "action": "session", "ok": true, "category": "playAndRecord", "mode": session.mode.rawValue,
        "other_audio": session.isOtherAudioPlaying, "input_available": session.isInputAvailable,
        "rate": session.sampleRate, "io_buffer_ms": (session.ioBufferDuration * 1000).rounded(),
        "route": Self.describeRoute(),
      ])
  }

  private func buildEngine() throws {
    let engine = AVAudioEngine()
    // On a stopped engine, before anything starts: the input and output both run through voice processing.
    do {
      try engine.inputNode.setVoiceProcessingEnabled(true)
      log(
        "call_audio", ["action": "voice_processing", "ok": true, "enabled": engine.inputNode.isVoiceProcessingEnabled])
    } catch {
      // The call still works, with echo; say so where a bad call's log will show it.
      log("call_audio", ["action": "voice_processing", "ok": false, "message": describe(error)])
    }
    let enabled = engine.inputNode.isVoiceProcessingEnabled
    lock.withLock { publishedVoiceProcessing = enabled }
    let player = AVAudioPlayerNode()
    engine.attach(player)
    self.engine = engine
    self.player = player
    playerFormat = nil
    builtAt = nowMs
    watchConfiguration(of: engine)
  }

  private func connectPlayer() throws {
    guard let engine, let player else { throw CallAudioError("no audio engine") }
    guard let format = AVAudioFormat(standardFormatWithSampleRate: outRate, channels: 1) else {
      throw CallAudioError("no playback format at \(outRate) Hz")
    }
    engine.connect(player, to: engine.mainMixerNode, format: format)
    playerFormat = format
    let mixer = engine.mainMixerNode
    // GRABBER_SILENT: a zero-volume mixer between the main mixer and the speaker, so the tap below (the silent-mixer
    // heal's ear) still hears the call while the Mac hears nothing.
    if TestAudio.silent, !engine.attachedNodes.contains(where: { $0 is SilentMixer }) {
      let quiet = SilentMixer()
      engine.attach(quiet)
      engine.connect(mixer, to: quiet, format: nil)
      engine.connect(quiet, to: engine.outputNode, format: nil)
      quiet.outputVolume = 0
    }
    if mixTapInstalled { mixer.removeTap(onBus: 0) }
    mixer.installTap(onBus: 0, bufferSize: 4096, format: nil) { [weak self] buffer, _ in
      guard let self, let data = buffer.floatChannelData else { return }
      var peak: Float = 0
      for c in 0..<Int(buffer.format.channelCount) {
        for i in 0..<Int(buffer.frameLength) { peak = max(peak, abs(data[c][i])) }
      }
      self.queue.async {
        self.mixPeak = max(self.mixPeak, peak)
        self.mixBuffers += 1
      }
    }
    mixTapInstalled = true
  }

  private func startEngine(why: String) throws {
    guard let engine else { throw CallAudioError("no audio engine") }
    guard !engine.isRunning else { return }
    engine.prepare()
    let stateAtAttempt = lock.withLock { appState }
    do {
      try engine.start()
      ownStartAt = nowMs
      // #582: a refusal carries the app's state already; a success has to as well to tell them apart.
      log("call_audio", ["action": "engine_start", "why": why, "ok": true, "app_state": stateAtAttempt])
      if !queuedCues.isEmpty { queue.async { [weak self] in self?.drainCues() } }
    } catch {
      var fields: [String: Any] = [
        "action": "engine_start", "why": why, "ok": false, "message": describe(error), "app_state": stateAtAttempt,
      ]
      fields.merge(ErrorDetail.fields(error)) { a, _ in a }
      fields.merge(failureState(engine)) { a, _ in a }
      log("call_audio", fields)
      throw error
    }
  }

  /// #441, story 208: what the phone's audio looked like when a start failed — the 'what' (unspecified) error on
  /// 2026-10-20 came with nothing to say what refused.
  private func failureState(_ engine: AVAudioEngine) -> [String: Any] {
    func describe(_ f: AVAudioFormat) -> String { "\(Int(f.sampleRate)) Hz × \(f.channelCount)" }
    return [
      "category": session.category.rawValue, "mode": session.mode.rawValue, "rate": session.sampleRate,
      "route": Self.describeRoute(), "other_audio": session.isOtherAudioPlaying,
      "secondary_silenced": session.secondaryAudioShouldBeSilencedHint, "input_available": session.isInputAvailable,
      "input_channels": session.inputNumberOfChannels, "output_channels": session.outputNumberOfChannels,
      "since_build_ms": (nowMs - builtAt).rounded(),
      "in_vp": engine.inputNode.isVoiceProcessingEnabled,
      "mic_hw_format": describe(engine.inputNode.inputFormat(forBus: 0)),
      "mic_format": describe(engine.inputNode.outputFormat(forBus: 0)),
      "out_format": describe(engine.outputNode.inputFormat(forBus: 0)),
      "out_hw_format": describe(engine.outputNode.outputFormat(forBus: 0)),
    ]
  }

  /// #1574, story 088: what a route change did to the microphone's format. The tap keeps the format it was armed
  /// with; a headset that takes over mid-call can run the input at another rate. Logged, not acted on, until a call
  /// shows whether a stale tap is what goes quiet.
  private func tapFormatState(sessionRate: Double) -> [String: Any] {
    var fields: [String: Any] = ["tap_armed": tapFormat != nil, "session_rate": sessionRate]
    if let tapFormat {
      fields["tap_rate"] = tapFormat.rate
      fields["tap_channels"] = tapFormat.channels
    }
    if let node = engine?.inputNode {
      let format = node.outputFormat(forBus: 0)
      let input = MicTapFormat(rate: format.sampleRate, channels: Int(format.channelCount))
      fields["input_rate"] = input.rate
      fields["input_channels"] = input.channels
      fields["input_hw_rate"] = node.inputFormat(forBus: 0).sampleRate
      if let stale = tapFormat?.isStale(against: input) { fields["tap_stale"] = stale }
    }
    return fields
  }

  private func removeMicTap(from engine: AVAudioEngine) {
    guard tapFormat != nil else { return }
    if let loggedMicRoute {
      let current = micRoute(session.currentRoute)
      if current != loggedMicRoute, outgoingTap?.ports != current.ports {
        outgoingTap = (loggedMicRoute.ports, current.ports, tapFormatState(sessionRate: current.rate))
      }
    }
    engine.inputNode.removeTap(onBus: 0)
    tapFormat = nil
  }

  private func armTap() throws {
    guard let engine else { throw CallAudioError("no audio engine") }
    let input = engine.inputNode
    removeMicTap(from: engine)
    let format = input.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0 else {
      throw CallAudioError("no microphone input (format \(format))")
    }
    micDeadline = currentMicDeadline()
    lock.withLock { publishedMicDeadline = micDeadline }
    let rate = format.sampleRate
    log(
      "call_audio",
      [
        "action": "mic_arm", "rate": rate, "channels": Int(format.channelCount),
        "deadline_s": (micStallRearm ? CallWatchdog.micStallMs : micDeadline.ms) / 1000,
        "why": micStallRearm ? "mid_call_stall" : micDeadline.why,
        "other_audio": session.isOtherAudioPlaying,
        "input_available": session.isInputAvailable, "route": Self.describeRoute(),
      ])
    firstBufferLogged = false
    let wasRunning = engine.isRunning
    input.installTap(onBus: 0, bufferSize: AVAudioFrameCount(rate / 10), format: format) { [weak self] buffer, time in
      guard let self, let data = buffer.floatChannelData else { return }
      let capturedAt = time.isHostTimeValid ? time.hostTime : nil
      let samples = Array(UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
      self.queue.async { self.onTapBuffer(samples, rate: rate, capturedAt: capturedAt) }
    }
    tapFormat = MicTapFormat(rate: rate, channels: Int(format.channelCount))
    let vpMuted = input.isVoiceProcessingInputMuted
    lock.withLock { publishedVPInputMuted = vpMuted }
    armedAt = nowMs
    lastBufferAt = 0
    // #146: with voice processing on, the engine started for playback is stopped again by the time the mic arms
    // (before the tap or by it); started again as it was, the player kept its clock but fed the mixer silence
    // (rx_peak 0.87, mix_peak 0 on the phone). Whatever stopped it, connect the player afresh before the start.
    if !engine.isRunning, playerFormat != nil {
      log(
        "call_audio",
        ["action": "reconnect_player", "why": "engine stopped before the mic started it", "was_running": wasRunning])
      try connectPlayer()
    }
    try startEngine(why: "mic")
    if playerFormat != nil, let player, !player.isPlaying { player.play() }
  }

  private func onTapBuffer(_ samples: [Float], rate: Double, capturedAt: UInt64?) {
    guard let listener = micListener else { return }
    lastBufferAt = nowMs
    let running = engine?.isRunning == true
    lock.withLock {
      publishedLastBufferAt = elapsedClock.ms
      publishedEngineRunning = running
    }
    micStallRearm = false
    if !firstBufferLogged {
      firstBufferLogged = true
      log(
        "call_audio",
        ["action": "mic_first_buffer", "samples": samples.count, "rate": rate, "after_ms": (nowMs - armedAt).rounded()])
    }
    if health == CallWatchdog.micStopped { setHealth(nil) }
    main { listener(samples, rate, capturedAt) }
  }

  /// Everything down and up again on the same session and the same engine settings.
  /// `playing` / `listening`: what to bring back, for a retry after a failed rebuild already lost the player.
  /// `micWait`: a microphone that reads no input yet is waited for (story 1827); off for a heal that already waited.
  private func rebuild(why: String, playing: Bool? = nil, listening: Bool? = nil, micWait: Bool = true) throws {
    let wasListening = listening ?? (micListener != nil)
    let wasPlaying = playing ?? (playerFormat != nil)
    firstLoudRxAt = nil  // what was scheduled goes with the engine; the next window judges fresh audio (#199)
    // The stream's alignment stays (#442): a rebuild is local, and the bridge's bytes carry on where they were.
    lastScheduledAt = 0
    micStallRearm = false
    if wasPlaying {
      // #578: how far the old player got, read before it goes (the watchdog's last reading when its clock is gone),
      // and the tail cut there: what plays again on the new graph starts at its zero.
      let heardTo = max(currentPlayerTime(), heardPlayerS)
      tail.rebase(at: heardTo)
      heardPlayerS = 0
      let keepS = tail.durationS
      lock.withLock {
        // What the old player held beyond what plays again is what the rebuild lost.
        scheduledS -= max(0, playhead - heardTo - keepS)
        playhead = keepS
        playerTimeS = 0
      }
    }
    teardownEngineOnly()
    try configureSession()
    try buildEngine()
    if wasPlaying {
      try connectPlayer()
      try startEngine(why: why)
      player?.play()
      let keep = tail.unplayed(at: 0)
      if let player, let format = playerFormat, schedule(keep, on: player, format: format) {
        lastScheduledAt = nowMs
        log("call_audio", ["action": "requeue", "why": why, "kept_s": (tail.durationS * 100).rounded() / 100])
      }
      clockPrev = 0
      clockAdvancedAt = nowMs
    }
    log("call_audio", ["action": "rebuilt", "why": why].merging(queueMicGate()) { mine, _ in mine })
    keepChosenInput()
    if wasListening {
      // Story 1827: a microphone still switching over reads 0 Hz; wait for it rather than fail the reopen.
      if micWait, let input = engine?.inputNode.outputFormat(forBus: 0),
        input.sampleRate == 0 || input.channelCount == 0
      {
        let ticket = healGate.begin()
        micWaitTicket = ticket
        waitForMic(why: why, ticket: ticket, waitedMs: 0)
        return
      }
      try armTap()
      // #433, story 334: the session's first-frame window starts again from this reopen. Its own heal (`restart`)
      // re-arms that watch itself, and the stall re-arm never comes through here.
      if why != "restart" { main { [weak self] in self?.onMicReopened?(why) } }
    }
    audioBack()
  }

  /// Story 1827: polls a reopened microphone that reads no input yet, and arms it once it does; after two seconds
  /// it gives up as a failed reopen would, to the heal's retries.
  private func waitForMic(why: String, ticket: Int, waitedMs: Double) {
    guard healGate.isCurrent(ticket), let engine, micListener != nil else { return }
    let format = engine.inputNode.outputFormat(forBus: 0)
    switch CallReopenRules.micReady(
      inputRate: format.sampleRate, channels: Int(format.channelCount), waitedMs: waitedMs)
    {
    case .arm:
      micWaitTicket = nil
      log("call_audio", ["action": "mic_ready", "why": why, "waited_ms": waitedMs.rounded()])
      do {
        try armTap()
        audioBack()
        main { [weak self] in self?.onMicReopened?(why) }
      } catch {
        log("call_audio", ["action": "mic_arm", "ok": false, "message": describe(error)])
        healingRebuild(why: "mic not ready", micWait: false)
      }
    case .wait(let ms):
      if waitedMs == 0 {
        log("call_audio", ["action": "mic_wait", "why": why, "route": Self.describeRoute()])
      }
      queue.asyncAfter(deadline: .now() + ms / 1000) { [weak self] in
        self?.waitForMic(why: why, ticket: ticket, waitedMs: waitedMs + ms)
      }
    case .giveUp:
      micWaitTicket = nil
      log("call_audio", ["action": "mic_wait", "ok": false, "why": why, "waited_ms": waitedMs.rounded()])
      healingRebuild(why: "mic not ready", micWait: false)
    }
  }

  /// Story 1828: a reopen keeps the microphone chosen for the call, by Igor in the devices line or by Larry's
  /// set_input; both leave it as the session's preferred input.
  private func keepChosenInput() {
    let chosen = session.preferredInput
    guard
      let id = CallReopenRules.inputToRestore(chosen: chosen?.uid, live: session.currentRoute.inputs.first?.uid),
      let port = session.availableInputs?.first(where: { $0.uid == id })
    else { return }
    do {
      try session.setPreferredInput(port)
      log("call_audio", ["action": "input_kept", "ok": true, "input": port.portName])
    } catch {
      log("call_audio", ["action": "input_kept", "ok": false, "input": port.portName, "message": describe(error)])
    }
  }

  /// A heal's rebuild, tried again when it fails (#186: a failure used to leave the engine stopped, so the rest of
  /// the call was dead air in both directions). After the last try the call says its audio is gone.
  private func healingRebuild(
    why: String, attempt: Int = 0, ticket: Int? = nil, playing: Bool? = nil, listening: Bool? = nil,
    micWait: Bool = true
  ) {
    let ticket = ticket ?? healGate.begin()
    let playing = playing ?? (playerFormat != nil)
    let listening = listening ?? (micListener != nil)
    do {
      try rebuild(why: why, playing: playing, listening: listening, micWait: micWait)
      rebuildRetryPending = false
      if attempt > 0 { log("call_heal", ["action": "rebuild", "why": why, "ok": true, "attempt": attempt + 1]) }
    } catch {
      let retries = CallWatchdog.rebuildRetryMs
      log(
        "call_heal",
        [
          "action": "rebuild", "why": why, "ok": false, "attempt": attempt + 1, "message": describe(error),
          "retry_in_ms": attempt < retries.count ? retries[attempt] : -1,
        ])
      guard attempt < retries.count else {
        rebuildRetryPending = false
        healGaveUp = true
        inputAtGiveUp = session.currentRoute.inputs.first?.uid
        restoreAtGiveUp = (playing, listening)
        return setHealth(CallWatchdog.audioGone)
      }
      rebuildRetryPending = true
      queue.asyncAfter(deadline: .now() + retries[attempt] / 1000) { [weak self] in
        guard let self else { return }
        // The call ended or restarted, or a newer heal took over: this retry is not this call's any more.
        guard self.healGate.isCurrent(ticket), !self.observers.isEmpty else {
          return self.log("call_heal", ["action": "retry_dropped", "why": why, "attempt": attempt + 2])
        }
        self.healingRebuild(
          why: why, attempt: attempt + 1, ticket: ticket, playing: playing, listening: listening, micWait: micWait)
      }
    }
  }

  private func currentPlayerTime() -> Double {
    guard let player, let nodeTime = player.lastRenderTime, nodeTime.isSampleTimeValid,
      let t = player.playerTime(forNodeTime: nodeTime), t.sampleRate > 0
    else { return 0 }
    return Double(t.sampleTime) / t.sampleRate
  }

  // MARK: - the watchdog

  private func startWatchdog() {
    guard watchdog == nil else { return }
    let timer = DispatchSource.makeTimerSource(queue: queue)
    timer.schedule(deadline: .now() + .milliseconds(50), repeating: .milliseconds(50))
    timer.setEventHandler { [weak self] in self?.tick() }
    watchdog = timer
    timer.resume()
  }

  private var ticks = 0

  private func tick() {
    let now = nowMs
    let t = currentPlayerTime()
    lock.withLock { playerTimeS = t }
    if t > 0 {
      heardPlayerS = t
      tail.prune(before: t)  // an idle tail empties as the player drains
    }
    // The clock: polled every 50 ms until it runs; the greeting waits on it (#95).
    if playerFormat != nil, !clockLive {
      if t > 0 {
        clockLive = true
        clockPrev = t
        clockAdvancedAt = now
        log("call_audio", ["action": "clock_running", "after_ms": (now - openedAt).rounded()])
      } else if now - openedAt >= CallWatchdog.clockStartMs, !clockReopened {
        if !reopenDeferred(why: "clock") {
          clockReopened = true
          log("call_heal", ["action": "reopen_playback", "why": "output clock has not started after 2 s"])
          healingRebuild(why: "clock")
        }
        openedAt = nowMs
      }
    }
    ticks += 1
    guard ticks % 10 == 0 else { return }  // the rest twice a second

    if ticks % 100 == 0, playerFormat != nil { logOutputLevel() }

    // The mic: a tap that went quiet gets re-armed; three times and it is a fact.
    // #423: a tap re-armed after a mid-call stall keeps the ordinary grace; only startup gets the longer window.
    let starting = lastBufferAt == 0 && !micStallRearm
    if starting {
      micDeadline = micDeadline.extended(by: currentMicDeadline())
      lock.withLock { publishedMicDeadline = micDeadline }
    }
    let mic = CallWatchdog.mic(
      now: now, armed: tapFormat != nil && micListener != nil, paused: paused, armedAt: armedAt,
      lastBufferAt: lastBufferAt, startupDeadlineMs: starting ? micDeadline.ms : CallWatchdog.micStallMs)
    if mic == .stalled {
      if micStalls < CallWatchdog.micStallsBeforeGivingUp {
        micStalls += 1
        if lastBufferAt != 0 { micStallRearm = true }
        log(
          "call_heal",
          [
            "action": "rearm_tap", "why": "mic stalled", "no_buffer_ms": (now - max(lastBufferAt, armedAt)).rounded(),
            "attempt": micStalls, "of": CallWatchdog.micStallsBeforeGivingUp,
            "deadline_s": (starting ? micDeadline.ms : CallWatchdog.micStallMs) / 1000,
            "deadline_why": starting ? micDeadline.why : "mid_call_stall",
          ])
        do { try armTap() } catch {
          log("call_heal", ["action": "rearm_tap", "ok": false, "message": describe(error)])
        }
      } else if health != CallWatchdog.micStopped {
        log("call_heal", ["action": "give_up_tap", "why": "mic still stalled after re-arms"])
        setHealth(CallWatchdog.micStopped)
      }
    }

    // The output: audio due, a frame scheduled lately, and a clock that is not moving.
    guard clockLive else { return }
    let head = lock.withLock { playhead }
    let verdict = CallWatchdog.output(
      now: now, currentTime: t, previousTime: clockPrev, previousCheckAt: clockAdvancedAt, playhead: head,
      lastScheduledAt: lastScheduledAt)
    if t > clockPrev {
      clockPrev = t
      clockAdvancedAt = now
      if health == CallWatchdog.audioNotPlaying { setHealth(nil) }
    }
    if verdict == .stalled, now - lastReopenAt >= CallWatchdog.reopenMinGapMs {
      lastReopenAt = now
      guard !reopenDeferred(why: "output stall") else { return }
      log("call_heal", ["action": "reopen_playback", "why": "output clock stalled", "at_s": t, "due_s": head - t])
      setHealth(CallWatchdog.audioNotPlaying)
      healingRebuild(why: "output stall")
    }
  }

  /// #146: what came in, what the mixer rendered, and everything between the mixer and the speaker.
  private func logOutputLevel() {
    guard let engine else { return }
    // #146's net: Larry's audio arrived and was scheduled, yet the mixer rendered nothing for five seconds.
    let silentMixer = CallWatchdog.silentMixer(
      now: nowMs, firstLoudRxAt: firstLoudRxAt, mixBuffers: mixBuffers, mixPeak: mixPeak)
    let out = engine.outputNode
    let outFormat = out.outputFormat(forBus: 0)
    let outputs = session.currentRoute.outputs.map { "\($0.portName) [\($0.portType.rawValue)]" }
    log(
      "call_out_level",
      [
        "rx_peak": (Double(rxPeak) * 1000).rounded() / 1000, "mix_peak": (Double(mixPeak) * 1000).rounded() / 1000,
        "mix_buffers": mixBuffers, "limited": limitedSamples, "engine_running": engine.isRunning,
        "player_playing": player?.isPlaying ?? false,
        "player_volume": player?.volume ?? -1, "mixer_volume": engine.mainMixerNode.outputVolume,
        "session_volume": session.outputVolume, "out_rate": outFormat.sampleRate,
        "out_channels": Int(outFormat.channelCount),
        "out_vp": out.isVoiceProcessingEnabled, "in_vp": engine.inputNode.isVoiceProcessingEnabled,
        "category": session.category.rawValue, "mode": session.mode.rawValue, "outputs": outputs,
        "player_rate": playerFormat?.sampleRate ?? 0, "session_rate": session.sampleRate,
        "io_buffer_ms": (session.ioBufferDuration * 1000).rounded(),
      ])
    // #442: how Larry's frames arrived and were queued this window; nothing when none came.
    if !window.isEmpty {
      log(
        "call_playback",
        window.fields.merging(["carrying": rxStream.carrying, "odd_total": rxStream.oddFrames]) { _, new in new })
      window = PlaybackWindow()
    }
    let heals =
      silentMixer && nowMs - lastReopenAt >= CallWatchdog.reopenMinGapMs && !reopenDeferred(why: "silent mixer")
    firstLoudRxAt = CallWatchdog.carriedLoudRx(firstLoudRxAt: firstLoudRxAt, mixPeak: mixPeak, healed: heals)
    rxPeak = 0
    mixPeak = 0
    mixBuffers = 0
    limitedSamples = 0
    if heals {
      lastReopenAt = nowMs
      log("call_heal", ["action": "reopen_playback", "why": "mixer silent while Larry's audio arrives"])
      setHealth(CallWatchdog.audioNotPlaying)
      healingRebuild(why: "silent mixer")
    }
  }

  // MARK: - interruptions and route changes

  private struct MicRoute: Equatable {
    let ports: [[String]]
    let rate: Double
    let channels: Int
  }

  private static func ports(_ route: AVAudioSessionRouteDescription) -> [[String]] {
    [route.inputs.map(\.uid), route.outputs.map(\.uid)]
  }

  private func micRoute(_ route: AVAudioSessionRouteDescription) -> MicRoute {
    MicRoute(ports: Self.ports(route), rate: session.sampleRate, channels: session.inputNumberOfChannels)
  }

  private func logRouteChange(reason: String, previousPorts: [[String]]?) {
    guard loggedMicRoute != nil else { return }
    let route = session.currentRoute
    let current = micRoute(route)
    var fields = tapFormatState(sessionRate: current.rate)
    fields["action"] = "route_change"
    fields["reason"] = reason
    fields["route"] = Self.describeRoute(route)
    fields.merge(queueMicGate()) { mine, _ in mine }
    if let outgoingTap {
      if outgoingTap.ports != current.ports {
        self.outgoingTap = nil
      } else if previousPorts == nil || previousPorts == outgoingTap.previousPorts {
        for (key, value) in outgoingTap.fields { fields["before_rearm_\(key)"] = value }
        self.outgoingTap = nil
      }
    }
    loggedMicRoute = current
    log("call_audio", fields)
    reopenOnDeviceEvent(reason: reason, picked: false)
  }

  func inputPicked() {
    queue.async { [self] in reopenOnDeviceEvent(reason: "pick", picked: true) }
  }

  /// Story 1827: after a give-up a real device event, and only that, reopens the audio, once, as it was.
  private func reopenOnDeviceEvent(reason: String, picked: Bool) {
    let route = session.currentRoute
    guard healGaveUp, !observers.isEmpty,
      CallReopenRules.isDeviceEvent(
        picked: picked, reason: reason, liveInput: route.inputs.first?.uid, inputAtGiveUp: inputAtGiveUp),
      !reopenDeferred(why: "device event", deviceEvent: true)
    else { return }
    healGaveUp = false
    log(
      "call_audio",
      ["action": "reopen", "why": "device_event", "reason": reason, "route": Self.describeRoute(route)])
    healingRebuild(why: "device event", playing: restoreAtGiveUp.playing, listening: restoreAtGiveUp.listening)
  }

  private func observe() {
    guard observers.isEmpty else { return }
    loggedMicRoute = micRoute(session.currentRoute)
    let center = NotificationCenter.default
    observers.append(
      center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: nil) {
        [weak self] note in
        let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
        let ended = AVAudioSession.InterruptionType(rawValue: raw) == .ended
        self?.queue.async {
          // Story 1816: on a CallKit call the iPhone says when the audio goes and comes back (systemAudio).
          guard self?.systemActivates == false else { return }
          self?.onInterruption(ended: ended)
        }
      })
    observers.append(
      center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: nil) {
        [weak self] note in
        let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0
        let reason = AVAudioSession.RouteChangeReason(rawValue: raw).map(Self.name) ?? "\(raw)"
        let previous = note.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription
        let previousPorts = previous.map(Self.ports)
        self?.queue.async { self?.logRouteChange(reason: reason, previousPorts: previousPorts) }
      })
    observers.append(
      center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: nil) {
        [weak self] _ in
        self?.queue.async { self?.onReset(why: "media services reset") }
      })
  }

  /// A configuration change (a new hardware rate, a new route) stops the engine; rebuild while a call wants it.
  private var configObserver: NSObjectProtocol?

  private func watchConfiguration(of engine: AVAudioEngine) {
    if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
    configObserver = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
    ) { [weak self] _ in
      self?.queue.async { self?.onReset(why: "engine configuration change") }
    }
  }

  private var builtAt = 0.0
  /// Story 1826: when the audio last started its own engine; a configuration change soon after is its own doing.
  private var ownStartAt: Double?
  /// Story 1826: a recheck scheduled for a configuration change inside the own-change window, for this engine only.
  private var recheckPending = false
  /// Story 1827: the heal ticket of the reopen waiting for its microphone; stale once another heal or a stop began.
  private var micWaitTicket: Int?
  private var micWaiting: Bool { micWaitTicket.map { healGate.isCurrent($0) } == true && micListener != nil }
  /// Stories 1826-1827: the heal ran out of retries; the automatic triggers stay silent until a device event reopens
  /// the audio or a rebuild on any path brings it back.
  private var healGaveUp = false
  /// The microphone live when the heal gave up; another one live later is a device event.
  private var inputAtGiveUp: String?
  /// What the audio was doing when the heal gave up, brought back by the device event's reopen.
  private var restoreAtGiveUp = (playing: false, listening: false)

  /// A rebuild that brought the audio back ends a give-up.
  private func audioBack() {
    healGaveUp = false
    if health == CallWatchdog.audioGone { setHealth(nil) }
  }

  /// Stories 1826-1827: whether a reopen trigger leaves the audio to the heal already holding it; logged when it does.
  private func reopenDeferred(why: String, deviceEvent: Bool = false) -> Bool {
    guard
      let deferral = CallReopenRules.reopenDeferred(
        micWaiting: micWaiting, retryPending: rebuildRetryPending, healGaveUp: healGaveUp, deviceEvent: deviceEvent)
    else { return false }
    log("call_heal", ["action": "deferred", "why": why, "because": deferral.rawValue])
    return true
  }

  private func onReset(why: String) {
    guard let engine, !reopenDeferred(why: why) else { return }
    // Our own build (voice processing, a new connection) posts the same notification; only a stopped engine that
    // we did not just make needs rebuilding.
    if why == "engine configuration change" {
      let decision = CallReopenRules.onConfigurationChange(
        engineRunning: engine.isRunning, msSinceBuild: nowMs - builtAt, msSinceOwnStart: ownStartAt.map { nowMs - $0 })
      switch decision {
      case .ignore:
        log("call_audio", ["action": "configuration_change", "running": true, "rebuilt": false])
        return
      case .recheck(let afterMs):
        // Story 1826 (#1698): the audio's own start raised it. Look again once the window is over, once, in case a
        // real change stopped the engine inside it.
        log(
          "call_audio",
          ["action": "configuration_change", "running": false, "rebuilt": false, "recheck_ms": afterMs.rounded()])
        guard !recheckPending else { return }
        recheckPending = true
        queue.asyncAfter(deadline: .now() + afterMs / 1000) { [weak self, weak engine] in
          guard let self else { return }
          self.recheckPending = false
          guard let engine, engine === self.engine, !engine.isRunning else { return }
          self.onReset(why: why)
        }
        return
      case .rebuild:
        break
      }
    }
    log("call_audio", ["action": "rebuild", "why": why, "route": Self.describeRoute()])
    do { try rebuild(why: why) } catch {
      log("call_audio", ["action": "rebuild", "ok": false, "message": describe(error)])
    }
  }

  private func onInterruption(ended: Bool) {
    log("call_audio", ["action": "interruption", "kind": ended ? "ended" : "began"])
    guard engine != nil else { return }
    if !ended {
      paused = true
      lock.withLock { publishedPaused = true }
      return
    }
    paused = false
    lock.withLock { publishedPaused = false }
    // Fable on #578: a pause, not a heal; what was queued before a phone call is stale after it.
    tail.reset()
    do {
      try rebuild(why: "interruption ended")
      log("call_audio", ["action": "resumed", "ok": true])
    } catch {
      log("call_audio", ["action": "resumed", "ok": false, "message": describe(error)])
    }
  }

  private static func name(_ reason: AVAudioSession.RouteChangeReason) -> String {
    switch reason {
    case .newDeviceAvailable: return "new_device"
    case .oldDeviceUnavailable: return "device_gone"
    case .categoryChange: return "category"
    case .override: return "override"
    case .wakeFromSleep: return "wake"
    case .noSuitableRouteForCategory: return "no_route"
    case .routeConfigurationChange: return "configuration"
    default: return "unknown"
    }
  }

  // MARK: - teardown

  private func teardownEngineOnly() {
    if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
    configObserver = nil
    for cue in pendingCues.values {
      log(
        "call_cue", ["cue": cue.rawValue, "action": "cut", "message": "audio engine stopped before playback completed"])
    }
    pendingCues.removeAll()
    cuePlayer?.stop()
    cuePlayer = nil
    if let engine {
      removeMicTap(from: engine)
      if mixTapInstalled { engine.mainMixerNode.removeTap(onBus: 0) }
      player?.stop()
      engine.stop()
    }
    mixTapInstalled = false
    engine = nil
    lock.withLock {
      publishedVoiceProcessing = nil
      publishedLastBufferAt = nil
      publishedEngineRunning = false
    }
    player = nil
    playerFormat = nil
  }

  private func teardown() {
    watchdog?.cancel()
    watchdog = nil
    loggedMicRoute = nil
    outgoingTap = nil
    for cue in queuedCues {
      log("call_cue", ["cue": cue.rawValue, "action": "discarded", "message": "call ended before the cue could play"])
    }
    queuedCues.removeAll()
    teardownEngineOnly()
    for o in observers { NotificationCenter.default.removeObserver(o) }
    observers = []
    paused = false
    clockLive = false
    tail.reset()
    heardPlayerS = 0
    rebuildRetryPending = false
    healGaveUp = false
    lock.withLock {
      playbackOpen = false
      scheduledS = 0
      playhead = 0
      playerTimeS = 0
      publishedPaused = false
    }
  }

  private func setHealth(_ problem: String?) {
    guard health != problem else { return }
    health = problem
    main { [weak self] in self?.onHealth?(problem) }
  }

  private func main(_ block: @escaping () -> Void) { DispatchQueue.main.async(execute: block) }
}

struct CallAudioError: Error, LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

/// The simulator smoke's mute (GRABBER_SILENT): only ever attached under it.
private final class SilentMixer: AVAudioMixerNode {}
