//  Stories 1814–1819 (bead context-grabber-6rkw): *Use the iPhone's call screen*, off by default. With it on, a call
//  with Larry is a CallKit call: the green call bar, the iPhone's own call screen on the lock screen, CarPlay and the
//  watch, their End and Mute, and a phone call answered over it putting Larry on hold. Calls stay out of Recents.
//  CallKit owns the call's audio session: it hands the audio over before the call starts (Apple's rule), and takes it
//  for a phone call and gives it back. A call never waits on CallKit (`CallKitStart`): refused, reset, or not answered
//  in time, it goes on as an ordinary call. An iPhone feature: no Mac, and the iPad doesn't offer the switch.

#if !targetEnvironment(macCatalyst)
  import AVFoundation
  import CallKit
  import ContextCore
  import SwiftUI
  import UIKit

  @MainActor
  final class PhoneCallScreen: NSObject, ObservableObject {
    /// The switch, off by default; it applies from the next call.
    @Published var enabled: Bool {
      didSet {
        database.setSetting(Self.key, enabled ? "1" : "0")
        log.event("ui", ["action": "iphone_call_screen", "on": enabled])
      }
    }

    static let key = "call_iphone_screen"
    static var offered: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    /// What the call does when the iPhone says End, Mute or Hold, and when it takes or gives back the audio.
    var onEnd: (() -> Void)?
    var onMute: ((Bool) -> Void)?
    var onHold: ((Bool) -> Void)?
    var onAudio: ((Bool) -> Void)?
    /// The call's mute as it starts, set on the iPhone's call once it's accepted (a mute carried from the last call).
    var startsMuted: (() -> Bool)?

    /// The call the iPhone holds now (pending or started); nil with none.
    var callID: UUID? { start.id }

    private var callStarted: Bool {
      if case .started = start.step { return true }
      return false
    }

    private var start = CallKitStart()
    private var beginCall: (() -> Void)?
    private var goOrdinary: (() -> Void)?
    private var ticker: Task<Void, Never>?
    private let clock = CallElapsedClock()
    /// Bead context-grabber-xb4i: when a Mute (or unmute) was asked of the iPhone that it hasn't carried out yet.
    private var muteRequestedAt: Double?
    /// How long ago that request went out; nil when none is on its way. The call's heal waits on it (story 1831).
    var muteRequestAgeMs: Double? { muteRequestedAt.map { max(0, clock.ms - $0) } }
    /// Made when the first eligible call opts in, not at launch.
    private var provider: CXProvider?
    private let controller = CXCallController()
    private let log: SessionLog
    private let database: AppDatabase

    init(log: SessionLog, database: AppDatabase, environment: [String: String]) {
      self.log = log
      self.database = database
      // GRABBER_CALL_IPHONE_SCREEN=1/0: a test's switch for this launch only; nothing is saved.
      if let hook = environment["GRABBER_CALL_IPHONE_SCREEN"] {
        enabled = hook == "1"
      } else {
        enabled = database.setting(Self.key) == "1"
      }
      super.init()
    }

    private func providerMade() -> CXProvider {
      if let provider { return provider }
      let config = CXProviderConfiguration()
      config.supportsVideo = false
      config.maximumCallGroups = 1
      config.maximumCallsPerCallGroup = 1
      config.supportedHandleTypes = [.generic]
      config.includesCallsInRecents = false  // story 1817
      let made = CXProvider(configuration: config)
      made.setDelegate(self, queue: nil)
      provider = made
      return made
    }

    /// Story 1814: asks the iPhone for the call. `callKit` starts it once the iPhone hands over the audio; `ordinary`
    /// starts it the ordinary way if the iPhone refuses, resets or doesn't answer in time. False while a start is
    /// already pending: a second tap does nothing.
    @discardableResult
    func startCall(callKit: @escaping () -> Void, ordinary: @escaping () -> Void) -> Bool {
      let id = UUID()
      guard start.ask(id, now: clock.ms) else {
        log.event("call_iphone", ["action": "start", "ok": false, "ignored": "a start is already pending"])
        return false
      }
      beginCall = callKit
      goOrdinary = ordinary
      let provider = providerMade()
      _ = provider
      let action = CXStartCallAction(call: id, handle: CXHandle(type: .generic, value: "Larry"))
      controller.request(CXTransaction(action: action)) { [weak self] error in
        guard let error else { return }
        Task { @MainActor in
          guard let self else { return }
          self.apply(self.start.refused(id, why: describe(error)), id: id)
        }
      }
      ticker?.cancel()
      ticker = Task { @MainActor [weak self] in
        while let self, self.start.pending, !Task.isCancelled {
          try? await Task.sleep(for: .milliseconds(250))
          guard let id = self.start.id else { return }
          self.apply(self.start.tick(now: self.clock.ms), id: id)
        }
      }
      return true
    }

    private func apply(_ step: CallKitStart.Do, id: UUID) {
      switch step {
      case .nothing, .turnDown: return
      case .startCall:
        log.event("call_iphone", ["action": "start", "ok": true])
        let begin = beginCall
        beginCall = nil
        goOrdinary = nil
        begin?()
      case .startOrdinary(let why, let endCallKit):
        // One error per failed start, never a second for the same expired attempt.
        log.event("error", ["where": "call_iphone_start", "message": why])
        log.event("call_iphone", ["action": "start", "ok": false, "message": why])
        if endCallKit { provider?.reportCall(with: id, endedAt: Date(), reason: .failed) }
        let ordinary = goOrdinary
        beginCall = nil
        goOrdinary = nil
        ordinary?()
      }
    }

    /// The bridge answered: the iPhone's call screen starts its clock.
    func connected() {
      guard case .started(let id) = start.step else { return }
      provider?.reportOutgoingCall(with: id, connectedAt: Date())
      log.event("call_iphone", ["action": "connected"])
    }

    /// The call `id` ended on its own (the bridge, a failure, Igor's hang-up through `requestEnd`).
    func ended(_ id: UUID, failed: Bool) {
      provider?.reportCall(with: id, endedAt: Date(), reason: failed ? .failed : .remoteEnded)
      if start.id == id { start.clear() }
      muteRequestedAt = nil
      log.event("call_iphone", ["action": "ended", "failed": failed])
    }

    /// Story 1815: the app's own Hang up goes through the iPhone, so its call screen follows. Ending must never fail:
    /// if the iPhone refuses, `orElse` ends the call directly, for this call only.
    func requestEnd(orElse: @escaping () -> Void) {
      guard let id = start.id else { return orElse() }
      controller.request(CXTransaction(action: CXEndCallAction(call: id))) { [weak self] error in
        guard let error else { return }
        Task { @MainActor in
          guard let self else { return }
          self.log.event("error", ["where": "call_iphone_end", "message": describe(error)])
          guard self.start.id == id else { return }
          self.provider?.reportCall(with: id, endedAt: Date(), reason: .failed)
          self.start.clear()
          orElse()
        }
      }
    }

    /// The app's mute goes only through the iPhone, so both always agree; a refusal changes nothing and says so.
    func requestMute(_ muted: Bool) {
      guard let id = start.id else { return }
      muteRequestedAt = clock.ms  // landed when the iPhone performs it, below, or refused
      controller.request(CXTransaction(action: CXSetMutedCallAction(call: id, muted: muted))) { [weak self] error in
        guard let error else { return }
        Task { @MainActor in
          self?.muteRequestedAt = nil
          self?.log.event("error", ["where": "call_iphone_mute", "message": describe(error), "muted": muted])
        }
      }
    }
  }

  extension PhoneCallScreen: CXProviderDelegate {
    nonisolated func providerDidReset(_ provider: CXProvider) {
      MainActor.assumeIsolated {
        log.event("call_iphone", ["action": "reset"])
        guard let id = start.id else { return }
        let step = start.reset()
        if step == .nothing {
          start.clear()  // a started call's reset is its ending
          onEnd?()
        } else {
          apply(step, id: id)
        }
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
      MainActor.assumeIsolated {
        // Apple's rule: the call's audio is configured before the start is fulfilled; the iPhone then activates it.
        do { try CallAudioEngine.configureCategory() } catch {
          log.event("error", ["where": "call_iphone_audio", "message": describe(error)])
        }
        if start.accepted(action.callUUID, now: clock.ms) == .turnDown {
          action.fail()
          log.event("call_iphone", ["action": "start_late", "ok": false])
          return
        }
        action.fulfill()
        provider.reportOutgoingCall(with: action.callUUID, startedConnectingAt: Date())
        log.event("call_iphone", ["action": "accepted"])
        if startsMuted?() == true {
          controller.request(CXTransaction(action: CXSetMutedCallAction(call: action.callUUID, muted: true))) { _ in }
        }
      }
    }

    nonisolated func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
      MainActor.assumeIsolated {
        log.event("call_iphone", ["action": "audio", "active": true])
        guard let id = start.id else { return }
        let step = start.activated(id)
        if step == .startCall {
          apply(step, id: id)
        } else if callStarted {
          onAudio?(true)  // given back after a phone call
        }
      }
    }

    nonisolated func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
      MainActor.assumeIsolated {
        log.event("call_iphone", ["action": "audio", "active": false])
        guard callStarted else { return }
        onAudio?(false)
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
      MainActor.assumeIsolated {
        guard action.callUUID == start.id else {
          action.fail()
          return
        }
        action.fulfill()
        let started = callStarted
        start.clear()
        log.event("call_iphone", ["action": "end"])
        if started {
          onEnd?()
        } else {
          // Ended before the call started: the start goes on as nothing.
          beginCall = nil
          goOrdinary = nil
        }
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
      MainActor.assumeIsolated {
        guard action.callUUID == start.id else {
          action.fail()
          return
        }
        action.fulfill()
        muteRequestedAt = nil
        log.event("call_iphone", ["action": "mute", "muted": action.isMuted])
        onMute?(action.isMuted)
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXSetHeldCallAction) {
      MainActor.assumeIsolated {
        guard action.callUUID == start.id else {
          action.fail()
          return
        }
        action.fulfill()
        log.event("call_iphone", ["action": "hold", "on_hold": action.isOnHold])
        onHold?(action.isOnHold)
      }
    }
  }

  /// Settings: *Use the iPhone's call screen*, iPhone only.
  struct PhoneCallScreenSettingsSection: View {
    @ObservedObject var screen: PhoneCallScreen

    var body: some View {
      if PhoneCallScreen.offered {
        Section {
          Toggle("Use the iPhone's call screen", isOn: $screen.enabled)
            .accessibilityIdentifier("iphone-call-screen-switch")
        } header: {
          Text("Calls with Larry")
        } footer: {
          Text(
            "Calls with Larry show the green call bar and the iPhone's own call screen on the lock screen, in the car "
              + "and on your watch. A phone call puts Larry on hold. They stay out of Recents. From the next call.")
        }
      }
    }
  }
#endif
