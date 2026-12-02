//  Story 1715 (spec 2026-12-01-ask-notifications-design.md, Decision): each install enrolls for "New decision"
//  alerts. At launch the app asks iOS for its APNs token; iOS hands it to the app delegate, and the token goes to the
//  Cockpit's POST /push/register with this install's id and its APNs environment (sandbox for Igor's development
//  builds). The Cockpit unreachable means a quiet retry at the next launch, never an error on screen. The Mac build
//  enrolls nothing: it has no push entitlement.

import ContextCore
import UIKit

@MainActor
final class AskPushRegistrar {
  static let shared = AskPushRegistrar()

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
    // The token itself is never logged: its last six characters are enough to tell two apart.
    log?.event("push", ["action": "token", "env": env.rawValue, "token_tail": String(registration.token.suffix(6))])
    Task { await register(registration) }
  }

  func failed(_ error: Error) {
    log?.event("push", ["action": "register_failed", "error": String(describing: error)])
  }

  private func register(_ registration: AskPush.Registration) async {
    do {
      let request = try AskPush.registerRequest(registration, cockpit: cockpit)
      let (data, response) = try await URLSession.shared.data(for: request)
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      log?.event(
        "push",
        [
          "action": "enrolled", "http": status, "status": AskPush.registrationStatus(data) ?? "",
          "env": registration.env,
        ])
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

/// The app delegate exists only for the APNs token, which iOS gives nowhere else.
final class GrabberAppDelegate: NSObject, UIApplicationDelegate {
  func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    MainActor.assumeIsolated { AskPushRegistrar.shared.gotToken(deviceToken) }
  }

  func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    MainActor.assumeIsolated { AskPushRegistrar.shared.failed(error) }
  }
}
