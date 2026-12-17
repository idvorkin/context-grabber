import XCTest

@testable import ContextCore

/// Bead context-grabber-4gg7: AppModel's apply, settled and screenGone as of 27951d8ad, pinned through a real
/// `HomeStack.State` and a clock the test moves by hand. What runs, in what order, and the `links` `settled` line.
final class LinkRunnerTests: XCTestCase {
  typealias Screen = HomeStack.Screen

  /// The app around the runner: its stack, its openers (each present opens its screen, as the app's do), a clock
  /// and the waits it was asked to run, fired by hand.
  private final class FakeApp {
    var state: HomeStack.State
    var trace: [String] = []
    var logged: [[String: Any]] = []
    var clock: TimeInterval = 100
    var timers: [(ms: Int, fire: () -> Void)] = []

    init(_ up: [Screen]) { state = HomeStack.State(up) }

    lazy var runner = LinkRunner(
      ports: LinkRunner.Ports(
        showHomeWindow: { [unowned self] in self.trace.append("home window") },
        dismissed: { [unowned self] in self.trace.append("dismissed \($0.reportName)") },
        present: { [unowned self] route, from in
          self.trace.append("present \(route.name) from \(from)")
          if let screen = Screen(route: route) { self.state.open(screen) }
        },
        after: { [unowned self] ms, fire in
          self.trace.append("wait \(ms)")
          self.timers.append((ms, fire))
        },
        pending: { [unowned self] in self.state.pending },
        settle: { [unowned self] in self.state.settle(wait: $0) },
        gone: { [unowned self] in self.state.gone($0) },
        uptime: { [unowned self] in self.clock },
        log: { [unowned self] type, fields in
          XCTAssertEqual(type, "links")
          self.logged.append(fields)
          self.trace.append("log \(fields["via"] ?? "")")
        }))

    func link(_ route: AppRoute) {
      runner.apply(state.open(route, from: "link", ownWindow: false))
    }

    func fireTimers() {
      let running = timers
      timers = []
      for timer in running { timer.fire() }
    }
  }

  /// Each effect is carried out in the stack's order.
  func testEffectsRunInTheStacksOrder() {
    let app = FakeApp([])
    app.runner.apply([.showHomeWindow, .dismissed(.timer), .present(.today, from: "x")])
    XCTAssertEqual(app.trace, ["home window", "dismissed gym_timer", "present today from x"])
    XCTAssertTrue(app.runner.waitStarted.isEmpty)
  }

  /// A link over a cover closes it and waits; at the ceiling the line says what was still going, then the screen
  /// comes up.
  func testTheCeilingLogsWhatWasStillGoingThenPresents() {
    let app = FakeApp([.timer])
    app.link(.places)
    XCTAssertEqual(app.trace, ["home window", "dismissed gym_timer", "wait 700"])
    XCTAssertEqual(app.runner.waitStarted, [1: 100])
    app.clock = 100.7
    app.fireTimers()
    XCTAssertEqual(app.trace.suffix(2), ["log ceiling", "present places from link"])
    let line = app.logged[0]
    XCTAssertEqual(line["action"] as? String, "settled")
    XCTAssertEqual(line["route"] as? String, "places")
    XCTAssertEqual(line["ms"] as? Int, 700)
    XCTAssertEqual(line["going"] as? String, "gym_timer")
    XCTAssertNil(line["screen"])
    XCTAssertTrue(app.runner.waitStarted.isEmpty)
    XCTAssertTrue(app.state.isUp(.places))
  }

  /// Bead mzdf: the cover saying it has gone brings the screen up sooner, named on the line; the ceiling that
  /// follows finds nothing waiting and does nothing.
  func testGoneBringsTheScreenUpSoonerAndTheCeilingThenDoesNothing() {
    let app = FakeApp([.timer])
    app.link(.places)
    app.clock = 100.25
    app.runner.screenGone(.timer)
    XCTAssertEqual(app.trace.suffix(2), ["log gone", "present places from link"])
    XCTAssertEqual(app.logged[0]["screen"] as? String, "gym_timer")
    XCTAssertEqual(app.logged[0]["ms"] as? Int, 250)
    XCTAssertNil(app.logged[0]["going"])
    XCTAssertTrue(app.runner.waitStarted.isEmpty)
    let before = app.trace
    app.fireTimers()
    XCTAssertEqual(app.trace, before)
    XCTAssertEqual(app.logged.count, 1)
  }

  /// A gone for a screen the link didn't close changes nothing and keeps the wait's start.
  func testAGoneThatSettlesNothingKeepsTheWaitsStart() {
    let app = FakeApp([.timer])
    app.link(.places)
    app.runner.screenGone(.card)
    XCTAssertEqual(app.trace, ["home window", "dismissed gym_timer", "wait 700"])
    XCTAssertEqual(app.runner.waitStarted, [1: 100])
  }

  /// No link waiting: a screen going asks nothing of the stack.
  func testGoneWithNothingWaitingDoesNothing() {
    let app = FakeApp([])
    app.runner.screenGone(.timer)
    XCTAssertEqual(app.trace, [])
  }

  /// #818: a newer link that opens a screen drops the waiting one; its ceiling still clears the wait, and logs nothing.
  func testADroppedWaitsCeilingClearsItsStartSilently() {
    let app = FakeApp([.timer])
    app.link(.places)
    app.state.open(.today)  // a tile: the latest ask drops the waiting link
    app.fireTimers()
    XCTAssertEqual(app.logged.count, 0)
    XCTAssertTrue(app.runner.waitStarted.isEmpty)
    XCTAssertFalse(app.state.isUp(.places))
  }

  // MARK: LinkIntake

  func testAFileIsAnImportNamedByItsLastComponent() {
    let url = URL(fileURLWithPath: "/tmp/x/context-grabber.db")
    let intake = LinkIntake.classify(url)
    XCTAssertEqual(intake, .importFile)
    let fields = intake.fields(url)
    XCTAssertEqual(fields["url"] as? String, "file:context-grabber.db")
    XCTAssertEqual(fields["route"] as? String, "import")
    XCTAssertEqual(fields["ok"] as? Bool, true)
    XCTAssertEqual(fields["from"] as? String, "file")
  }

  /// Stories 1088-1089: Exercise Analyzer's answer, only in the app's own scheme; any other scheme routes.
  func testExerciseAnalyzersAnswerIsHeartRateOnlyInOurScheme() throws {
    let url = try XCTUnwrap(URL(string: "grabbernative://live-heart-rate/ok?action=start"))
    let intake = LinkIntake.classify(url)
    XCTAssertEqual(intake, .liveHeartRate(.ok(.start)))
    XCTAssertEqual(intake.fields(url)["route"] as? String, "live_heart_rate")
    XCTAssertEqual(intake.fields(url)["url"] as? String, url.absoluteString)
    let elsewhere = try XCTUnwrap(URL(string: "https://live-heart-rate/ok?action=start"))
    XCTAssertEqual(LinkIntake.classify(elsewhere), .route(AppLink.parse(elsewhere)))
  }

  func testALinkRoutesWithWhatWasUnderstood() throws {
    let url = try XCTUnwrap(URL(string: "grabbernative://places"))
    let intake = LinkIntake.classify(url)
    XCTAssertEqual(intake, .route(AppLink.parse(url)))
    XCTAssertEqual(intake.fields(url)["route"] as? String, "places")
    XCTAssertEqual(intake.fields(url)["ok"] as? Bool, true)
    XCTAssertEqual(intake.fields(url)["from"] as? String, "link")
    let unknown = try XCTUnwrap(URL(string: "grabbernative://nowhere-at-all"))
    XCTAssertEqual(LinkIntake.classify(unknown).fields(unknown)["ok"] as? Bool, false)
  }

  /// Story 2063: a Cockpit page, such as the priorities page a Larry today row links, goes on to Safari; a thread link
  /// and another site's page route as before.
  func testACockpitPageGoesOnToSafari() throws {
    let page = try XCTUnwrap(URL(string: "https://c-5004.squeaker-teeth.ts.net:8444/session/7d7f837c3898ed37"))
    XCTAssertEqual(LinkIntake.classify(page), .web(page))
    XCTAssertEqual(LinkIntake.classify(page).fields(page)["route"] as? String, "web")
    XCTAssertEqual(LinkIntake.classify(page).fields(page)["ok"] as? Bool, true)
    let thread = try XCTUnwrap(URL(string: "https://c-5004.squeaker-teeth.ts.net/#thread/igor2-88g.1"))
    XCTAssertEqual(LinkIntake.classify(thread), .route(AppLink.parse(thread)))
    let other = try XCTUnwrap(URL(string: "https://example.com/session/1"))
    XCTAssertEqual(LinkIntake.classify(other), .route(AppLink.parse(other)))
  }
}
