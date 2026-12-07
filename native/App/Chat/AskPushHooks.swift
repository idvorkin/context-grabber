//  Story 1715 (spec 2026-12-01-ask-notifications-design.md, Decision): each install enrolls for "New decision"
//  alerts. At launch the app asks iOS for its APNs token; iOS hands it to the app delegate, and the token goes to the
//  Cockpit's POST /push/register with this install's id and its APNs environment (sandbox for Igor's development
//  builds). The Cockpit unreachable means a quiet retry at the next launch, never an error on screen. The Mac build
//  enrolls nothing: it has no push entitlement.

import ContextCore
import UIKit

@MainActor
final class AskPushRegistrar: ObservableObject {
  static let shared = AskPushRegistrar()

  /// What the Cockpit last said about this install (story 1715): `pending` until Igor approves it in the Inbox,
  /// `approved`, or `revoked`, after which the app stops enrolling. Kept across launches.
  @Published private(set) var status: String? = UserDefaults.standard.string(forKey: statusKey)
  private static let statusKey = "push_status"

  /// The line Decisions and an ask's card show while this install waits; nil otherwise.
  var waitingNote: String? {
    status == "pending" ? "Waiting for you to approve this phone in the Inbox" : nil
  }

  /// Where to enroll and what to log; set by AppModel before the launch finishes.
  var cockpit: String = ""
  var log: SessionLog?

  private static let installationKey = "push_installation_id"

  /// A stable id for this install, kept until the app is deleted.
  var installationID: String {
    let defaults = UserDefaults.standard
    if let id = defaults.string(forKey: Self.installationKey) { return id }
    let id = UUID().uuidString.lowercased()
    defaults.set(id, forKey: Self.installationKey)
    return id
  }

  /// Asks iOS for this install's APNs token. Neither this nor the token prompts: alerts follow the app's notification
  /// permission, which Chat already asks for.
  func start() {
    // Story 1715: a revoked install stops enrolling; a reinstall is a new install and asks again.
    if status == "revoked" {
      log?.event("push", ["action": "register_skipped", "status": "revoked"])
      return
    }
    #if !targetEnvironment(macCatalyst)
      UIApplication.shared.registerForRemoteNotifications()
      log?.event("push", ["action": "register_asked"])
    #endif
  }

  func gotToken(_ token: Data) {
    let embedded = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
      .flatMap { try? Data(contentsOf: $0) }
    let env = AskPush.environment(embeddedProfile: embedded)
    let registration = AskPush.Registration(
      installationID: installationID, token: AskPush.tokenHex(token), env: env,
      bundle: Bundle.main.bundleIdentifier ?? "com.idvorkin.grabbernative", deviceName: UIDevice.current.name,
      deviceModel: Self.model, appBuild: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
    // The token is never logged, not even part of it.
    log?.event("push", ["action": "token", "env": env.rawValue])
    Task { await register(registration) }
  }

  func failed(_ error: Error) {
    log?.event("push", ["action": "register_failed", "error": String(describing: error)])
  }

  private func register(_ registration: AskPush.Registration) async {
    do {
      let request = try AskPush.registerRequest(registration, cockpit: cockpit)
      let (data, response) = try await CockpitHTTP.data(for: request)
      let http = (response as? HTTPURLResponse)?.statusCode ?? 0
      let answer = http == 200 ? AskPush.registrationStatus(data) : nil
      log?.event("push", ["action": "enrolled", "http": http, "status": answer ?? "", "env": registration.env])
      // A non-200 or an unreadable answer changes nothing: the next launch tries again.
      if let answer {
        status = answer
        UserDefaults.standard.set(answer, forKey: Self.statusKey)
      }
    } catch {
      // Story 1715: no error on screen; the next launch tries again.
      log?.event("push", ["action": "enroll_failed", "error": String(describing: error)])
    }
  }

  /// The hardware model, e.g. `iPhone18,1`.
  private static var model: String {
    var info = utsname()
    uname(&info)
    return withUnsafeBytes(of: &info.machine) { raw in
      String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
    }
  }
}

/// The app delegate exists for the APNs token, which iOS gives nowhere else, and for why iOS launched the app.
final class GrabberAppDelegate: NSObject, UIApplicationDelegate {
  /// Bead context-grabber-9qq0: what woke the app (its state at launch and iOS's launch-option keys), for the
  /// session log's `launch` line. Set before the first scene; read once by AppModel.
  @MainActor static var launch: [String: Any]?

  func application(
    _ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let keys = (options ?? [:]).keys.map(\.rawValue).sorted()
    MainActor.assumeIsolated { Self.launch = ["options": keys] }
    return true
  }

  static func stateName(_ state: UIApplication.State) -> String {
    switch state {
    case .active: return "active"
    case .inactive: return "inactive"
    case .background: return "background"
    @unknown default: return "unknown"
    }
  }

  func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    MainActor.assumeIsolated { AskPushRegistrar.shared.gotToken(deviceToken) }
  }

  func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    MainActor.assumeIsolated { AskPushRegistrar.shared.failed(error) }
  }
}
