//  Stories 1755–1757 (spec 2026-12-02-watch-app-design.md, *Complications*): what the watch face shows, and the links
//  its complications open. The count comes from the iPhone, which pushes it when its decisions change, or from the
//  watch's own read; the newest count wins, and none ever claims to be newer than it is.

import Foundation

/// The counts a face shows, and when they were counted.
public struct WatchGlance: Codable, Equatable, Sendable {
  /// Decisions waiting in the Inbox.
  public var decisions: Int
  public var countedAt: Date

  public init(decisions: Int, countedAt: Date) {
    self.decisions = max(0, decisions)
    self.countedAt = countedAt
  }

  /// The newer of what the face has and what just came: an older count arriving late changes nothing.
  public static func newest(_ held: WatchGlance?, _ incoming: WatchGlance) -> WatchGlance {
    guard let held, held.countedAt > incoming.countedAt else { return incoming }
    return held
  }

  /// The decisions count as a face shows it: a dash before any count, never a made-up 0.
  public static func count(_ glance: WatchGlance?) -> String {
    glance.map { String($0.decisions) } ?? "–"
  }

  /// The one-line form: "3 decisions", "1 decision", "No decisions"; "Decisions" before any count.
  public static func line(_ glance: WatchGlance?) -> String {
    guard let glance else { return "Decisions" }
    switch glance.decisions {
    case 0: return "No decisions"
    case 1: return "1 decision"
    default: return "\(glance.decisions) decisions"
    }
  }

  // MARK: Carried from the iPhone

  private static let userInfoKey = "glance"

  /// The iPhone's push to the watch (WatchConnectivity user info): one JSON body under one key.
  public func userInfo() throws -> [String: Any] {
    [Self.userInfoKey: try Self.encoder.encode(self)]
  }

  /// A pushed glance; nil when the user info carries none.
  public static func from(userInfo: [String: Any]) -> WatchGlance? {
    guard let data = userInfo[userInfoKey] as? Data else { return nil }
    return try? decoder.decode(WatchGlance.self, from: data)
  }

  // MARK: Kept for the complications

  /// The App Group the watch app and its complications share.
  public static let appGroup = "group.com.idvorkin.grabbernative"
  private static let storeKey = "watch_glance"

  public static func read(from defaults: UserDefaults?) -> WatchGlance? {
    guard let data = defaults?.data(forKey: storeKey) else { return nil }
    return try? decoder.decode(WatchGlance.self, from: data)
  }

  /// Keep `incoming` unless a newer count is already kept; true when what the face shows changed.
  @discardableResult
  public static func keep(_ incoming: WatchGlance, in defaults: UserDefaults?) -> Bool {
    guard let defaults else { return false }
    let held = read(from: defaults)
    let next = newest(held, incoming)
    guard next != held, let data = try? encoder.encode(next) else { return false }
    defaults.set(data, forKey: storeKey)
    return true
  }

  private static let encoder: JSONEncoder = {
    let e = JSONEncoder()
    e.dateEncodingStrategy = .secondsSince1970
    return e
  }()

  private static let decoder: JSONDecoder = {
    let d = JSONDecoder()
    d.dateDecodingStrategy = .secondsSince1970
    return d
  }()
}

/// Where a tapped complication lands, directly (stories 1755, 1756).
public enum WatchLink: String, Sendable, CaseIterable {
  case decisions
  case newChat = "new-chat"

  public static let scheme = "grabberwatch"

  // A fixed scheme and a raw value of letters and a hyphen always parse; the test parses every case back.
  // swiftlint:disable:next force_unwrapping
  public var url: URL { URL(string: "\(Self.scheme)://\(rawValue)")! }

  public init?(_ url: URL) {
    guard url.scheme == Self.scheme, let host = url.host(), let link = WatchLink(rawValue: host) else { return nil }
    self = link
  }
}
