//  Stories 1755–1761, 2000–2002, 2007–2010 (spec 2026-12-02-watch-app-design.md, *Complications*): what the watch face shows, and the links
//  its complications open. Each count (the decisions waiting, the unread chats) comes from the iPhone, which pushes
//  both when either changes, or from the watch's own read; per count the newest wins, and none ever claims to be newer
//  than it is.

import Foundation

/// The first waiting decision, as the Smart Stack card shows it (story 2007): shortened, so a push stays small.
public struct WatchTopAsk: Codable, Equatable, Sendable {
  public static let titleLimit = 120
  public static let optionLimit = 60
  /// Bytes as well as characters: one emoji family is a single character but some 25 bytes.
  public static let titleByteLimit = 400
  public static let optionByteLimit = 200

  public let id: String
  public let title: String
  /// The recommended option's label; nil when Larry recommended none.
  public let recommended: String?

  public init(_ ask: WatchAsk) {
    id = ask.id
    title = Self.fit(ask.title, Self.titleLimit, bytes: Self.titleByteLimit)
    recommended = ask.options.first { $0.mark == WatchOption.recommendedMark }
      .map { Self.fit($0.label, Self.optionLimit, bytes: Self.optionByteLimit) }
  }

  /// Clipped to `limit` characters, and shorter still until its UTF-8 fits in `bytes`.
  private static func fit(_ text: String, _ limit: Int, bytes: Int) -> String {
    var limit = limit
    var out = WatchRelay.clip(text, to: limit)
    while out.utf8.count > bytes, limit > 1 {
      limit -= 1
      out = WatchRelay.clip(text, to: limit)
    }
    return out
  }
}

/// One count a face shows, and when it was counted.
public struct WatchGlance: Codable, Equatable, Sendable {
  public enum Kind: String, Codable, Sendable, CaseIterable {
    /// Decisions waiting in the Inbox (story 1755).
    case decisions
    /// Chats with a reply Igor hasn't read, each counted once, as the iPhone's badge counts them (story 1761).
    case unread
  }

  public let kind: Kind
  public var count: Int
  public var countedAt: Date
  /// The first of the counted decisions (story 2007); nil when none wait or an older Grabber counted them.
  public private(set) var top: WatchTopAsk?

  public init(_ kind: Kind, count: Int, countedAt: Date) {
    self.kind = kind
    self.count = max(0, count)
    self.countedAt = countedAt
  }

  /// The open decisions, in the Cockpit's order.
  public init(asks: [WatchAsk], countedAt: Date) {
    self.init(.decisions, count: asks.count, countedAt: countedAt)
    top = asks.first.map(WatchTopAsk.init)
  }

  /// Whether a face would show something else; the time alone isn't.
  public func shows(sameAs other: WatchGlance?) -> Bool { count == other?.count && top == other?.top }

  /// The unread count of a Chats list, as the watch counts its own read.
  public init(unreadIn threads: [WatchThread], countedAt: Date) {
    self.init(.unread, count: threads.filter { $0.unread && !$0.done }.count, countedAt: countedAt)
  }

  public init(decisions: Int, countedAt: Date) {
    self.init(.decisions, count: decisions, countedAt: countedAt)
  }

  private enum CodingKeys: String, CodingKey { case kind, count, decisions, countedAt, top }

  // A glance kept before the unread count carries `decisions` and no kind.
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let kind = try c.decodeIfPresent(Kind.self, forKey: .kind) ?? .decisions
    let count = try c.decodeIfPresent(Int.self, forKey: .count) ?? c.decode(Int.self, forKey: .decisions)
    self.init(kind, count: count, countedAt: try c.decode(Date.self, forKey: .countedAt))
    if kind == .decisions { top = try? c.decodeIfPresent(WatchTopAsk.self, forKey: .top) }
  }

  public func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(kind, forKey: .kind)
    try c.encode(count, forKey: .count)
    try c.encode(countedAt, forKey: .countedAt)
    try c.encodeIfPresent(top, forKey: .top)
  }

  /// The newer of what the face has and what just came: an older count arriving late changes nothing.
  public static func newest(_ held: WatchGlance?, _ incoming: WatchGlance) -> WatchGlance {
    guard let held, held.kind == incoming.kind, held.countedAt > incoming.countedAt else { return incoming }
    return held
  }

  /// A count as a face shows it: a dash before any count, never a made-up 0.
  public static func count(_ glance: WatchGlance?) -> String {
    glance.map { String($0.count) } ?? "–"
  }

  /// The one-line form: "3 decisions", "1 decision", "No decisions", "2 unread chats"; the name before any count.
  public static func line(_ glance: WatchGlance?, _ kind: Kind = .decisions) -> String {
    guard let glance else { return kind == .decisions ? "Decisions" : "Unread" }
    let (one, many) = glance.kind == .decisions ? ("decision", "decisions") : ("unread chat", "unread chats")
    switch glance.count {
    case 0: return "No \(many)"
    case 1: return "1 \(one)"
    default: return "\(glance.count) \(many)"
    }
  }

  /// The words under the number in the wide spot: "decisions waiting", "unread chat".
  public static func caption(_ glance: WatchGlance?, _ kind: Kind) -> String {
    let one = glance?.count == 1
    switch kind {
    case .decisions: return one ? "decision waiting" : "decisions waiting"
    case .unread: return one ? "unread chat" : "unread chats"
    }
  }

  // MARK: Carried from the iPhone

  /// Each count under its own key; the decisions count keeps the key it had before the unread count.
  private static func key(_ kind: Kind) -> String { kind == .decisions ? "glance" : "glance_\(kind.rawValue)" }

  /// The iPhone's push to the watch (WatchConnectivity user info): each count's JSON under its own key.
  public static func userInfo(_ glances: [WatchGlance]) throws -> [String: Any] {
    var info: [String: Any] = [:]
    for glance in glances { info[key(glance.kind)] = try encoder.encode(glance) }
    return info
  }

  public func userInfo() throws -> [String: Any] { try Self.userInfo([self]) }

  /// The counts a push carries; empty when it carries none.
  public static func glances(from userInfo: [String: Any]) -> [WatchGlance] {
    Kind.allCases.compactMap { kind in
      (userInfo[key(kind)] as? Data).flatMap { try? decoder.decode(WatchGlance.self, from: $0) }
        .flatMap { $0.kind == kind ? $0 : nil }
    }
  }

  /// A pushed decisions count; nil when the user info carries none.
  public static func from(userInfo: [String: Any]) -> WatchGlance? {
    glances(from: userInfo).first { $0.kind == .decisions }
  }

  // MARK: Kept for the complications

  /// The App Group the watch app and its complications share.
  public static let appGroup = "group.com.idvorkin.grabbernative"
  private static func storeKey(_ kind: Kind) -> String {
    kind == .decisions ? "watch_glance" : "watch_glance_\(kind.rawValue)"
  }

  public static func read(_ kind: Kind = .decisions, from defaults: UserDefaults?) -> WatchGlance? {
    guard let data = defaults?.data(forKey: storeKey(kind)),
      let glance = try? decoder.decode(WatchGlance.self, from: data), glance.kind == kind
    else { return nil }
    return glance
  }

  /// Keep `incoming` unless a newer count is already kept; true when what the face shows changed.
  @discardableResult
  public static func keep(_ incoming: WatchGlance, in defaults: UserDefaults?) -> Bool {
    guard let defaults else { return false }
    let held = read(incoming.kind, from: defaults)
    let next = newest(held, incoming)
    guard next != held, let data = try? encoder.encode(next) else { return false }
    defaults.set(data, forKey: storeKey(incoming.kind))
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

/// What the Smart Stack card says (stories 2007–2009), decided here so it can be tested.
public enum WatchDecisionCard: Equatable, Sendable {
  /// Before any count.
  case unknown
  case none
  /// A decision, or only how many when an older iPhone Grabber counted them.
  case waiting(count: Int, top: WatchTopAsk?)
  /// The same reading past its hour: no recommended option.
  case old(count: Int, title: String?)

  public static let freshFor: TimeInterval = 3600

  /// When a reading stops being current.
  public static func agesAt(_ glance: WatchGlance) -> Date { glance.countedAt.addingTimeInterval(freshFor) }

  public init(_ glance: WatchGlance?, at now: Date) {
    guard let glance else {
      self = .unknown
      return
    }
    if now >= Self.agesAt(glance) {
      self = .old(count: glance.count, title: glance.top?.title)
    } else if glance.count == 0 {
      self = .none
    } else {
      self = .waiting(count: glance.count, top: glance.top)
    }
  }

  /// Where a tap lands (story 2010): the decision shown, else *Decisions*.
  public static func url(_ glance: WatchGlance?) -> URL {
    glance?.top.flatMap { WatchAskLink.url($0.id) } ?? WatchLink.decisions.url
  }
}

/// Where a tapped complication lands, directly (stories 1755, 1756).
public enum WatchLink: String, Sendable, CaseIterable {
  case decisions
  case newChat = "new-chat"
  /// The Chats list (story 2002).
  case chats

  public static let scheme = "grabberwatch"

  // A fixed scheme and a raw value of letters and a hyphen always parse; the test parses every case back.
  // swiftlint:disable:next force_unwrapping
  public var url: URL { URL(string: "\(Self.scheme)://\(rawValue)")! }

  public init?(_ url: URL) {
    guard url.scheme == Self.scheme, let host = url.host(), let link = WatchLink(rawValue: host) else { return nil }
    self = link
  }
}
