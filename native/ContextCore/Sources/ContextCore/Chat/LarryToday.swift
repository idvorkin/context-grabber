//  Stories 2061–2064 (spec 2026-12-16-larry-today-widget-design.md): what the Larry today widget shows, read from the
//  Cockpit's `GET /widget/larry.json` (cockpit PR #98). The widget asks for it itself and keeps the last good reading,
//  so a failed read leaves the previous one on screen with its age.

import Foundation

public struct LarryToday: Codable, Equatable, Sendable {
  public struct Ask: Codable, Equatable, Sendable, Identifiable {
    public let title: String
    /// The ask's id, from the Cockpit thread its link names (`#thread/<ask id>`); nil when it named none.
    public let thread: String?
    /// The ask's link as the Cockpit gave it, when it is on the Cockpit.
    public let url: URL?
    /// Its place in the list: two asks may share a title.
    public let index: Int
    public var id: Int { index }

    public init(title: String, thread: String?, url: URL?, index: Int) {
      self.title = title
      self.thread = thread
      self.url = url
      self.index = index
    }
  }

  public struct Body: Codable, Equatable, Sendable {
    public var weightLb: Double?
    public var weightDate: String?
    public var goalLb: Double?
    public var goalBy: String?
    /// The newest training day, `yyyy-MM-dd`.
    public var lastWorkout: String?
    /// The Cockpit's count on the day it answered; the count on screen starts from `lastWorkout` when it can.
    public var daysSinceWorkout: Int?

    public init(
      weightLb: Double? = nil, weightDate: String? = nil, goalLb: Double? = nil, goalBy: String? = nil,
      lastWorkout: String? = nil, daysSinceWorkout: Int? = nil
    ) {
      self.weightLb = weightLb
      self.weightDate = weightDate
      self.goalLb = goalLb
      self.goalBy = goalBy
      self.lastWorkout = lastWorkout
      self.daysSinceWorkout = daysSinceWorkout
    }
  }

  /// At most three, each trimmed and none empty.
  public let top: [String]
  public let asks: [Ask]
  public let body: Body
  public let prioritiesURL: URL?
  public let inboxURL: URL?
  /// When the read that brought this began.
  public let readAt: Date

  public static let topLimit = 3
  public static let askLimit = 20
  /// A reading older than this is marked old: the widget asks every half hour.
  public static let oldAfter: TimeInterval = 2 * 60 * 60

  public init(
    top: [String], asks: [Ask], body: Body, prioritiesURL: URL? = nil, inboxURL: URL? = nil, readAt: Date
  ) {
    self.top = top
    self.asks = asks
    self.body = body
    self.prioritiesURL = prioritiesURL
    self.inboxURL = inboxURL
    self.readAt = readAt
  }

  // MARK: Reading the feed

  public enum ReadError: Error, Equatable {
    /// Not JSON, or not the feed's shape (no `top` or `asks` list).
    case shape
  }

  /// The feed's JSON as the Cockpit sends it, read at `readAt` from `cockpit`. A link is kept only on the Cockpit's own
  /// host or `cockpit`'s; any other is dropped, and its row opens nothing of its own.
  public static func read(_ data: Data, at readAt: Date, cockpit: URL?) throws -> LarryToday {
    guard let wire = try? JSONDecoder().decode(Wire.self, from: data) else { throw ReadError.shape }
    let hosts = Set([CockpitPage.host, cockpit?.host?.lowercased()].compactMap { $0 })
    func link(_ raw: String?) -> URL? {
      guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
        let url = URL(string: raw), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
        let host = url.host?.lowercased(), hosts.contains(host)
      else { return nil }
      return url
    }
    let top = wire.top.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }.prefix(topLimit)
    let asks = wire.asks.prefix(askLimit).enumerated().map { index, row -> Ask in
      let title = row.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let url = link(row.url)
      return Ask(title: title.isEmpty ? "Decision" : title, thread: url.flatMap(threadKey), url: url, index: index)
    }
    let raw = wire.body
    let body = Body(
      weightLb: raw.weightLb, weightDate: raw.weightDate, goalLb: raw.goalLb, goalBy: raw.goalBy,
      lastWorkout: raw.lastWorkout, daysSinceWorkout: raw.daysSinceWorkout.flatMap { Int(exactly: $0.rounded()) })
    return LarryToday(
      top: Array(top), asks: asks, body: body, prioritiesURL: link(wire.prioritiesURL),
      inboxURL: link(wire.inboxURL), readAt: readAt)
  }

  /// The feed as sent. `top` and `asks` must be lists; everything else, and every item, is read leniently: a field of
  /// another type, null or an empty string counts as not given.
  private struct Wire: Decodable {
    struct Row: Decodable {
      var title: String?
      var url: String?
      enum CodingKeys: String, CodingKey { case title, url }
      init(from decoder: Decoder) throws {
        let row = try? decoder.container(keyedBy: CodingKeys.self)
        title = row?.lenient(String.self, .title)
        url = row?.lenient(String.self, .url)
      }
    }
    struct Body: Decodable {
      var weightLb, goalLb, daysSinceWorkout: Double?
      var weightDate, goalBy, lastWorkout: String?
      enum CodingKeys: String, CodingKey {
        case weightLb = "weight_lb"
        case goalLb = "goal_lb"
        case daysSinceWorkout = "days_since_workout"
        case weightDate = "weight_date"
        case goalBy = "goal_by"
        case lastWorkout = "last_workout"
      }
      init() {}
      init(from decoder: Decoder) throws {
        guard let body = try? decoder.container(keyedBy: CodingKeys.self) else { return }
        weightLb = body.lenient(Double.self, .weightLb)
        goalLb = body.lenient(Double.self, .goalLb)
        daysSinceWorkout = body.lenient(Double.self, .daysSinceWorkout)
        weightDate = body.lenient(String.self, .weightDate)
        goalBy = body.lenient(String.self, .goalBy)
        lastWorkout = body.lenient(String.self, .lastWorkout)
      }
    }
    var top: [String?]
    var asks: [Row]
    var body: Body
    var prioritiesURL, inboxURL: String?
    enum CodingKeys: String, CodingKey {
      case top, asks, body
      case prioritiesURL = "priorities_url"
      case inboxURL = "inbox_url"
    }
    init(from decoder: Decoder) throws {
      let feed = try decoder.container(keyedBy: CodingKeys.self)
      top = try feed.decode([Lenient<String>].self, forKey: .top).map(\.value)
      asks = try feed.decode([Row].self, forKey: .asks)
      body = (try? feed.decodeIfPresent(Body.self, forKey: .body)) ?? Body()
      prioritiesURL = feed.lenient(String.self, .prioritiesURL)
      inboxURL = feed.lenient(String.self, .inboxURL)
    }
  }

  /// One item of a list, of the type asked for, or nil for anything else.
  private struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? decoder.singleValueContainer().decode(T.self) }
  }

  /// The thread a Cockpit link names: `<cockpit>/#thread/<key>`.
  static func threadKey(_ url: URL) -> String? {
    guard url.path.isEmpty || url.path == "/", let fragment = url.fragment, fragment.hasPrefix("thread/") else {
      return nil
    }
    let raw = String(fragment.dropFirst("thread/".count))
    let key = raw.removingPercentEncoding ?? raw
    guard !key.isEmpty, !key.contains("/"), !key.contains(where: \.isWhitespace) else { return nil }
    return key
  }

  // MARK: What the widget draws

  /// The count of decisions waiting, or a dash before any reading.
  public static func countText(_ reading: LarryToday?) -> String { reading.map { String($0.asks.count) } ?? "–" }

  /// "2 decisions", "1 decision", or "– decisions" before any reading.
  public static func decisionsText(_ reading: LarryToday?) -> String {
    guard let reading else { return "– decisions" }
    return count(reading.asks.count, "decision")
  }

  public var weightText: String { body.weightLb.map { "\(Int($0.rounded())) lb" } ?? "–" }

  public var weightLabel: String {
    guard let goal = body.goalLb else { return "Weight" }
    let shown = goal.rounded() == goal ? String(Int(goal)) : String(goal)
    return "Weight, goal \(shown)"
  }

  /// Days since the last workout on `now`'s local day: counted from the workout's date, so a reading from yesterday
  /// says one more today; the Cockpit's own count when it gave no date.
  public func daysSinceWorkout(now: Date, calendar: Calendar = .current) -> Int? {
    if let day = body.lastWorkout.flatMap({ Self.localDay($0, calendar: calendar) }) {
      let days = calendar.dateComponents([.day], from: day, to: calendar.startOfDay(for: now)).day
      return days.map { max(0, $0) }
    }
    return body.daysSinceWorkout
  }

  public func workoutText(now: Date, calendar: Calendar = .current) -> String {
    daysSinceWorkout(now: now, calendar: calendar).map { Self.count($0, "day") } ?? "–"
  }

  public func isOld(now: Date) -> Bool { now.timeIntervalSince(readAt) > Self.oldAfter }

  static func count(_ n: Int, _ one: String) -> String { "\(n) \(n == 1 ? one : one + "s")" }

  private static func localDay(_ text: String, calendar: Calendar) -> Date? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }

  // MARK: Where it asks

  /// Where a simulator's app leaves the Cockpit it was given (GRABBER_CHAT_URL), the share card's key: an extension
  /// gets no launch hooks.
  public static let simulatorCockpitKey = "share_card_cockpit"
  public static let feedPath = "/widget/larry.json"

  /// The Cockpit the widget asks: Igor's own, but on a simulator only the one its last launch was given, and none
  /// without one, so a test run never reads the real plan.
  public static func cockpit(simulator: Bool, left: String?) -> URL? {
    guard simulator else { return URL(string: CockpitPage.url) }
    guard let left = left?.trimmingCharacters(in: .whitespacesAndNewlines), !left.isEmpty,
      let url = URL(string: left), url.host?.isEmpty == false, !(url.host ?? "").hasSuffix(".invalid")
    else { return nil }
    return url
  }

  public static func feedURL(cockpit: URL) -> URL? {
    var text = cockpit.absoluteString
    while text.hasSuffix("/") { text.removeLast() }
    return URL(string: text + feedPath)
  }

  // MARK: Where a tap goes

  /// A decision opens its card in Grabber, its chat a tap away, as the Larry widget's newest decision does; one whose
  /// link named no ask opens Decisions.
  public static func link(for ask: Ask) -> String {
    guard let id = ask.thread.flatMap(AskPush.validID) else { return decisionsLink }
    return AppLink.link(for: .larryWidget(.ask(id: id)))
  }

  /// The Inbox box, the count and the background: Decisions in Grabber.
  public static var decisionsLink: String { AppLink.link(for: .larryWidget(.decisions)) }

  /// A priority opens the priorities page; with none, Decisions. Grabber hands a Cockpit page on to Safari.
  public var prioritiesLink: String { prioritiesURL?.absoluteString ?? Self.decisionsLink }

  // MARK: The gallery's and the previews' made-up day

  public static func sample(at now: Date) -> LarryToday {
    LarryToday(
      top: ["Ship the widget", "Walk after lunch", "Call Mom"],
      asks: [
        Ask(title: "Lunch on Friday: where?", thread: "sample-1", url: nil, index: 0),
        Ask(title: "Which hotel for the trip?", thread: "sample-2", url: nil, index: 1),
      ],
      body: Body(weightLb: 185, goalLb: 180, goalBy: "Dec 31", daysSinceWorkout: 3), readAt: now)
  }

  // MARK: Kept in the App Group

  public func encoded() -> Data? { try? JSONEncoder().encode(self) }

  public static func decode(_ data: Data?) -> LarryToday? {
    data.flatMap { try? JSONDecoder().decode(LarryToday.self, from: $0) }
  }
}

extension KeyedDecodingContainer {
  /// The key's value when it is a `T` that isn't an empty string; nil when missing, null or of another type.
  fileprivate func lenient<T: Decodable>(_ type: T.Type, _ key: Key) -> T? {
    guard let value = try? decodeIfPresent(T.self, forKey: key) else { return nil }
    if let text = value as? String, text.isEmpty { return nil }
    return value
  }
}
