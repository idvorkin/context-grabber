//  Stories 1814–1818 (bead context-grabber-6rkw): *Use the iPhone's call screen*, off by default. With it on, a call
//  with Larry is a CallKit call: the green call bar, the iPhone's own call screen on the lock screen, CarPlay and the
//  watch, their End and Mute, and a phone call answered over it putting Larry on hold. Calls stay out of Recents. The
//  call itself is unchanged: this only reports it to the iPhone and turns the iPhone's actions into the call's own.
//  An iPhone feature: a Mac has no call screen to show it on, and the iPad's switch isn't offered.

#if !targetEnvironment(macCatalyst)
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

    /// What the call does when the iPhone says End, Mute or Hold.
    var onEnd: (() -> Void)?
    var onMute: ((Bool) -> Void)?
    var onHold: ((Bool) -> Void)?

    /// The call the iPhone holds now; nil with none.
    private(set) var callID: UUID?
    private var pendingStart: (() -> Void)?
    private let provider: CXProvider
    private let controller = CXCallController()
    private let log: SessionLog
    private let database: AppDatabase

    init(log: SessionLog, database: AppDatabase, environment: [String: String]) {
      self.log = log
      self.database = database
      // GRABBER_CALL_IPHONE_SCREEN=1: a test turns the switch on without opening Settings.
      if let hook = environment["GRABBER_CALL_IPHONE_SCREEN"] { database.setSetting(Self.key, hook == "1" ? "1" : "0") }
      enabled = database.setting(Self.key) == "1"
      let config = CXProviderConfiguration()
      config.supportsVideo = false
      config.maximumCallGroups = 1
      config.maximumCallsPerCallGroup = 1
      config.supportedHandleTypes = [.generic]
      config.includesCallsInRecents = false  // story 1817
      provider = CXProvider(configuration: config)
      super.init()
      provider.setDelegate(self, queue: nil)
    }

    /// How long the iPhone has to take the call before it goes on as an ordinary one.
    static let startWait: Duration = .seconds(3)

    /// Story 1814: asks the iPhone to start the call; `start` runs once it agrees. If it refuses, or doesn't answer
    /// within `startWait`, the call starts anyway as an ordinary call (`ordinary` says so), and the log says why: a
    /// call is never left waiting on CallKit.
    func startCall(_ start: @escaping () -> Void, ordinary: @escaping () -> Void) {
      let id = UUID()
      callID = id
      pendingStart = start
      let action = CXStartCallAction(call: id, handle: CXHandle(type: .generic, value: "Larry"))
      let fallBack: @MainActor (String) -> Void = { [weak self] why in
        guard let self, self.callID == id, let start = self.pendingStart else { return }
        self.log.event("call_iphone", ["action": "start", "ok": false, "message": why])
        self.callID = nil
        self.pendingStart = nil
        ordinary()
        start()
      }
      controller.request(CXTransaction(action: action)) { error in
        guard let error else { return }
        Task { @MainActor in fallBack(describe(error)) }
      }
      Task { @MainActor in
        try? await Task.sleep(for: Self.startWait)
        fallBack("no answer from the iPhone's call screen in 3 s")
      }
    }

    /// The bridge answered: the iPhone's call screen starts its clock.
    func connected() {
      guard let callID else { return }
      provider.reportOutgoingCall(with: callID, connectedAt: Date())
      log.event("call_iphone", ["action": "connected"])
    }

    /// The call ended on its own (the bridge, a failure, a hang-up already through `requestEnd`).
    func ended(failed: Bool) {
      guard let callID else { return }
      self.callID = nil
      provider.reportCall(with: callID, endedAt: Date(), reason: failed ? .failed : .remoteEnded)
      log.event("call_iphone", ["action": "ended", "failed": failed])
    }

    /// Story 1815: the app's own Hang up goes through the iPhone, so its call screen follows; if it can't, `orElse`.
    func requestEnd(orElse: @escaping () -> Void) {
      guard let callID else { return orElse() }
      request(CXEndCallAction(call: callID), what: "end", orElse: orElse)
    }

    func requestMute(_ muted: Bool, orElse: @escaping () -> Void) {
      guard let callID else { return orElse() }
      request(CXSetMutedCallAction(call: callID, muted: muted), what: "mute", orElse: orElse)
    }

    private func request(_ action: CXCallAction, what: String, orElse: @escaping () -> Void) {
      controller.request(CXTransaction(action: action)) { [weak self] error in
        guard let error else { return }
        Task { @MainActor in
          self?.log.event("call_iphone", ["action": what, "ok": false, "message": describe(error)])
          orElse()
        }
      }
    }
  }

  extension PhoneCallScreen: CXProviderDelegate {
    nonisolated func providerDidReset(_ provider: CXProvider) {
      MainActor.assumeIsolated {
        log.event("call_iphone", ["action": "reset"])
        guard callID != nil else { return }
        callID = nil
        onEnd?()
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
      MainActor.assumeIsolated {
        guard action.callUUID == callID, pendingStart != nil else {
          // Too late: the call already went on as an ordinary one. The iPhone's is let go at once.
          action.fail()
          log.event("call_iphone", ["action": "start_late", "ok": false])
          return
        }
        action.fulfill()
        provider.reportOutgoingCall(with: action.callUUID, startedConnectingAt: Date())
        log.event("call_iphone", ["action": "start", "ok": true])
        let start = pendingStart
        pendingStart = nil
        start?()
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
      MainActor.assumeIsolated {
        action.fulfill()
        guard action.callUUID == callID else { return }
        callID = nil
        log.event("call_iphone", ["action": "end"])
        onEnd?()
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
      MainActor.assumeIsolated {
        action.fulfill()
        log.event("call_iphone", ["action": "mute", "muted": action.isMuted])
        onMute?(action.isMuted)
      }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXSetHeldCallAction) {
      MainActor.assumeIsolated {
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
