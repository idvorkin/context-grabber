//  Stories 1713–1715 (spec 2026-12-01-ask-notifications-design.md, Decision): the Cockpit's "New decision" alerts.
//  Everything here is platform-free so the host tests cover it: reading an alert's ask, the app's enrollment request,
//  and which APNs environment this build's own provisioning names. The app side (registration, the tap) is in
//  App/Chat/AskPushHooks.swift.

import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum AskPush {
  /// The alert's category, as the Cockpit sends it.
  public static let category = "COCKPIT_ASK"
  /// The alert's custom key naming the ask.
  public static let askKey = "ask_id"

  /// An ask id as a link or an alert may carry it: bd's id shape (letters, digits, `.`, `-`, `_`), at most 128
  /// characters. Anything else is refused rather than sent to the Cockpit in a URL.
  public static func validID(_ raw: String) -> String? {
    let id = raw.trimmingCharacters(in: .whitespaces)
    guard !id.isEmpty, id.count <= 128,
      id.unicodeScalars.allSatisfy({
        CharacterSet.alphanumerics.contains($0) || $0 == "." || $0 == "-" || $0 == "_"
      })
    else { return nil }
    return id
  }

  /// The ask a tapped or arriving alert names, from its payload; nil for any other notification.
  public static func askID(from userInfo: [AnyHashable: Any]) -> String? {
    guard let raw = userInfo[askKey] as? String else { return nil }
    return validID(raw)
  }

  /// The APNs device token as the Cockpit stores it: lowercase hex.
  public static func tokenHex(_ token: Data) -> String {
    token.map { String(format: "%02x", $0) }.joined()
  }

  /// Which APNs environment this build's pushes go through.
  public enum Environment: String, Sendable {
    case sandbox, production
  }

  /// The environment this build's own provisioning names. Igor's development builds (cable and /builds) carry an
  /// embedded profile with `aps-environment` `development`: the sandbox. A store or TestFlight build has no embedded
  /// profile, and a profile naming `production` is production too.
  public static func environment(embeddedProfile: Data?) -> Environment {
    guard let data = embeddedProfile, let plist = profilePlist(data),
      let entitlements = plist["Entitlements"] as? [String: Any],
      let aps = entitlements["aps-environment"] as? String
    else { return .production }
    return aps == "development" ? .sandbox : .production
  }

  /// The property list inside a `.mobileprovision`, which wraps it in a CMS envelope: the XML between `<?xml` and the
  /// closing `</plist>`.
  static func profilePlist(_ data: Data) -> [String: Any]? {
    guard let start = data.range(of: Data("<?xml".utf8)),
      let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex)
    else { return nil }
    let xml = data[start.lowerBound..<end.upperBound]
    return (try? PropertyListSerialization.propertyList(from: xml, format: nil)) as? [String: Any]
  }

  /// What the app tells the Cockpit at launch and on each new token (story 1715).
  public struct Registration: Codable, Equatable, Sendable {
    public var installationID: String
    public var token: String
    public var env: String
    public var bundle: String
    public var deviceName: String
    public var deviceModel: String
    public var appBuild: String

    public init(
      installationID: String, token: String, env: Environment, bundle: String, deviceName: String,
      deviceModel: String, appBuild: String
    ) {
      self.installationID = installationID
      self.token = token
      self.env = env.rawValue
      self.bundle = bundle
      self.deviceName = deviceName
      self.deviceModel = deviceModel
      self.appBuild = appBuild
    }

    enum CodingKeys: String, CodingKey {
      case installationID = "installation_id"
      case token, env, bundle
      case deviceName = "device_name"
      case deviceModel = "device_model"
      case appBuild = "app_build"
    }
  }

  /// `POST /push/register`, as the Cockpit's other writes are: JSON with its own Origin.
  public static func registerRequest(_ registration: Registration, cockpit: String) throws -> URLRequest {
    guard let base = URL(string: cockpit), base.scheme != nil,
      let url = URL(string: cockpit.trimmingSuffix("/") + "/push/register")
    else { throw URLError(.badURL) }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.timeoutInterval = 15
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(CockpitPage.origin(of: base), forHTTPHeaderField: "Origin")
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    request.httpBody = try encoder.encode(registration)
    return request
  }

  /// What the Cockpit said about this install: approved, pending (waiting for Igor) or revoked; nil if unreadable.
  public static func registrationStatus(_ data: Data) -> String? {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let status = object["status"] as? String, ["approved", "pending", "revoked"].contains(status)
    else { return nil }
    return status
  }
}
