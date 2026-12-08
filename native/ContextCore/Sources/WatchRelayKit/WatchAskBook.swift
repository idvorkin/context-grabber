//  #1599, stories 1720, 1722, 1729–1734, 1741: the watch's copy of the open asks and of each ask screen. A read and a
//  tap each change only their own fields; only the latest read lands, and an answer drops the reads begun before it
//  came back.

/// What an ask's screen shows: the ask, or that it's finished (with the recorded answer when known); a line about the
/// last tap; why the last tap or the last read failed.
public struct WatchAskScreen: Equatable, Sendable {
  public var ask: WatchAsk?
  public var finished: Bool
  public var recorded: String?
  public var note: String?
  /// Why the last tap didn't go, until the next one.
  public var problem: String?
  /// Why the last read failed; *Retry* reads again (story 1734).
  public var readProblem: String?
  /// A snooze taken: the phone's "Snoozed until …" (story 2041).
  public var snoozed: String?
  public var loading = false
  public var sending = false

  public init(
    ask: WatchAsk? = nil, finished: Bool = false, recorded: String? = nil, note: String? = nil, problem: String? = nil,
    readProblem: String? = nil
  ) {
    self.ask = ask
    self.finished = finished
    self.recorded = recorded
    self.note = note
    self.problem = problem
    self.readProblem = readProblem
  }
}

public struct WatchAskBook: Sendable {
  /// The open asks, kept when a read fails, and why it did (story 1729).
  public private(set) var asks: [WatchAsk] = []
  public private(set) var problem: String?
  public private(set) var loaded = false
  private var screens: [String: WatchAskScreen] = [:]
  private var listRead = 0
  private var reads: [String: Int] = [:]

  public init() {}

  public func screen(_ id: String) -> WatchAskScreen {
    screens[id] ?? WatchAskScreen(ask: asks.first { $0.id == id })
  }

  // MARK: The list

  public mutating func startList() -> Int {
    listRead += 1
    return listRead
  }

  public mutating func landList(_ read: Int, _ routed: WatchRouted) {
    guard read == listRead else { return }
    switch routed.reply {
    case .asks(let rows):
      asks = rows
      problem = nil
      loaded = true
    case .failed(let why): problem = why
    case .unavailable: problem = routed.line
    default: problem = WatchAnswer.wrongLine
    }
  }

  // MARK: One ask

  /// A fresh visit: an earlier visit's lines go, and a listed ask shows as listed until it is read.
  public mutating func visit(_ id: String) {
    var screen = screen(id)
    guard !screen.sending else { return }
    screen.note = nil
    screen.problem = nil
    screen.readProblem = nil
    if let listed = asks.first(where: { $0.id == id }) {
      screen.ask = listed
      screen.finished = false
      screen.recorded = nil
    }
    screens[id] = screen
  }

  public mutating func startRead(_ id: String) -> Int {
    reads[id, default: 0] += 1
    var screen = screen(id)
    screen.loading = true
    screens[id] = screen
    return reads[id, default: 0]
  }

  public mutating func landRead(_ id: String, _ read: Int, _ routed: WatchRouted) {
    guard read == reads[id] else { return }
    var screen = screen(id)
    screen.loading = false
    switch routed.reply {
    case .ask(_, .open(let ask)):
      if screen.finished { screen.note = nil }
      screen.ask = ask
      screen.finished = false
      screen.recorded = nil
      screen.snoozed = nil
      screen.readProblem = nil
      if let at = asks.firstIndex(where: { $0.id == id }) { asks[at] = ask }
    case .ask(_, .finished(let recorded)):
      screen.recorded = recorded ?? screen.recorded
      screen.readProblem = nil
      finish(id, &screen)
    case .failed(let why): screen.readProblem = why
    case .unavailable: screen.readProblem = routed.line
    default: screen.readProblem = WatchAnswer.wrongLine
    }
    screens[id] = screen
  }

  /// False while an answer to this ask is already on its way.
  public mutating func startAnswer(_ id: String) -> Bool {
    var screen = screen(id)
    guard !screen.sending else { return false }
    reads[id, default: 0] += 1
    screen.sending = true
    screen.loading = false
    screen.note = nil
    screen.problem = nil
    screen.readProblem = nil
    screens[id] = screen
    return true
  }

  /// True when the ask has to be read again: an unconfirmed answer, or a changed ask that came back without itself.
  public mutating func landAnswer(_ id: String, with option: WatchOption, _ routed: WatchRouted) -> Bool {
    landTap(id, routed, unconfirmed: WatchAnswer.unconfirmedLine) { answer, screen in
      guard case .done = answer else { return false }
      screen.recorded = option.label
      return true
    }
  }

  /// What one tap (an answer or a snooze, bead context-grabber-85wi) came to; `taken` shows a taken one on the screen
  /// and says whether the reply was one. True when the ask has to be read again: nothing certain came back, or a
  /// changed ask came back without itself.
  mutating func landTap(
    _ id: String, _ routed: WatchRouted, unconfirmed: String,
    taken: (WatchAnswer, inout WatchAskScreen) -> Bool
  ) -> Bool {
    reads[id, default: 0] += 1
    listRead += 1
    var screen = screen(id)
    screen.sending = false
    screen.loading = false
    var again = false
    if case .answered(_, let answer) = routed.reply, taken(answer, &screen) {
      finish(id, &screen)
      screens[id] = screen
      return false
    }
    switch routed.reply {
    case .answered(_, .alreadyAnswered):
      screen.note = WatchAnswer.alreadyAnsweredLine
      finish(id, &screen)
    case .answered(_, .changed(let fresh)):
      screen.note = WatchAnswer.changedLine
      if let fresh {
        screen.ask = fresh
        screen.finished = false
        if let at = asks.firstIndex(where: { $0.id == id }) { asks[at] = fresh }
      } else {
        again = true
      }
    case .answered(_, .refused(let why)), .failed(let why): screen.problem = why
    case .unavailable(.noReply):
      screen.note = unconfirmed
      again = true
    case .unavailable: screen.problem = (routed.line ?? "Can't reach your iPhone") + " — not sent"
    default:
      screen.note = unconfirmed
      again = true
    }
    screens[id] = screen
    return again
  }

  private mutating func finish(_ id: String, _ screen: inout WatchAskScreen) {
    screen.finished = true
    listRead += 1
    asks.removeAll { $0.id == id }
  }
}
