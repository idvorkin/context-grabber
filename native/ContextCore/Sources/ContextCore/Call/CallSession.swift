//  A Larry call: the socket, the microphone, the speaker and the captions, with no platform in it, so the whole
//  thing runs under a fake socket, a fake audio layer and a fake clock on the Mac.
//
//    idle ─start→ connecting ─ready→ live ─(stop | closed | drop)→ ended ─start→ …
//
//  The bridge decides everything about the conversation. This class decides only: when the mic opens (on
//  `ready`, not before), what leaves the phone (nothing while muted), when playback is cut (on `interrupted`), how
//  a dead microphone is healed, and how the call is reported to have ended. Every boundary is a `call_*` event in
//  the session log (docs/DEBUGGING.md).
//
//  Main thread only: the app hops socket messages, mic buffers and audio callbacks onto the main queue before
//  calling in, and the fakes call straight through.
//
//  Spec: docs/superpowers/specs/2026-08-28-native-call-screen-design.md; the native differences are under step 3
//  of docs/superpowers/specs/2026-10-04-swift-native-app-design.md. Port of lib/callSession.ts.

import Foundation

public enum CallState: String, Sendable { case idle, connecting, live, ended }

public enum CaptionWho: String, Sendable { case igor, larry, tool, note }

extension CaptionWho {
  /// Story 1077 (the Cockpit's story 322): what is Larry's own, drawn in his purple. The tool lines and notes he puts
  /// in himself, and on Direct his spoken lines; on the other backends the voice speaking is Tony.
  public func isLarrysOwn(on backend: CallBackend) -> Bool {
    switch self {
    case .tool, .note: return true
    case .larry: return backend == .direct
    case .igor: return false
    }
  }
}

public struct CaptionRow: Equatable, Identifiable, Sendable {
  public var id: Int
  public var who: CaptionWho
  public var text: String
  /// Igor's words as the recognizer still hears them — not yet settled.
  public var pending: Bool
  /// #897, story 332: the live line's sentence has left the phone — the recognizer heard him finish it — and the
  /// agent doesn't have it yet. Only ever on the pending row.
  public var sent: Bool
  /// #467, #897, story 216: the agent has Igor's sentence and Larry has not answered yet.
  public var heard: Bool
  /// Story 1837: the sentence has been sent for 8 seconds and the agent still doesn't have it. Only ever on a sent
  /// pending row.
  public var unheard: Bool

  public init(
    id: Int, who: CaptionWho, text: String, pending: Bool, sent: Bool = false, heard: Bool = false,
    unheard: Bool = false
  ) {
    self.id = id
    self.who = who
    self.text = text
    self.pending = pending
    self.sent = sent
    self.heard = heard
    self.unheard = unheard
  }
}

public struct CallSnapshot: Equatable, Sendable {
  public var state: CallState = .idle
  public var backend: CallBackend?
  /// The voice the call was placed in (#98).
  public var voice: CallVoice = .default
  /// The speech-to-text a Direct call was placed with (#556).
  public var stt: CallSTT = .default
  /// The scheduler's clock (ms) when the bridge said `ready`; the timer counts from here.
  public var startedAt: Double?
  /// The bridge's reason (or `connection lost`), raw — the screen shows `CallProtocol.endingText` of it.
  public var endedReason: String?
  /// True when the ending was a failure rather than a hang-up.
  public var endedBadly = false
  /// #440: this ending is a handoff's, and the call is dialling again at once: not a call that ended.
  public var redialing = false
  /// Bead context-grabber-udt4: the connection dropped and the phone is taking up the same conversation again.
  public var reconnecting = false
  /// Story 1816 (bead context-grabber-6rkw): a phone call answered over this one, with the iPhone's call screen on:
  /// nothing is sent and nothing played until it ends.
  public var onHold = false
  public var captions: [CaptionRow] = []
  public var muted = false
  /// Each problem that did not end the call, in its own slot.
  public var problems = CallProblems()
  /// #582, story 829: the scheduler's clock when the call began waiting for the app to start its mic; nil when not.
  public var heldSince: Double?
  /// Story 1078: the chat thread the Cockpit made for this call, once it says so; kept through the ending and a
  /// handoff redial, cleared by a call Igor places.
  public var thread: String?

  public init() {}

  /// Waiting for the app to come forward before the mic can start.
  public var held: Bool { heldSince != nil }

  /// The problem line: the worst one still standing (the mic not reaching Larry, a bridge error, …). Computed.
  public var problem: String? { problems.line }

  public var isActive: Bool { state == .connecting || state == .live }

  /// The home tile's corner badge for a call left running: one short line, so the Call tile keeps its neighbours'
  /// size (Codex on #295). `nowMs` is on the clock `startedAt` is.
  public func tileBadge(nowMs: Double) -> String? {
    switch state {
    case .connecting: return "calling\u{2026}"
    case .live:
      let s = max(0, Int((nowMs - (startedAt ?? nowMs)) / 1000))
      return "\(s / 60):\(String(format: "%02d", s % 60))"
    case .idle, .ended: return nil
    }
  }
}

/// A one-shot timer the scheduler handed out.
public protocol CallTimer: AnyObject {
  func cancel()
}

/// The clock and the timers, so tests can move time by hand.
public protocol CallScheduler: AnyObject {
  /// Milliseconds; the app uses the wall clock.
  var now: Double { get }
  /// Bead context-grabber-4016: milliseconds on a clock that counts through sleep and never jumps when the wall clock
  /// is set (`CallElapsedClock` in the app). `after`'s timers may fire late, so deadline checks re-read this clock.
  var elapsed: Double { get }
  func after(_ ms: Double, _ block: @escaping () -> Void) -> CallTimer
}

/// The socket the session uses. Callbacks arrive on the main thread.
public protocol BridgeSocket: AnyObject {
  var onOpen: (() -> Void)? { get set }
  var onText: ((String) -> Void)? { get set }
  var onBinary: ((Data) -> Void)? { get set }
  /// The socket is gone — closed by the far end, or failed. The argument says why, for the log.
  var onClose: ((String) -> Void)? { get set }
  func send(text: String, completion: ((Error?) -> Void)?)
  func send(data: Data)
  func close()
}

public typealias CallMicBufferHandler = (_ samples: [Float], _ sampleRate: Double, _ capturedAt: UInt64?) -> Void

/// The audio half: microphone in, speaker out. Completions and buffers arrive on the main thread.
public protocol CallAudio: AnyObject {
  /// The audio layer's own verdict — a mic that stopped, audio not playing — or nil when fine. Set by the session.
  var onHealth: ((String?) -> Void)? { get set }
  /// #433, story 334: the audio rebuilt itself and opened the mic again (a route or configuration change, a stalled
  /// clock), with why. Set by the session; not called for the session's own `restartMic`.
  var onMicReopened: ((String) -> Void)? { get set }
  /// Session, permission, echo cancellation. Called before the socket opens, so the prompt comes first.
  func prepare(_ done: @escaping (Error?) -> Void)
  /// Open the mic; the capture timestamp and this clock use the same timebase.
  var micCaptureTime: UInt64 { get }
  func startMic(_ onBuffer: @escaping CallMicBufferHandler, _ done: @escaping (Error?) -> Void)
  /// Close and reopen the mic — a heal.
  func restartMic(_ done: @escaping (Error?) -> Void)
  /// Playback at the rate the bridge named.
  func openPlayback(outRate: Double)
  /// One binary frame from the bridge, PCM16 LE at the playback rate.
  func play(_ pcm: Data)
  /// Barge-in: drop everything scheduled and not yet heard.
  func flush()
  /// Mic, playback, session — all of it. Idempotent.
  func stop()
  /// The output side, for the periodic log line; nil before playback opens.
  func stats() -> PlaybackStats?
  /// Current route and input format, for the no-first-buffer watch (#423).
  func micStartupDeadline() -> MicStartupDeadline
  /// Story 1073: echo cancellation on the call's microphone, for the bridge; nil before the engine exists.
  func voiceProcessing() -> Bool?
  /// Story 1813: a reconnect tone, mixed quietly into the call's own audio.
  func playCue(_ cue: CallCue)
  /// Bead context-grabber-el3k: whether the mic tap is delivering now, for a refused resume.
  func micLiveness() -> CallMicLiveness
  /// Story 1823 (#1698): what could be holding the mic silent — iOS's own mic mute, the echo canceller's, the app's
  /// state, the input the app asked for — for the per-second level lines. Empty when the audio layer can't say.
  func micGate() -> [String: Any]
  /// Story 1827: a microphone was picked for the call (the devices line or Larry's set_input); after the audio gave
  /// up it reopens it once.
  func inputPicked()
  /// Story 1829 (#1698): lift the mutes `CallReopenRules.unmute` names from what the audio reads now, with no reset
  /// and no gap; `done` on main with what it lifted and the mic's gate fields before and after.
  func liftMicMutes(callKit: Bool, muted: Bool, _ done: @escaping CallMicMutesLifted)
}

/// Story 1829: what was lifted, and the gate fields (as `micGate`) before and after.
public typealias CallMicMutesLifted = (
  _ lifted: CallReopenRules.Unmute, _ before: [String: Any], _ after: [String: Any]
) -> Void

extension CallAudio {
  public func micStartupDeadline() -> MicStartupDeadline { MicStartupDeadline() }
  /// Story 1073: echo cancellation on the call's microphone; nil when the audio layer can't say.
  public func voiceProcessing() -> Bool? { nil }
  /// An audio layer that can't say is never live, so a refusal starts its audio the usual way.
  public func micLiveness() -> CallMicLiveness { .unknown }
  public func micGate() -> [String: Any] { [:] }
  public func inputPicked() {}
  /// An audio layer that can't read a mute lifts none of its own; the iPhone's is still asked on a CallKit call.
  public func liftMicMutes(callKit: Bool, muted: Bool, _ done: @escaping CallMicMutesLifted) {
    done(CallReopenRules.unmute(appInputMuted: false, vpInputMuted: nil, callKit: callKit, muted: muted), [:], [:])
  }
}

public struct CallSessionDeps {
  /// #417, story 085: resolved for every start, including restart and automatic redial.
  public var callSettings: () -> CallSettings = { CallSettings() }

  public var connect: (String) throws -> BridgeSocket
  public var audio: CallAudio
  public var scheduler: CallScheduler
  /// Where the call narrates itself: `call_*` events with their fields.
  public var log: (String, [String: Any]) -> Void
  /// This launch's call log as text, for the dump the bridge gets at a hang-up (#92). nil: no dump.
  public var diagnostics: (() -> String)?
  /// The build, for the bridge's records (#78).
  public var build: String
  /// #582: the app's state now — active, inactive or background. A refused mic start holds unless it is active.
  public var appState: () -> String = { "active" }
  /// #582: the held call's notification, posted once per call and removed when the hold ends.
  public var holdNotice: (CallHoldNotice) -> Void = { _ in }
  /// Story 1073: what the call says about itself (device, route, audio, network), read when the socket opens, for
  /// the start frame; nil sends none.
  public var meta: () -> CallMeta? = { nil }
  /// Story 1808: the microphones and outputs, for the `devices` frame when the socket opens; nil sends none.
  public var devices: () -> CallDeviceList? = { nil }
  /// Stories 1829-1830: whether this call is on the iPhone's call screen (a CallKit call), for `call_start` and the
  /// mutes a silent mic has lifted.
  public var callKit: () -> Bool = { false }
  /// Story 1829: ask the iPhone to unmute its call, so it and the app agree; only on a CallKit call Igor hasn't muted.
  public var requestCallKitUnmute: () -> Void = {}
  /// Bead context-grabber-xb4i: how long ago a Mute was asked of the iPhone that it hasn't carried out yet; nil when
  /// none is on its way.
  public var muteRequestAgeMs: () -> Double? = { nil }

  public init(
    connect: @escaping (String) throws -> BridgeSocket, audio: CallAudio, scheduler: CallScheduler,
    log: @escaping (String, [String: Any]) -> Void = { _, _ in }, diagnostics: (() -> String)? = nil,
    build: String = ""
  ) {
    self.connect = connect
    self.audio = audio
    self.scheduler = scheduler
    self.log = log
    self.diagnostics = diagnostics
    self.build = build
  }
}

public final class CallSession {
  /// Mic buffers that are exactly zero before the mic is re-armed. A dead capture graph is zero to the sample; a
  /// quiet room never is (#88). Ten buffers ≈ one second.
  public static let zeroBuffersBeforeRearm = 10
  /// #440, story 322: a connection lost this soon after the phone's network changed is a handoff, and redials.
  public static let handoffWindowMs = 10_000.0
  /// #1417, stories 1075, 1076: a drive trades cellular and Wi-Fi often; three handoff redials a minute, no more.
  public static let handoffRedialsPerMinute = 3
  public static let handoffRedialMinuteMs = 60_000.0
  /// #577: Larry's audio still this far ahead of the speaker holds a zero-run rearm on a mic that was live.
  public static let rearmHoldQueuedS = 0.3
  public static let micSilent = "the microphone is delivering silence"
  public static let micNotReaching = "the microphone is not reaching Larry"
  /// Ordinary startup watch (#88); Bluetooth and a zero input rate get longer (#423).
  public static let firstFrameMs = MicStartupDeadline().ms
  /// #433, story 334: engine reopens that restart one first-frame watch; later ones keep the window running.
  public static let reopensPerWatch = 3
  /// How long the bridge gets to acknowledge the first mic frame. Mirrors the page.
  public static let micAckMs = 5000.0
  /// Both directions' counters go in the log this often (#106).
  public static let statsEveryMs = 5000.0

  public private(set) var snapshot = CallSnapshot()
  /// Every change to the snapshot.
  public var onChange: ((CallSnapshot) -> Void)?
  /// 0…1 per mic buffer while the mic is open — muted included; 0 once when the call ends. Its own channel: ten
  /// updates a second must not redraw the captions.
  public var onLevel: ((Double) -> Void)?
  /// #1699, story 1822: the bridge asked for a microphone (nil: Automatic), with its request id.
  public var onSetInput: ((String?, String?) -> Void)?

  let deps: CallSessionDeps
  private let url: String
  private var socket: BridgeSocket?
  /// Bumped by every start: a completion from an earlier call must not act on this one.
  private var generation = 0
  /// Story 1819: the end of a hold that has gone on too long.
  private var holdCap: CallTimer?
  /// Story 1819: when the phone hold began, on the elapsed clock. Kept through automatic redials, so a redial
  /// never restarts the 15 minutes.
  private var holdStartedAt: Double?
  /// Story 1816: the mic (and playback) were due to open while on hold; they open when the hold lifts.
  private var micWaitsForHold = false

  /// What the bridge is told about the mic: muted by Igor, or on hold for a phone call.
  private var bridgeMuted: Bool { snapshot.muted || snapshot.onHold }
  private var audioPrepared = false
  private var micCaptureAfter: UInt64?
  /// Bead context-grabber-udt4: the bridge's word for this conversation and its token (never logged), from `ready`.
  private var resumable: (session: String, token: String)?
  /// A drop being taken up again: when it dropped (on the scheduler's elapsed clock, bead context-grabber-4016), how
  /// many tries went out, and when to try again or end.
  private var reconnect: (droppedAt: Double, tries: Int, timer: CallTimer?)?
  /// A fresh call started because the bridge refused to resume: it says so once it is live.
  private var freshAfterRefusal = false
  /// Story 1837: times a sent live line until the agent has it. Made in init, as it calls back into the session.
  private var unheardWatch: CallUnheardWatch?
  private var unheardHeld = false
  /// Bead context-grabber-el3k: that fresh call kept the old call's running audio (its mic tap was live), so it
  /// neither prepares audio nor counts a buffer captured before it was live.
  private var audioKeptAfterRefusal = false

  private var framesSent = 0
  /// Stories 1082 and 1083: how the mic sounded, per five seconds in `call_stats` and for the call at its ending.
  private var micSound = MicSound()
  /// Story 1823: one line a second for the first 10 s, and again after a rebuild, a re-arm or a route change.
  private var micLevel = MicLevelWatch()
  /// Binary frames the socket delivered — not what the speaker rendered; `audio.stats()` says that.
  private var framesReceived = 0
  private var bytesReceived = 0
  private var lastAudioAt = 0.0
  private var lastTextAt = 0.0
  private var awaitingResumedAudio = false
  /// #567: Larry's last finished row, and whether an interruption since then may bring it back as text.
  private var lastLarryRow = ""
  private var cutOffPending = false
  /// #440, #439, story 209: the last frame of any kind each way, so a lost socket says how quiet the line was.
  private var lastRxAt = 0.0
  private var lastTxAt = 0.0
  private var statsTimer: CallTimer?
  private var zeroRun = 0
  /// The call's one mic restart, shared by the three watches that may ask for it: no first buffer, a run of zeros,
  /// and a missed mic_ack. Whichever asks after it is spent reports instead (state-machine audit, 2026-11-10).
  private var micRestarted = false
  /// Story 1829: this call's mutes were lifted once (`unmuteTried`), and the audio has not answered yet (`Pending`).
  private var unmuteTried = false
  private var unmutePending = false
  /// Bead context-grabber-xb4i: the lift's wait for a Mute on its way was logged this call.
  private var liftWaitLogged = false
  /// Story 1829: when a lift that lifted something answered, on the elapsed clock; its grace runs from here.
  private var liftedAt: Double?
  /// #364: whether any mic buffer this call carried sound, so a zero-run heal says if the mic was ever live.
  private var micHeard = false
  /// #577: a zero-run rearm is waiting for Larry's queued words to play; logged once per wait.
  private var rearmHeld = false
  /// A zero-run rearm's restart has finished and waits for its first sound, for `audio_back` whether or not the mic
  /// was live before.
  private var awaitingSoundAfterRearm = false
  private var firstFrameTimer: CallTimer?
  /// #582: the ceiling on a hold, and whether this call has posted its one notification.
  private var holdTimer: CallTimer?
  private var holdNoticePosted = false
  /// The rate `ready` named, for a held call's playback opening again.
  private var outRate = 24000.0
  private var micOpenedAt = 0.0
  private var firstFrameDeadline = MicStartupDeadline()
  /// #433: how many engine reopens this watch has restarted from; a route that keeps flapping can't hold off the heal.
  private var watchReopens = 0
  /// One automatic redial per dead burst; cleared by a call whose mic delivers.
  private var redialed = false
  /// #440: when the phone's network last changed under this call (0: not since it started).
  private var networkChangedAt = 0.0
  /// When each handoff redial of this call went out, kept across the redials' own starts. A redial needs a network
  /// change since it began (#1417), and at most `handoffRedialsPerMinute` go in any sixty seconds, so a network that
  /// cannot carry a call is not dialled in a loop (stories 324, 1075, 1076).
  private var handoffRedialTimes: [Double] = []
  /// The session's own redial is calling `start`; a start from anywhere else is a new call (Fable on #440).
  private var redialStart = false
  private var micBuffers = 0
  private var nextRowId = 1
  private var igorFinal = ""
  private var igorPartial = ""
  private var igorRowId: Int?
  /// #467: a sentence was sent and the recognizer has heard no new speech since. Its finals in this window are its
  /// own late account of the sentence already sent, whatever their words (its spelling is not the vendor's, and a
  /// split final is only part of it). New speech always starts with a partial, which closes the window.
  private var restateWindow = false
  private var larryRowId: Int?
  private var toolRowId: Int?
  private var probeToken = 0
  private var probeSent = false
  private var probeTimer: CallTimer?
  var socketOpen = false
  var callSocket: BridgeSocket? { reconnect == nil ? socket : nil }
  /// Story 1073: the route the bridge was last told of (the start frame's, then each `route` frame's).
  private var sentRoute: CallRoute?
  /// Story 1808: the devices the bridge was last told.
  var sentDevices: CallDeviceList?
  private final class LocationWrite {
    var writtenFix: CallLocation?
  }
  /// The last fix the app gave; rides the start frame, and a `location` frame when it changes (#107).
  private var location: CallLocation?
  private var sentLocation: CallLocation?
  private var pendingLocationWrite: LocationWrite?
  /// Bead context-grabber-3zmt: a location write failed and no write has succeeded since; logged once per spell.
  private var locationWriteFailing = false
  /// Story 217: today so far, set just before a call starts.
  private var today: CallToday?

  public init(deps: CallSessionDeps, url: String) {
    self.deps = deps
    self.url = url
    deps.audio.onHealth = { [weak self] problem in self?.onAudioHealth(problem) }
    deps.audio.onMicReopened = { [weak self] why in self?.onMicReopened(why: why) }
    unheardWatch = CallUnheardWatch(
      scheduler: deps.scheduler, log: { [weak self] type, fields in self?.log(type, fields) },
      mark: { [weak self] id in self?.markUnheard(id) })
  }

  // MARK: - controls

  /// No-op while a call is connecting or live: whatever asked for a call joins the one that is up. The voice only
  /// reaches the frame on a backend whose voice is an ElevenLabs one; the speech-to-text only on Direct (#556).
  public func start(_ backend: CallBackend, voice: CallVoice = .default, stt: CallSTT = .default) {
    start(backend, voice: voice, stt: stt, afterRefusal: false)
  }

  private func start(
    _ backend: CallBackend, voice: CallVoice, stt: CallSTT, afterRefusal: Bool, audioKept: Bool = false
  ) {
    if snapshot.isActive {
      log("call_ignored", ["action": "start", "backend": backend.rawValue, "state": snapshot.state.rawValue])
      return
    }
    let redial = redialStart
    if !redial { handoffRedialTimes = [] }  // a call Igor placed may redial on its first handoff
    redialStart = false
    resetForCall(backend: backend, voice: voice, stt: stt, redial: redial)
    freshAfterRefusal = afterRefusal
    audioKeptAfterRefusal = afterRefusal && audioKept
    let fields = deps.callSettings().fields(for: backend, voice: voice)
    let sttField = stt.frameField(for: backend)
    log(
      "call_start",
      [
        "backend": backend.rawValue, "voice": voice.rawValue, "voice_id": fields.voice, "model": fields.model,
        "build": deps.build, "bridge": url, "model_source": fields.source, "stt": sttField,
        "callkit": deps.callKit() ? "on" : "off",  // story 1830
      ])
    emit()
    guard snapshot.state == .connecting else { return }
    if afterRefusal, snapshot.held || audioKeptAfterRefusal {
      connect(backend: backend, frame: (fields.voice, fields.model, sttField))
      return
    }
    prepareAudio { call in
      call.connect(backend: backend, frame: (fields.voice, fields.model, sttField))
    }
  }

  private func prepareAudio(_ ready: @escaping (CallSession) -> Void) {
    let call = generation
    deps.audio.prepare { [weak self] error in
      guard let self, call == self.generation, self.snapshot.isActive else { return }
      if let error {
        self.log("call_prepare", ["ok": false, "message": describe(error)])
        self.finish("microphone unavailable: \(describe(error))", badly: true)
        return
      }
      self.log("call_prepare", ["ok": true])
      self.audioPrepared = true
      ready(self)
    }
  }

  private func connect(backend: CallBackend, frame fields: (voice: String, model: String, stt: String)) {
    let socket: BridgeSocket
    do {
      socket = try deps.connect(url)
    } catch {
      log("call_socket", ["action": "connect", "ok": false, "message": describe(error)])
      let unreachable = [.cannotFindHost, .cannotConnectToHost].contains((error as? URLError)?.code)
      finish(
        unreachable ? CallProtocol.cockpitUnreachable : "\(CallProtocol.connectionLost): \(describe(error))",
        badly: true)
      return
    }
    self.socket = socket
    socket.onOpen = { [weak self] in
      guard let self else { return }
      self.socketOpen = true
      self.log("call_socket", ["action": "open", "ok": true])
      // Story 217: today so far rides a Direct call's start, never a voice model's.
      let today = backend == .direct ? self.today : nil
      var logged: [String: Any] = [:]
      if let location = self.location { logged["location"] = location.description }
      if let today { logged["today"] = today.description }
      let meta = self.deps.meta()
      self.sentRoute = meta?.route
      self.sentLocation = self.location
      if let meta { logged["route"] = meta.route.description }
      self.send(
        CallProtocol.startFrame(
          backend: backend, build: self.deps.build, voice: fields.voice, model: fields.model, location: self.location,
          today: today, stt: fields.stt, meta: meta),
        frame: "start", logged)
      if let devices = self.deps.devices() { self.devicesChanged(devices, reason: "start") }  // story 1808
    }
    socket.onText = { [weak self] text in self?.onText(text) }
    socket.onBinary = { [weak self] data in self?.onBinary(data) }
    socket.onClose = { [weak self] why in self?.onSocketGone(why) }
  }

  /// Hang up. The bridge is told first — the dump, `stt_stop` (flushes Deepgram's tail), then `stop`.
  public func stop() { stop(reason: CallProtocol.stopped) }

  /// A hang-up with its reason: Igor's own (`stopped`), or a hold gone on too long (story 1819).
  private func stop(reason: String) {
    guard snapshot.isActive else { return }
    log("call_hangup", reason == CallProtocol.stopped ? [:] : ["reason": reason])
    if socket != nil {
      sendDiagnostics(why: "hang up")
      send(CallProtocol.sttStopFrame(), frame: "stt_stop")
      send(CallProtocol.stopFrame(), frame: "stop")
    }
    finish(reason, badly: false)
  }

  /// Restart (#93): hang up and dial again on the same backend in the same voice, one tap. The ended call's
  /// dump goes to the bridge and stays in the log.
  public func restart() {
    guard snapshot.isActive, let backend = snapshot.backend else { return }
    let voice = snapshot.voice
    let stt = snapshot.stt
    log("call_restart", [:])
    stop()
    start(backend, voice: voice, stt: stt)
  }

  /// Where Igor is (#107). A fix offered before the first socket opens can ride the start frame. During reconnect
  /// it waits for the bridge to accept the conversation, even if the retry socket has opened. `clearLocation` forgets it.
  public func setLocation(_ location: CallLocation) {
    self.location = location
    guard snapshot.isActive, socketOpen, callSocket != nil else { return }
    sentLocation = nil
    let write = LocationWrite()
    pendingLocationWrite = write
    let call = generation
    send(
      CallProtocol.locationFrame(location), frame: "location", ["location": location.description]
    ) { [weak self, weak write] error in
      guard let self, call == self.generation else { return }
      if let error {
        // Bead context-grabber-3zmt: the phone's log shows a failed write, once per spell, never the coordinates.
        self.noteLocationWriteFailed(error)
      } else {
        self.locationWriteFailing = false
      }
      guard let write, self.pendingLocationWrite === write else { return }
      if error == nil {
        write.writtenFix = location
      } else {
        self.pendingLocationWrite = nil
      }
    }
  }

  private func noteLocationWriteFailed(_ error: Error) {
    guard !locationWriteFailing else { return }
    locationWriteFailing = true
    log("error", ["where": "call_location_write", "message": describe(error)])
  }

  /// Story 1073: iOS changed the audio route. Once the socket is open, while connecting or live, a microphone or
  /// outputs different from the last ones the bridge was told go as a `route` frame; the same devices send nothing.
  public func routeChanged(_ route: CallRoute, audio: CallAudioState?, reason: String) {
    if snapshot.state == .live { openMicLevel(why: "route: \(reason)") }
    guard snapshot.isActive, socketOpen, callSocket != nil, route != sentRoute else { return }
    sentRoute = route
    send(
      CallProtocol.routeFrame(route, audio: audio, reason: reason, at: isoString(deps.scheduler.now)), frame: "route",
      ["reason": reason, "route": route.description])
  }

  /// Story 1073: the network under the call changed (not its first reading); once the socket is open, the bridge is
  /// told what it is now.
  public func networkPathChanged(_ path: CallNetworkPath) {
    guard snapshot.isActive, socketOpen else { return }
    send(
      CallProtocol.networkFrame(path, at: isoString(deps.scheduler.now)), frame: "network",
      ["interfaces": path.fields["interfaces"] ?? "none"])
  }

  /// #440: the phone's network changed under the call (not its first reading).
  public func networkChanged() {
    guard snapshot.isActive else { return }
    networkChangedAt = deps.scheduler.now
  }

  /// Forgets the last fix, so a new call carries only a fix given for it.
  public func clearLocation() { location = nil }

  /// Story 217: what the day has held, for the next start frame (a Direct call's only); nil sends none.
  public func setToday(_ today: CallToday?) { self.today = today }

  /// Story 1816: the iPhone put this call on hold for a phone call (or took it off). On hold nothing Igor says is sent
  /// and Larry's audio stops; the bridge is told the mic is off, and on coming back how Igor left it.
  /// Story 1819 (Larry for Igor, 2026-12-04): a hold longer than this ends the call: the vendor bills while it's held,
  /// and a phone call that long means Igor has moved on. The bridge pauses its idle clock while the mic is muted, so
  /// nothing ends it sooner.
  public static let holdCapMs = 15 * 60_000.0

  public func setOnHold(_ held: Bool) {
    guard snapshot.isActive, snapshot.onHold != held else { return }
    if !held, holdExpired() { return }  // the hold outlasted its 15 minutes: the call ends instead of coming back
    log("call_hold", ["action": held ? "on_hold" : "back", "muted": snapshot.muted])
    update { $0.onHold = held }
    if held {
      if holdStartedAt == nil { holdStartedAt = deps.scheduler.elapsed }
      deps.audio.flush()
      // Nothing the phone call does to the mic is a broken mic: the mic's watches wait for the hold to lift.
      firstFrameTimer?.cancel()
      firstFrameTimer = nil
      probeTimer?.cancel()
      probeTimer = nil
      armHoldCap()
    } else {
      holdCap?.cancel()
      holdCap = nil
      holdStartedAt = nil
      if micWaitsForHold, snapshot.state == .live {
        micWaitsForHold = false
        if deps.audio.stats() == nil { deps.audio.openPlayback(outRate: outRate) }
        openMic()
      }
    }
    if snapshot.state == .live, reconnect == nil {
      sendMic()
    }
  }

  /// The mic as the bridge should know it: muted by Igor or on hold, and whether it's a hold (stories 1816, 1819).
  private func sendMic() {
    send(
      CallProtocol.micFrame(muted: bridgeMuted, hold: snapshot.onHold), frame: "mic",
      ["muted": bridgeMuted, "hold": snapshot.onHold])
  }

  /// Story 1819: the cap's timer, for what's left of the 15 minutes from when the hold began.
  private func armHoldCap() {
    holdCap?.cancel()
    guard let since = holdStartedAt else { return }
    let left = max(0, Self.holdCapMs - (deps.scheduler.elapsed - since))
    let call = generation
    holdCap = deps.scheduler.after(left) { [weak self] in
      guard let self, call == self.generation, self.snapshot.onHold else { return }
      _ = self.holdExpired()
    }
  }

  /// Story 1819: past 15 minutes on hold, the call ends "on hold 15 min". Checked by the cap's timer, when the hold
  /// lifts and when the app comes forward: a suspended app ends the call only when it next runs.
  @discardableResult
  public func holdExpired() -> Bool {
    guard snapshot.isActive, snapshot.onHold, let since = holdStartedAt,
      deps.scheduler.elapsed - since >= Self.holdCapMs
    else { return false }
    log("call_hold", ["action": "capped", "minutes": Int(Self.holdCapMs / 60_000)])
    stop(reason: CallProtocol.heldTooLong)
    return true
  }

  public func setMuted(_ muted: Bool) {
    guard snapshot.muted != muted else { return }
    log("call_mic", ["action": muted ? "muted" : "unmuted"])
    update { $0.muted = muted }
    // On hold the bridge stays muted whatever Igor's own mute says (story 1816).
    if snapshot.state == .live, reconnect == nil {
      sendMic()
    }
  }

  // MARK: - socket

  private func noteSocketReceive() {
    lastRxAt = deps.scheduler.now
    if let fix = pendingLocationWrite?.writtenFix {
      sentLocation = fix
      pendingLocationWrite = nil
    }
  }

  private func onText(_ text: String) {
    noteSocketReceive()
    guard snapshot.isActive, let message = CallProtocol.parse(text) else { return }
    if reconnect != nil {
      guard resumeWithinGrace(), socketOpen else { return }
    }
    onMessage(message)
  }

  private func onBinary(_ data: Data) {
    noteSocketReceive()
    guard snapshot.state == .live, reconnect == nil, !snapshot.onHold else { return }
    deps.audio.play(data)
    framesReceived += 1
    bytesReceived += data.count
    lastAudioAt = deps.scheduler.now
    if data.count >= 2 { awaitingResumedAudio = false }
    if framesReceived == 1 {
      log("call_rx", ["action": "first_audio", "bytes": data.count])
    }
    setProblems { $0.audioNotArriving = false }
  }

  private func onSocketGone(_ why: String) {
    guard snapshot.isActive else { return }
    let now = deps.scheduler.now
    func since(_ at: Double) -> Double { at > 0 ? (now - at).rounded() : -1 }
    log(
      "call_socket",
      [
        "action": "lost", "message": why, "since_rx_ms": since(lastRxAt), "since_tx_ms": since(lastTxAt),
        "live_ms": since(snapshot.startedAt ?? 0),
      ])
    if reconnect != nil {
      log("call_resume", ["action": "try_lost", "message": why])
      detachSocket()
      return
    }
    if snapshot.state == .live, resumable != nil {
      beginReconnect(why)
      return
    }
    if why.hasPrefix(CallProtocol.bridgeRedirectRefused) {
      finish(why, badly: true)
      return
    }
    // #440, #575: the phone moving the call between cellular and Wi-Fi takes the socket with it (0.2 s after the
    // path moved, 2026-10-29). Lost that soon after a change, the call dials again on its own. #1417: a change since
    // the last redial began (each start forgets older ones) may redial again, up to three times a minute.
    handoffRedialTimes.removeAll { now - $0 >= Self.handoffRedialMinuteMs }
    if handoffRedialTimes.count < Self.handoffRedialsPerMinute, networkChangedAt > 0,
      now - networkChangedAt <= Self.handoffWindowMs, let backend = snapshot.backend
    {
      handoffRedialTimes.append(now)
      let voice = snapshot.voice
      let stt = snapshot.stt
      log(
        "call_heal",
        [
          "action": "redial", "why": "connection lost after a network change",
          "since_change_ms": since(networkChangedAt), "handoff_redials": handoffRedialTimes.count,
        ])
      // Bead context-grabber-a67i: a refusal's fresh call still dialing stays one: the redial keeps the refusal (the
      // back tone and *Reconnected as a new call* at ready), a waiting mic's hold and the kept audio, until ready.
      let refused = freshAfterRefusal
      let kept = audioKeptAfterRefusal
      if refused {
        log("call_resume", ["action": "fresh_redial", "held": snapshot.held, "audio_kept": kept])
      }
      finish(
        CallProtocol.connectionLost, badly: true, redialing: true, keepHold: refused && snapshot.held, keepAudio: kept)
      redialStart = true
      start(backend, voice: voice, stt: stt, afterRefusal: refused, audioKept: kept)
      return
    }
    // #784: never live, and the Cockpit was never reached: say so, rather than a call that dropped.
    let unreached = snapshot.startedAt == nil && CallProtocol.neverReached(why)
    finish(unreached ? CallProtocol.cockpitUnreachable : CallProtocol.connectionLost, badly: true)
  }

  func send(
    _ text: String, frame: String, _ fields: [String: Any] = [:], completion: ((Error?) -> Void)? = nil
  ) {
    guard let socket = frame == "resume" ? socket : callSocket else { return }
    socket.send(text: text, completion: completion)
    lastTxAt = deps.scheduler.now
    log("call_sent", fields.merging(["frame": frame]) { _, new in new })
  }

  /// The dump to the bridge, over the call's own socket, before anything closes (#92).
  private func sendDiagnostics(why: String) {
    guard callSocket != nil, let text = deps.diagnostics?() else { return }
    send(
      CallProtocol.diagnosticsFrame(build: deps.build, text: text), frame: "diagnostics",
      [
        "why": why, "bytes": text.utf8.count,
      ])
  }

  // MARK: - messages

  private func onMessage(_ m: BridgeMessage) {
    switch m {
    case .ready(let outRate, let backend, let session, let token, let resumed, let lastReplyComplete, let transport):
      if reconnect != nil {
        guard resumed, session == resumable?.session, transport == "websocket" else { return }
        onResumed(session: session, token: token, lastReplyComplete: lastReplyComplete)
        return
      }
      guard snapshot.state == .connecting, !resumed else { return }
      if let token, !session.isEmpty { resumable = (session, token) }
      onReady(outRate: outRate, backend: backend, session: session)
    case .resumeFailed:
      if reconnect != nil { refuseResume() }
    case _ where reconnect != nil:
      return
    case .micAck(let token):
      // Only the probe that is waiting: a late ack for an earlier probe must not vouch for a re-armed mic.
      log("call_ack", ["token": token, "stale": token != probeToken])
      if token == probeToken { clearProbe() }
    case .transcript(let who, let text, let source):
      if who == "igor" {
        // The agent has his words (#467, #897): the vendor's transcript replaces the recognizer's, and the
        // sentence leaves the live line now, marked heard, rather than when Larry answers.
        if source != "typed", !text.isEmpty {
          // Story 1837: one step for the wait's clock, so the sent sentence ends heard, not respoken.
          heldForUnheard {
            let next = wordsAfter(sent: text)
            setIgor(final: text, partial: "")
            promoteIgor(heard: true)
            // #532: the next sentence's words stay live, and its final is new speech, not a restatement.
            if let next {
              restateWindow = false
              setIgor(final: "", partial: next)
            }
          }
        }
      } else if who == "larry" {
        // Larry answering means the vendor decided Igor's turn was over.
        if cutOffPending && CallWatchdog.repeatsCutOff(text, cutOff: lastLarryRow) {
          log("call_bridge", ["kind": "cut_off_resend", "chars": text.count])
        } else if !awaitingResumedAudio {
          lastTextAt = deps.scheduler.now
        }
        cutOffPending = false
        // #532: a half-said sentence keeps building; a correction line arrives mid-word.
        if igorPartial.isEmpty { promoteIgor() }
        clearHeard()
        appendLarry(text)
      }
    case .sttPartial(let text):
      restateWindow = false
      setIgor(final: igorFinal, partial: text)
    case .sttFinal(let text, let speechFinal):
      if restateWindow {
        // The recognizer's own final for a sentence the bridge already sent: never show it twice.
        log("call_caption_restated", ["text": text])
      } else {
        setIgor(final: joinWords(igorFinal, text), partial: "")
        if speechFinal { markLiveSent(why: "speech_final") }
      }
    case .sttUtteranceEnd:
      if !restateWindow { markLiveSent(why: "utterance_end") }
    case .interrupted:
      log("call_bridge", ["kind": "interrupted"])
      cutOffPending = true
      deps.audio.flush()
      closeLarryRow()
    case .turnEnd:
      closeLarryRow()
      promoteIgor()
      clearHeard()
    case .toolCall(let question):
      if igorPartial.isEmpty { promoteIgor() }
      closeLarryRow()
      log("call_bridge", ["kind": "tool_call", "question": question])
      toolRowId = addRow(.tool, question.isEmpty ? "asking Larry …" : "asking Larry: \(question) …")
    case .consultProgress(_, let text):
      if !text.isEmpty { setTool(text) }
    case .toolResult(let ok, let answer):
      log("call_bridge", ["kind": "tool_result", "ok": ok, "answer": answer])
      setTool(ok ? (answer.isEmpty ? "answered" : answer) : "no answer")
      toolRowId = nil
    case .setInput(let id, let requestId):  // #1699, story 1822
      log("call_bridge", ["kind": "set_input", "id": id ?? "automatic", "request_id": requestId ?? ""])
      onSetInput?(id, requestId)
    case .callThread(let key):
      log("call_bridge", ["kind": "call_thread", "thread": key])
      if !key.isEmpty { update { $0.thread = key } }
    case .injected(let text):
      closeLarryRow()
      log("call_bridge", ["kind": "injected", "text": text])
      _ = addRow(.note, "added context: \(text)")
    case .warning(let message):
      log("call_bridge", ["kind": "warning", "message": message])
      closeLarryRow()
      _ = addRow(.note, "warning: \(message)")
    case .error(let message):
      log("call_bridge", ["kind": "error", "message": message])
      setProblems { $0.bridge = message }
    case .vendorClosed(let kind, let message):
      log("call_bridge", ["kind": "vendor_closed", "vendor_kind": kind, "message": message])
      finish(message.isEmpty ? (kind == "quota" ? "vendor quota exhausted" : "vendor hung up") : message, badly: true)
    case .closed(let reason):
      log("call_bridge", ["kind": "closed", "reason": reason])
      finish(reason, badly: false)
    }
  }

  private func onReady(outRate: Double, backend: String, session: String) {
    let afterRefusal = freshAfterRefusal
    freshAfterRefusal = false
    // The kept tap was delivering all along: only what it captures from here belongs to the fresh conversation.
    if audioKeptAfterRefusal { micCaptureAfter = deps.audio.micCaptureTime }
    audioKeptAfterRefusal = false
    log("call_ready", ["out_rate": outRate, "backend": backend, "session": session])
    self.outRate = outRate
    update {
      $0.state = .live
      $0.startedAt = deps.scheduler.now
    }
    if !snapshot.held, !snapshot.onHold { deps.audio.openPlayback(outRate: outRate) }
    scheduleStats()
    send(CallProtocol.sttStartFrame(), frame: "stt_start")
    // A hold answered before Larry did is told at once, so the bridge's idle clock waits (story 1816). A mute carried
    // from the last call is not announced, as before: the phone simply sends nothing.
    if snapshot.onHold { sendMic() }
    if snapshot.onHold {
      // Story 1816: answered a phone call before Larry did: the mic opens when the hold lifts.
      micWaitsForHold = true
    } else if snapshot.held {
      if !CallHold.holds(appState: deps.appState()) { appBecameActive() }
    } else {
      openMic()
    }
    if afterRefusal, snapshot.state == .live {
      if !snapshot.onHold { deps.audio.playCue(.back) }
      addResumeNote("Reconnected as a new call")
    }
  }

  /// The call's mic, from `ready` and from a hold the app came forward for.
  private func openMic() {
    let call = generation
    // the samples handler and the failure handler, kept apart.
    // swift-format-ignore: OnlyOneTrailingClosureArgument
    deps.audio.startMic({ [weak self] samples, rate, capturedAt in
      guard let self, call == self.generation else { return }
      self.onMicBuffer(samples, rate, capturedAt: capturedAt)
    }) { [weak self] error in
      guard let self, call == self.generation, self.snapshot.state == .live else { return }
      if let error {
        // #582, story 829: refused with the app not in front is iOS's rule, not a broken mic: wait for the app.
        let appState = self.deps.appState()
        if CallHold.holds(appState: appState) {
          if self.snapshot.onHold {
            self.micWaitsForHold = true  // story 1816: the phone call has the mic; it opens when the hold lifts
            return
          }
          self.hold(appState: appState, message: describe(error))
          return
        }
        // The call goes on — Larry may still be heard — but say so. #441, story 208: a mic that failed to open is
        // one that never delivers, so the same reset-then-redial watch runs from here.
        self.log("call_mic", ["action": "open", "ok": false, "message": describe(error)])
        self.setProblems { $0.micOpenFailed = "microphone failed: \(describe(error))" }
        self.armFirstFrameWatch()
        return
      }
      self.log("call_mic", ["action": "open", "ok": true])
      self.armFirstFrameWatch()
    }
  }

  /// Every five seconds while live (#106): what came down the socket against what the speaker rendered, and what
  /// went up. And Tony's words arriving as text with no audio behind them is the bridge, not the phone.
  private func scheduleStats() {
    statsTimer?.cancel()
    statsTimer = deps.scheduler.after(Self.statsEveryMs) { [weak self] in
      guard let self, self.snapshot.state == .live else { return }
      let stats = self.deps.audio.stats()
      var fields: [String: Any] = [
        "rx_kb": (Double(self.bytesReceived) / 1024).rounded(), "rx_frames": self.framesReceived,
        "mic_frames": self.framesSent, "played_s": stats?.playedS ?? 0, "scheduled_s": stats?.scheduledS ?? 0,
        "pending_s": stats?.pendingS ?? 0, "clock_running": stats?.clockRunning ?? false,
        "playback": PlaybackStats.describe(stats), "odd_frames": stats?.oddFrames ?? 0,
        "underruns": stats?.underruns ?? 0,
      ]
      fields.merge(self.micSound.closeWindow().fields) { kept, _ in kept }
      self.log("call_stats", fields)
      let absent = CallWatchdog.audioAbsent(
        now: self.deps.scheduler.now, lastTextAt: self.lastTextAt, lastAudioAt: self.lastAudioAt)
      self.setProblems { $0.audioNotArriving = absent }
      self.scheduleStats()
    }
  }

  private func armFirstFrameWatch() {
    guard snapshot.state == .live, reconnect == nil, !snapshot.onHold, micBuffers == 0 else { return }
    firstFrameTimer?.cancel()
    micOpenedAt = deps.scheduler.now
    firstFrameDeadline = deps.audio.micStartupDeadline()
    watchReopens = 0
    scheduleFirstFrameWatch()
  }

  /// #433, story 334: a mic the audio reopened before its first buffer gets its window again from the reopen, never
  /// shorter than the one already granted. After the first buffer, or with no watch running, nothing changes.
  private func onMicReopened(why: String) {
    if snapshot.state == .live { openMicLevel(why: "rebuild: \(why)") }
    guard snapshot.state == .live, reconnect == nil, micBuffers == 0, let timer = firstFrameTimer else { return }
    guard watchReopens < Self.reopensPerWatch else {
      log("call_mic", ["action": "reopen_kept", "reopened": why, "restarts": watchReopens])
      return
    }
    watchReopens += 1
    timer.cancel()
    micOpenedAt = deps.scheduler.now
    firstFrameDeadline = firstFrameDeadline.extended(by: deps.audio.micStartupDeadline())
    scheduleFirstFrameWatch(reopened: why)
  }

  // #423, story 204: recheck before each reset/redial; the route may have begun settling meanwhile.
  private func scheduleFirstFrameWatch(reopened: String? = nil) {
    var fields: [String: Any] = [
      "action": "first_frame_watch", "deadline_s": firstFrameDeadline.ms / 1000, "why": firstFrameDeadline.why,
    ]
    if let reopened { fields["reopened"] = reopened }
    log("call_mic", fields)
    let remaining = max(0, micOpenedAt + firstFrameDeadline.ms - deps.scheduler.now)
    firstFrameTimer = deps.scheduler.after(remaining) { [weak self] in self?.onNoFirstFrame() }
  }

  private func onNoFirstFrame() {
    firstFrameTimer = nil
    guard snapshot.state == .live, reconnect == nil, !snapshot.onHold, micBuffers == 0 else { return }
    let current = firstFrameDeadline.extended(by: deps.audio.micStartupDeadline())
    if current.ms > firstFrameDeadline.ms {
      firstFrameDeadline = current
      if deps.scheduler.now < micOpenedAt + current.ms {
        scheduleFirstFrameWatch()
        return
      }
    }
    // #582: with the app not in front the reset and the redial would be refused too.
    let appState = deps.appState()
    if CallHold.holds(appState: appState) {
      hold(appState: appState, message: "no mic buffer within \(firstFrameDeadline.ms / 1000) s of the mic opening")
      return
    }
    if !micRestarted {
      micRestarted = true
      log(
        "call_heal",
        [
          "action": "reset_audio", "why": "no mic buffer within \(firstFrameDeadline.ms / 1000) s of the mic opening",
          "deadline_s": firstFrameDeadline.ms / 1000, "deadline_why": firstFrameDeadline.why,
        ])
      let call = generation
      deps.audio.restartMic { [weak self] error in
        guard let self, call == self.generation else { return }
        if let error {
          // #441: a failed reset goes on to the redial; it used to end the ladder here.
          self.log("call_heal", ["action": "reset_audio", "ok": false, "message": describe(error)])
        }
        self.armFirstFrameWatch()
      }
      return
    }
    if !redialed, let backend = snapshot.backend {
      redialed = true
      let voice = snapshot.voice
      let stt = snapshot.stt
      log(
        "call_heal",
        [
          "action": "redial", "why": "still no mic buffer after the reset", "deadline_s": firstFrameDeadline.ms / 1000,
          "deadline_why": firstFrameDeadline.why,
        ])
      sendDiagnostics(why: "redial")
      stop()
      redialStart = true
      start(backend, voice: voice, stt: stt)
      return
    }
    log("call_heal", ["action": "give_up", "why": "still no mic buffer after the redial"])
    setProblems { $0.micSilent = true }
  }

  private func onMicBuffer(_ samples: [Float], _ sampleRate: Double, capturedAt: UInt64?) {
    guard snapshot.state == .live, let socket = callSocket else { return }
    if let micCaptureAfter, let capturedAt {
      guard capturedAt > micCaptureAfter else { return }
      self.micCaptureAfter = nil
    }
    micBuffers += 1
    if micBuffers == 1 {
      firstFrameTimer?.cancel()
      firstFrameTimer = nil
      redialed = false  // this burst delivered; the next dead call may redial again
      setProblems { $0.micOpenFailed = nil }
    }
    if let since = snapshot.heldSince {
      endHold()
      log("call_resumed", ["held_ms": (deps.scheduler.now - since).rounded(), "why": "mic_delivered"])
    }
    // Heard even while muted: "is my mic working" and "am I muted" are different questions.
    onLevel?(PCM.micLevel(samples))
    micSound.add(samples, sampleRate: sampleRate)  // muted too: the floor is still worth knowing
    if micBuffers == 1 { openMicLevel(why: "start") }
    logMicLevel(micLevel.add(samples, at: deps.scheduler.elapsed))  // muted too (story 1823)
    let restartWasSpent = micRestarted
    watchForZeros(samples)
    // This buffer is the old graph's: the one that made the zero watch restart the mic sends no probe.
    let restartedNow = !restartWasSpent && micRestarted
    if snapshot.muted || snapshot.onHold { return }
    socket.send(data: PCM.encodeMicFrame(samples, sampleRate: sampleRate))
    lastTxAt = deps.scheduler.now
    framesSent += 1
    if framesSent == 1 {
      log("call_mic", ["action": "first_frame", "samples": samples.count, "rate": sampleRate])
    }
    if !probeSent, !restartedNow {
      probeSent = true
      probeToken += 1
      send(CallProtocol.micProbeFrame(token: probeToken), frame: "mic_probe", ["token": probeToken])
      probeTimer = deps.scheduler.after(Self.micAckMs) { [weak self] in self?.onProbeMissed() }
    }
  }

  /// What came down and what the speaker has of it, for a heal line: rx frames, then scheduled, played and pending.
  private func playbackFields() -> [String: Any] {
    let stats = deps.audio.stats()
    return [
      "rx_frames": framesReceived, "scheduled_s": stats?.scheduledS ?? 0, "played_s": stats?.playedS ?? 0,
      "pending_s": stats?.pendingS ?? 0,
    ]
  }

  private func openMicLevel(why: String) {
    logMicLevel(micLevel.open(why: why, at: deps.scheduler.elapsed))
  }

  private func logMicLevel(_ lines: [[String: Any]]) {
    guard !lines.isEmpty else { return }
    // Story 1823: whether Larry was being heard, and what could gate the mic, beside each second's level.
    var context = deps.audio.micGate()
    if let stats = deps.audio.stats() { context["larry_playing"] = stats.scheduledS - stats.playedS > 0.05 }
    context["muted"] = snapshot.muted
    for line in lines { log("call_mic", line.merging(context) { mine, _ in mine }) }
  }

  /// The first call after launch used to send exact silence for its whole length (#88). A first second that is
  /// zero to the sample re-arms the mic once; zeros after that are said.
  private func watchForZeros(_ samples: [Float]) {
    guard PCM.isExactSilence(samples) else {
      if zeroRun >= Self.zeroBuffersBeforeRearm || awaitingSoundAfterRearm {
        log("call_mic", ["action": "audio_back", "buffers": micBuffers])
      }
      awaitingSoundAfterRearm = false
      micHeard = true
      rearmHeld = false
      zeroRun = 0
      setProblems {
        $0.micSilent = false
        $0.micRestartFailed = nil
      }
      return
    }
    zeroRun += 1
    guard zeroRun >= Self.zeroBuffersBeforeRearm else { return }
    // #577: the car's Bluetooth mic gives runs of exact zeros while it plays Larry, and the restart neither stopped
    // them nor spared his reply. A mic that was live waits for his queued words to play, before the reset and before
    // the silence report; first-call zeros (#88), a mic never heard, do not.
    if micHeard, let stats = deps.audio.stats(), stats.clockRunning,
      stats.scheduledS - stats.playedS > Self.rearmHoldQueuedS
    {
      if !rearmHeld {
        rearmHeld = true
        log(
          "call_mic",
          [
            "action": micRestarted ? "silence_held" : "rearm_held", "why": "Larry's audio is still queued",
            "buffers": micBuffers,
          ].merging(playbackFields()) { mine, _ in mine })
      }
      return
    }
    rearmHeld = false
    if !micRestarted {
      micRestarted = true
      zeroRun = 0
      log(
        "call_heal",
        [
          "action": "rearm_mic", "why": "\(Self.zeroBuffersBeforeRearm) buffers of exact zeros", "buffers": micBuffers,
          "heard_before": micHeard,
        ].merging(playbackFields()) { mine, _ in mine })
      restartProbe()
      let call = generation
      deps.audio.restartMic { [weak self] error in
        // Codex on #365: a hang-up keeps the generation, so a rebuild that finishes after it is not this call's.
        guard let self, call == self.generation, self.snapshot.state == .live else { return }
        self.probeSent = false  // the rebuilt graph's next buffer asks the bridge about it
        // #364: the queue again once the engine is back, so what the restart dropped is the difference.
        guard let error else {
          // Codex on #365: armed once the rebuilt graph is up, so a buffer the old tap had queued cannot claim it.
          self.awaitingSoundAfterRearm = true
          self.openMicLevel(why: "rearm")
          self.log(
            "call_heal", ["action": "rearm_mic", "ok": true].merging(self.playbackFields()) { mine, _ in mine })
          return
        }
        self.log("call_heal", ["action": "rearm_mic", "ok": false, "message": describe(error)])
        self.setProblems { $0.micRestartFailed = "microphone failed: \(describe(error))" }
      }
      return
    }
    // Story 1829: what Igor's Mute, then Unmute did on 159b, before the silence is said; never over his own mute.
    switch CallReopenRules.lift(
      restartSpent: micRestarted, alreadyTried: unmuteTried, muted: snapshot.muted, onHold: snapshot.onHold,
      muteRequestAgeMs: deps.muteRequestAgeMs())
    {
    case .lift:
      unmuteTried = true
      liftMicMutes()
      return
    case .wait:
      // Bead context-grabber-xb4i: the next zero buffer looks again, once Igor's Mute has landed.
      if !liftWaitLogged {
        liftWaitLogged = true
        log("call_heal", ["action": "unmute_wait", "why": "a Mute is on its way to the iPhone"])
      }
      return
    case .no: break
    }
    if unmutePending { return }
    guard CallReopenRules.saysSilence(msSinceLift: liftedAt.map { deps.scheduler.elapsed - $0 }) else { return }
    reportMicSilent()
  }

  private func reportMicSilent() {
    guard !snapshot.problems.micSilent else { return }
    log("call_mic", ["action": "zeros", "why": "still exact zeros after the call's one restart"])
    setProblems { $0.micSilent = true }
  }

  /// Story 1829 (#1698): lifts the mutes iOS, the echo canceller or the iPhone's call may hold on a mic still exact
  /// zeros after the reset. Not a reset: Larry's audio plays on, and the call's one reset stays spent.
  private func liftMicMutes() {
    unmutePending = true
    let call = generation
    let callKit = deps.callKit()
    deps.audio.liftMicMutes(callKit: callKit, muted: snapshot.muted) { [weak self] lifted, before, after in
      guard let self, call == self.generation, self.snapshot.state == .live else { return }
      self.unmutePending = false
      var lifted = lifted
      // Igor muted while the audio read the mutes, or his Mute is on its way to the iPhone: his mute wins.
      if !CallReopenRules.asksCallKit(
        lifted, muted: self.snapshot.muted, muteRequestAgeMs: self.deps.muteRequestAgeMs())
      {
        lifted.callKit = false
      }
      if lifted.callKit { self.deps.requestCallKitUnmute() }
      var fields: [String: Any] = [
        "action": "unmute", "why": "still exact zeros after the call's one restart", "lifted": lifted.logValue,
        "callkit": callKit ? "on" : "off", "buffers": self.micBuffers,
      ]
      for (key, value) in before { fields["before_\(key)"] = value }
      for (key, value) in after { fields["after_\(key)"] = value }
      self.log("call_heal", fields)
      if let message = after["message"] as? String {
        self.log("error", ["where": "call_heal_unmute", "message": message])
      }
      // Sound came back while the audio was asked: nothing more to watch.
      guard self.zeroRun > 0 else { return }
      guard !lifted.isEmpty else { return self.reportMicSilent() }
      // Zeros past the lift's grace say the silence; sound says audio_back.
      self.liftedAt = self.deps.scheduler.elapsed
      self.zeroRun = 0
      self.awaitingSoundAfterRearm = true
      self.openMicLevel(why: "unmute")
    }
  }

  private func onProbeMissed() {
    probeTimer = nil
    guard snapshot.state == .live, reconnect == nil, !snapshot.onHold else { return }
    log(
      "call_heal",
      [
        "action": micRestarted ? "mic_not_reaching" : "rearm_mic", "why": "mic_ack missed", "token": probeToken,
        "mic_frames": framesSent, "buffers": micBuffers,
      ])
    if !micRestarted {
      // Once. Two silent capture graphs in a row is a fact, not a hiccup.
      micRestarted = true
      probeSent = false
      let call = generation
      deps.audio.restartMic { [weak self] error in
        // As the zero-run rearm (Codex on #365): a failure after the hang-up is not this call's problem.
        guard let self, call == self.generation, self.snapshot.state == .live else { return }
        guard let error else {
          self.log("call_heal", ["action": "rearm_mic", "ok": true])
          return
        }
        self.log("call_heal", ["action": "rearm_mic", "ok": false, "message": describe(error)])
        self.setProblems { $0.micRestartFailed = "microphone failed: \(describe(error))" }
      }
      return
    }
    sendDiagnostics(why: "mic_ack timeout")
    setProblems { $0.micNotReaching = true }
  }

  private func clearProbe() {
    probeTimer?.cancel()
    probeTimer = nil
    setProblems { $0.micNotReaching = false }
  }

  /// A mic restart: the waiting probe asked about the graph being torn down. It is dropped, and no new one goes until
  /// the restart finishes, so the next probe asks about the rebuilt graph, not a buffer the old tap had queued.
  private func restartProbe() {
    probeTimer?.cancel()
    probeTimer = nil
    probeSent = true
  }

  // MARK: - held for the app (#582, story 829)

  private func hold(appState: String, message: String) {
    firstFrameTimer?.cancel()
    firstFrameTimer = nil
    let now = deps.scheduler.now
    log("call_held", ["why": "background", "app_state": appState, "message": message])
    update { $0.heldSince = now }
    holdTimer?.cancel()
    holdTimer = deps.scheduler.after(CallHold.ceilingMs) { [weak self] in self?.onHoldCeiling() }
    if !holdNoticePosted {
      holdNoticePosted = true
      deps.holdNotice(.post)
    }
  }

  /// The app is in front: a held call starts its mic the way `ready` does, or ends if the ceiling passed meanwhile.
  public func appBecameActive() {
    if holdExpired() { return }
    // On a phone hold the mic waits for the hold to lift, not for the app.
    guard snapshot.state == .live, !snapshot.onHold, let since = snapshot.heldSince else { return }
    switch CallHold.comeback(heldAt: since, now: deps.scheduler.now) {
    case .timedOut:
      onHoldCeiling()
    case .startMic:
      endHold()
      log("call_resumed", ["held_ms": (deps.scheduler.now - since).rounded(), "why": "app_active"])
      if !audioPrepared {
        prepareAudio { call in
          call.deps.audio.openPlayback(outRate: call.outRate)
          call.openMic()
        }
      } else {
        if deps.audio.stats() == nil { deps.audio.openPlayback(outRate: outRate) }
        openMic()
      }
    }
  }

  /// Five minutes with no app: the call ends as a hang-up does, and nothing redials.
  private func onHoldCeiling() {
    guard snapshot.isActive, let since = snapshot.heldSince else { return }
    log("call_held_timeout", ["held_ms": (deps.scheduler.now - since).rounded()])
    if snapshot.state == .live, socket != nil {
      sendDiagnostics(why: "held timeout")
      send(CallProtocol.sttStopFrame(), frame: "stt_stop")
      send(CallProtocol.stopFrame(), frame: "stop")
    }
    finish(CallHold.timedOut, badly: false)
  }

  private func endHold() {
    holdTimer?.cancel()
    holdTimer = nil
    guard snapshot.held else { return }
    update { $0.heldSince = nil }
    deps.holdNotice(.remove)
  }

  // MARK: - the audio layer's verdict

  /// Its own slot: shown while it stands, and when it lifts the next problem still standing shows.
  private func onAudioHealth(_ problem: String?) {
    setProblems { $0.audio = problem }
  }

  /// Every problem writer goes through here and touches only its own slot; the line is recomputed, and logged
  /// when the worst standing problem changes.
  private func setProblems(_ change: (inout CallProblems) -> Void) {
    var next = snapshot.problems
    change(&next)
    guard next != snapshot.problems else { return }
    let line = next.line
    if line != snapshot.problem { log("call_problem", ["problem": line ?? ""]) }
    update { $0.problems = next }
  }

  // MARK: - captions

  func addRow(_ who: CaptionWho, _ text: String, pending: Bool = false) -> Int {
    let id = nextRowId
    nextRowId += 1
    update { $0.captions.append(CaptionRow(id: id, who: who, text: text, pending: pending)) }
    return id
  }

  private func setRow(_ id: Int, _ change: (inout CaptionRow) -> Void) {
    update { s in
      if let i = s.captions.firstIndex(where: { $0.id == id }) { change(&s.captions[i]) }
    }
  }

  private func row(_ id: Int?) -> CaptionRow? {
    guard let id else { return nil }
    return snapshot.captions.first { $0.id == id }
  }

  private func setIgor(final: String, partial: String) {
    igorFinal = final
    igorPartial = partial
    let text = joinWords(final, partial)
    if text.isEmpty {
      if let id = igorRowId {
        setRow(id) {
          $0.text = ""
          $0.sent = false
        }
      }
      return
    }
    if let id = igorRowId {
      setRow(id) {
        $0.text = text
        $0.pending = true
        // #897: new words, so the sentence isn't finished after all.
        $0.sent = false
      }
    } else {
      igorRowId = addRow(.igor, text, pending: true)
    }
  }

  /// The live words that belong to the sentence after `sent`: a recognizer final came before them, and the sent text
  /// doesn't already hold them from the start of one of its words. Nil otherwise, when they're the sent sentence.
  private func wordsAfter(sent: String) -> String? {
    guard !igorFinal.isEmpty, !igorPartial.isEmpty else { return nil }
    let words = { (s: String) in
      s.lowercased().unicodeScalars.split { !CharacterSet.alphanumerics.contains($0) }.map { String($0) }
    }
    let live = words(igorPartial).joined()
    let sentWords = words(sent)
    return sentWords.indices.contains { sentWords[$0...].joined().hasPrefix(live) } ? nil : igorPartial
  }

  /// #897: the recognizer heard him finish the live line's sentence, so all of it has left the phone. Logged once.
  private func markLiveSent(why: String) {
    guard let row = row(igorRowId), !row.text.isEmpty, !row.sent else { return }
    setRow(row.id) { $0.sent = true }
    log("call_caption_sent", ["text": row.text, "why": why])
  }

  /// Igor's pending row becomes a settled one, marked heard when the agent has it; an empty pending row is dropped.
  private func promoteIgor(heard: Bool = false) {
    let id = igorRowId
    igorRowId = nil
    igorFinal = ""
    igorPartial = ""
    guard let row = row(id) else { return }
    if row.text.isEmpty {
      update { $0.captions.removeAll { $0.id == row.id } }
      return
    }
    setRow(row.id) {
      $0.pending = false
      $0.sent = false
      $0.heard = heard
    }
    if heard { restateWindow = true }
    log("call_caption", ["who": "igor", "text": row.text, "heard": heard])
  }

  /// Larry answered, or the turn or the call ended: nothing is waiting on him any more.
  private func clearHeard() {
    guard snapshot.captions.contains(where: { $0.heard }) else { return }
    update { s in
      for i in s.captions.indices where s.captions[i].heard { s.captions[i].heard = false }
    }
  }

  private func appendLarry(_ text: String) {
    guard !text.isEmpty else { return }
    if let row = row(larryRowId) {
      setRow(row.id) { $0.text = joinWords(row.text, text) }
    } else {
      larryRowId = addRow(.larry, text)
    }
  }

  /// Larry's row is finished: the next fragment starts a new one. The finished row goes in the log once.
  func closeLarryRow() {
    if let row = row(larryRowId) {
      log("call_caption", ["who": "larry", "text": row.text])
      lastLarryRow = row.text
    }
    larryRowId = nil
  }

  private func setTool(_ text: String) {
    if let id = toolRowId, row(id) != nil {
      setRow(id) { $0.text = text }
    } else {
      toolRowId = addRow(.tool, text)
    }
  }

  // MARK: - lifecycle

  private func resetForCall(backend: CallBackend, voice: CallVoice, stt: CallSTT, redial: Bool) {
    generation += 1
    resumable = nil
    micCaptureAfter = nil
    var next = CallSnapshot()
    next.state = .connecting
    next.backend = backend
    next.voice = voice
    // A voice-model call does not record a leftover Direct pick (#556).
    next.stt = CallSTT.hasPick(backend) ? stt : .default
    next.muted = snapshot.muted
    // Story 1816: an automatic redial is the same call to Igor: a phone hold and its 15 minutes carry on.
    if redial {
      next.onHold = snapshot.onHold
    } else {
      holdStartedAt = nil
    }
    micWaitsForHold = false
    next.heldSince = snapshot.heldSince
    // Story 1078: a handoff redial is the same call to Igor, so it keeps the call's thread.
    if redial { next.thread = snapshot.thread }
    snapshot = next
    unheardWatch?.follow(snapshot)
    if snapshot.onHold { armHoldCap() }
    igorFinal = ""
    igorPartial = ""
    igorRowId = nil
    restateWindow = false
    larryRowId = nil
    toolRowId = nil
    probeSent = false
    probeTimer?.cancel()
    probeTimer = nil
    socketOpen = false
    sentRoute = nil
    sentDevices = nil
    sentLocation = nil
    locationWriteFailing = false
    framesSent = 0
    micSound = MicSound()
    micLevel = MicLevelWatch()
    framesReceived = 0
    bytesReceived = 0
    lastAudioAt = 0
    lastTextAt = 0
    awaitingResumedAudio = false
    lastLarryRow = ""
    cutOffPending = false
    lastRxAt = 0
    lastTxAt = 0
    statsTimer?.cancel()
    statsTimer = nil
    zeroRun = 0
    micRestarted = false
    unmuteTried = false
    unmutePending = false
    liftWaitLogged = false
    liftedAt = nil
    micHeard = false
    rearmHeld = false
    networkChangedAt = 0
    awaitingSoundAfterRearm = false
    micBuffers = 0
    firstFrameTimer?.cancel()
    firstFrameTimer = nil
    if !next.held { holdNoticePosted = false }
  }

  // MARK: - reconnecting (bead context-grabber-udt4, stories 1810–1813)

  /// A live call's connection dropped: the call stays up, says *Reconnecting…*, plays its tone and tries again.
  private func beginReconnect(_ why: String) {
    log("call_resume", ["action": "begin", "message": why])
    reconnect = (deps.scheduler.elapsed, 0, nil)
    detachSocket()
    clearProbe()
    probeSent = false
    firstFrameTimer?.cancel()
    firstFrameTimer = nil
    zeroRun = 0
    lastTextAt = 0
    awaitingResumedAudio = true
    setProblems { $0.audioNotArriving = false }
    closeLarryRow()
    promoteIgor()
    clearHeard()
    restateWindow = false
    toolRowId = nil
    deps.audio.flush()  // Larry's audio from before the drop stops
    if !snapshot.onHold { deps.audio.playCue(.reconnecting) }
    update { $0.reconnecting = true }
    tryResume()
  }

  private func tryResume() {
    guard var attempt = reconnect, let resumable else { return }
    let elapsed = deps.scheduler.elapsed - attempt.droppedAt
    guard let wait = CallResume.nextTry(elapsed: elapsed) else {
      giveUpResuming(tries: attempt.tries)
      return
    }
    detachSocket()
    attempt.tries += 1
    attempt.timer = deps.scheduler.after(wait.rounded(.up)) { [weak self] in self?.tryResume() }
    reconnect = attempt
    let tries = attempt.tries
    log(
      "call_resume",
      ["action": "try", "try": tries, "since_drop_ms": elapsed.rounded()])
    let socket: BridgeSocket
    do {
      socket = try deps.connect(url)
    } catch {
      log("call_resume", ["action": "try_failed", "try": tries, "message": describe(error)])
      return
    }
    self.socket = socket
    socket.onOpen = { [weak self] in
      guard let self, !self.socketOpen, self.resumeWithinGrace() else { return }
      self.socketOpen = true
      self.send(
        CallProtocol.resumeFrame(session: resumable.session, token: resumable.token, build: self.deps.build),
        frame: "resume", ["session": resumable.session])
    }
    socket.onText = { [weak self] text in self?.onText(text) }
    socket.onBinary = { [weak self] data in self?.onBinary(data) }
    socket.onClose = { [weak self] why in self?.onSocketGone(why) }
  }

  private func resumeWithinGrace() -> Bool {
    guard let attempt = reconnect else { return false }
    if deps.scheduler.elapsed - attempt.droppedAt < CallResume.graceMs { return true }
    giveUpResuming(tries: attempt.tries)
    return false
  }

  private func giveUpResuming(tries: Int) {
    log("call_resume", ["action": "gave_up", "tries": tries])
    finish(CallProtocol.connectionLost, badly: true)
  }

  /// Story 1810: the same conversation again. The mic says how Igor left it (the bridge unmutes on a resume).
  private func onResumed(session: String, token: String?, lastReplyComplete: Bool?) {
    guard let attempt = reconnect else { return }
    attempt.timer?.cancel()
    micCaptureAfter = deps.audio.micCaptureTime
    reconnect = nil
    if let token { resumable = (session, token) }
    var fields: [String: Any] = [
      "action": "resumed", "tries": attempt.tries, "gap_ms": (deps.scheduler.elapsed - attempt.droppedAt).rounded(),
    ]
    if let lastReplyComplete {
      fields["last_reply_complete"] = lastReplyComplete
    } else {
      fields["last_reply_complete"] = "unknown"
    }
    log("call_resume", fields)
    update { $0.reconnecting = false }
    if !snapshot.onHold { deps.audio.playCue(.back) }
    send(CallProtocol.sttStartFrame(), frame: "stt_start")
    sendMic()
    if let location, location != sentLocation { setLocation(location) }
    if let meta = deps.meta() {
      routeChanged(meta.route, audio: meta.audio, reason: "resume")
      if let network = meta.network { networkPathChanged(network) }
    }
    if let devices = deps.devices() { devicesChanged(devices, reason: "route_change") }
    if !snapshot.held, !snapshot.onHold { armFirstFrameWatch() }
    if lastReplyComplete == false { addResumeNote("Larry was cut off") }
  }

  /// Story 1811: the bridge no longer has the conversation: a fresh call at once, on the same backend and voice.
  private func refuseResume() {
    log("call_resume", ["action": "refused", "message": "bridge refused"])
    guard let backend = snapshot.backend else { return finish(CallProtocol.connectionLost, badly: true) }
    let voice = snapshot.voice
    let stt = snapshot.stt
    // Bead context-grabber-el3k: with the app not in front, a working tap keeps the running audio, which iOS could
    // refuse to start again (#582). In front, a held call, or a tap that isn't delivering starts its audio the usual,
    // proven way (Larry for Igor, 2026-12-06: the kept path waits on a phone log before it takes foreground refusals
    // too). The log says which and why.
    let liveness = deps.audio.micLiveness()
    let appState = deps.appState()
    let why: String
    if snapshot.held {
      why = "held"
    } else if !CallHold.holds(appState: appState) {
      why = "app in front"
    } else {
      why = liveness.why
    }
    let keepAudio = why == "live"
    var fields = liveness.fields
    fields["action"] = "refusal_audio"
    fields["kept"] = keepAudio
    fields["mic"] = liveness.why
    fields["why"] = why
    fields["held"] = snapshot.held
    fields["app_state"] = appState
    log("call_resume", fields)
    log("call_resume", ["action": "fresh"])
    finish(CallProtocol.connectionLost, badly: true, redialing: true, keepHold: snapshot.held, keepAudio: keepAudio)
    start(backend, voice: voice, stt: stt, afterRefusal: true, audioKept: keepAudio)
  }

  private func addResumeNote(_ text: String) {
    _ = addRow(.note, text)
    log("call_caption", ["who": "note", "text": text])
  }

  /// The socket that dropped, let go of without a word back to it.
  private func detachSocket() {
    socketOpen = false
    pendingLocationWrite = nil
    guard let socket else { return }
    self.socket = nil
    socket.onOpen = nil
    socket.onText = nil
    socket.onBinary = nil
    socket.onClose = nil
    socket.close()
  }

  /// `keepAudio`: a refused resume's fresh call takes over the running audio (bead context-grabber-el3k).
  private func finish(
    _ reason: String, badly: Bool, redialing: Bool = false, keepHold: Bool = false, keepAudio: Bool = false
  ) {
    guard snapshot.isActive else { return }
    holdCap?.cancel()
    holdCap = nil
    reconnect?.timer?.cancel()
    closeLarryRow()
    promoteIgor()
    clearHeard()
    logMicLevel(micLevel.close())
    // Story 1083: the last few seconds count too, then the whole call's mic in one line, ahead of the ending.
    _ = micSound.closeWindow()
    let micSummary = micSound.callSummary()
    if micSummary.windows > 0 { log("call_mic_score", micSummary.fields) }
    micSound = MicSound()
    micLevel = MicLevelWatch()
    let stats = deps.audio.stats()
    log(
      "call_ended",
      [
        "reason": reason, "text": CallProtocol.endingText(reason), "badly": badly, "mic_frames": framesSent,
        "rx_frames": framesReceived, "rx_kb": (Double(bytesReceived) / 1024).rounded(),
        "played_s": stats?.playedS ?? 0, "scheduled_s": stats?.scheduledS ?? 0,
        "playback": PlaybackStats.describe(stats), "odd_frames": stats?.oddFrames ?? 0,
        "underruns": stats?.underruns ?? 0,
      ])
    statsTimer?.cancel()
    statsTimer = nil
    clearProbe()
    firstFrameTimer?.cancel()
    firstFrameTimer = nil
    if !keepHold { endHold() }
    detachSocket()
    reconnect = nil
    update {
      $0.state = .ended
      $0.endedReason = reason
      $0.endedBadly = badly
      $0.redialing = redialing
      $0.reconnecting = false
    }
    if !keepAudio {
      audioPrepared = false
      deps.audio.stop()
    }
    onLevel?(0)
  }

  private func update(_ change: (inout CallSnapshot) -> Void) {
    change(&snapshot)
    CallUnheardWatch.settle(&snapshot)
    if !unheardHeld { unheardWatch?.follow(snapshot) }
    emit()
  }

  /// Story 1837: several changes that are one step to the wait's clock, which sees only where they end.
  private func heldForUnheard(_ body: () -> Void) {
    unheardHeld = true
    body()
    unheardHeld = false
    unheardWatch?.follow(snapshot)
  }

  /// Story 1837: the 8 seconds are up on a sent live line the agent still doesn't have.
  private func markUnheard(_ id: Int) {
    guard let row = row(id), CallUnheardWatch.canMark(row, in: snapshot) else { return }
    setRow(id) { $0.unheard = true }
    unheardWatch?.shown(row.text)
  }

  private func emit() { onChange?(snapshot) }

  private func log(_ type: String, _ fields: [String: Any]) { deps.log(type, fields) }
}

func joinWords(_ a: String, _ b: String) -> String {
  if a.isEmpty { return b }
  if b.isEmpty { return a }
  return "\(a) \(b)"
}

/// An error in words: a system error's own sentence, a Swift error's description.
public func describe(_ error: Error) -> String {
  if let e = error as? LocalizedError, let d = e.errorDescription { return d }
  if type(of: error) is NSError.Type { return (error as NSError).localizedDescription }
  return String(describing: error)
}
