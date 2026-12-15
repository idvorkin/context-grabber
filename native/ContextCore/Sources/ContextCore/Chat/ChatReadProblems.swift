//  What the chat list and each thread show when the Cockpit can't be read (stories 1136, 1602, 1604–1606): the
//  problem under the list or over a thread, whether it is quiet (an outage, or the phone offline, files nothing of its
//  own), when the *Cockpit not answering* banner takes over, the list's retry, and the one report a long outage files.
//  The app's model reads and logs; this decides what shows.

import Foundation

public struct ChatReadProblems: Equatable, Sendable {
  public static let listFailure = "Could not read the chats from the Cockpit"
  public static let threadFailure = "Could not read this chat from the Cockpit"
  /// Where a list's report and a thread's say they came from.
  public static let listContext = "ChatListView.refresh"
  public static let threadContext = "ChatThreadView.load"

  /// Why the list could not be read; nil once it has been.
  public private(set) var listProblem: String?
  /// The list's problem came from an outage (or the phone offline): it files nothing.
  public private(set) var listQuiet = false
  /// Each thread's problem, and which of them are quiet.
  public private(set) var threadProblem: [String: String] = [:]
  public private(set) var threadQuiet: Set<String> = []
  private var outage = CockpitOutage()
  private var listDown = CockpitDown()
  private var threadDown: [String: CockpitDown] = [:]

  public init() {}

  /// What the list's and the threads' views read: the app redraws them when this changes, not for the outage's
  /// bookkeeping beside it.
  public struct Shown: Equatable, Sendable {
    let list: String?
    let listQuiet: Bool
    let threads: [String: String]
    let threadsQuiet: Set<String>
  }

  public var shown: Shown {
    Shown(list: listProblem, listQuiet: listQuiet, threads: threadProblem, threadsQuiet: threadQuiet)
  }

  /// An outage that has lasted long enough to report, once (story 1136).
  public struct OutageReport: Equatable, Sendable {
    /// The problem on screen when it was filed.
    public let problem: String
    /// The screen and operation: the list's refresh or a thread's read.
    public let context: String
    /// The thread, for a thread's read.
    public let thread: String?
    public let ms: Int64
    public let failures: Int

    /// The report's words: the problem and how long the Cockpit has been away.
    public var message: String {
      "\(problem) (the Cockpit has been away for \(ms / 60_000) minutes, \(failures) reads failed)"
    }
  }

  /// What a failed read asks of the app besides what the problem fields now hold.
  public struct Failure: Equatable, Sendable {
    /// The problem this failure would show (shown only when `shown`).
    public let problem: String
    /// It is on screen now: the list's or the thread's problem, or the down banner.
    public let shown: Bool
    /// The outage's one report, to file now (logged before anything else this failure logs).
    public let report: OutageReport?
    /// The list reads again in a while (story 1602); a thread's poll goes on by itself.
    public let retry: Bool
    /// The down banner's failures in a row so far (0 when the Cockpit isn't down).
    public let failures: Int
    /// A thread's problem changed: its error is logged once per spell, not on every poll.
    public let newProblem: Bool
  }

  /// The list reads again while its problem or the down banner holds (story 1602).
  public var listKeepsRetrying: Bool { listProblem != nil || listDown.since != nil }

  /// A list read landed: no problem, and any outage is over (its end, to log, when there was one).
  public mutating func listLanded(now: Int64) -> CockpitOutage.Ended? {
    let ended = outage.succeeded(now: now)
    listDown.answered(now: now)
    listQuiet = false
    listProblem = nil
    return ended
  }

  /// The list could not be read for a reason other than the Cockpit being down: the problem shows at once, and an
  /// outage (or the phone offline) reads again in a while.
  public mutating func listFailed(_ problem: String, kind: CockpitOutage.Kind, now: Int64) -> Failure {
    let (quiet, report) = readFailed(kind, problem: problem, context: Self.listContext, thread: nil, now: now)
    listQuiet = quiet
    listProblem = problem
    return Failure(
      problem: problem, shown: true, report: report, retry: kind != .other, failures: 0, newProblem: true)
  }

  /// Stories 1604–1606: the list's read found the Cockpit down. The banner, with the rows last read kept under it,
  /// shows at once on an empty list (`loaded` false), else at the second failure in a row; the list keeps reading.
  public mutating func listDown(_ how: String, loaded: Bool, now: Int64, timeZone: TimeZone) -> Failure {
    let shows = listDown.failed(how, loaded: loaded, now: now)
    let problem = listDown.problem(what: "reading the chats", timeZone: timeZone)
    let (quiet, report) = readFailed(.away, problem: problem, context: Self.listContext, thread: nil, now: now)
    if shows {
      listQuiet = quiet
      listProblem = problem
    }
    return Failure(
      problem: problem, shown: shows, report: report, retry: true, failures: listDown.failures, newProblem: shows)
  }

  /// A thread's read landed: its problem goes, and any outage is over.
  public mutating func threadLanded(_ key: String, now: Int64) -> CockpitOutage.Ended? {
    let ended = outage.succeeded(now: now)
    threadDown[key, default: CockpitDown()].answered(now: now)
    threadQuiet.remove(key)
    threadProblem[key] = nil
    return ended
  }

  /// A thread could not be read: its problem shows, quiet in an outage; a poll failing the same way again is no new
  /// problem, so its error is logged once per spell.
  public mutating func threadFailed(_ key: String, _ problem: String, kind: CockpitOutage.Kind, now: Int64)
    -> Failure
  {
    let (quiet, report) = readFailed(kind, problem: problem, context: Self.threadContext, thread: key, now: now)
    return threadShows(key, problem, quiet: quiet, report: report, failures: 0)
  }

  /// Stories 1604–1606: the thread's read found the Cockpit down. Its banner, the messages last read kept under it,
  /// shows at once on a thread never read (`loaded` false), else at the second failed poll in a row.
  public mutating func threadDown(_ key: String, _ how: String, loaded: Bool, now: Int64, timeZone: TimeZone)
    -> Failure
  {
    let shows = threadDown[key, default: CockpitDown()].failed(how, loaded: loaded, now: now)
    let failures = threadDown[key]?.failures ?? 0
    let problem = threadDown[key, default: CockpitDown()].problem(what: "reading this chat", timeZone: timeZone)
    let (quiet, report) = readFailed(.away, problem: problem, context: Self.threadContext, thread: key, now: now)
    guard shows else {
      return Failure(
        problem: problem, shown: false, report: report, retry: false, failures: failures, newProblem: false)
    }
    return threadShows(key, problem, quiet: quiet, report: report, failures: failures)
  }

  private mutating func threadShows(
    _ key: String, _ problem: String, quiet: Bool, report: OutageReport?, failures: Int
  ) -> Failure {
    if quiet { threadQuiet.insert(key) } else { threadQuiet.remove(key) }
    let changed = threadProblem[key] != problem
    threadProblem[key] = problem
    return Failure(
      problem: problem, shown: true, report: report, retry: false, failures: failures, newProblem: changed)
  }

  /// Story 1136: whether a problem from a `kind` failure files nothing (an outage, or the phone offline), and the
  /// outage's one report once it has lasted long enough.
  private mutating func readFailed(
    _ kind: CockpitOutage.Kind, problem: String, context: String, thread: String?, now: Int64
  ) -> (quiet: Bool, report: OutageReport?) {
    switch outage.failed(kind, now: now) {
    case .file: return (false, nil)
    case .quiet: return (true, nil)
    case .fileOutage(let ms, let failures):
      return (true, OutageReport(problem: problem, context: context, thread: thread, ms: ms, failures: failures))
    }
  }
}
