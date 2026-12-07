//  The app's one Live Activity (spec 2026-10-04-native-live-activity-design.md): the Gym Timer (story 106) and Box
//  breathing (story 166) each feed it what their card should say — ContextCore's `LiveActivityContent` — whenever
//  their state changes. It diffs on the content's key and talks to ActivityKit: a request when a session starts, a
//  push at each step, pause and resume, an end at the finish (shown a few minutes more), and an end at once on
//  RESET, Back or leaving the screen. One card at a time: a card for one screen ends the other's. Every request,
//  push and end is a `live_activity` event.
//
//  ActivityKit never runs on the clocks' path: the screens' 0.05-0.1 s clocks share the main actor, and a request on
//  a fresh launch stalled them for seconds (round-1 cues lost). Every call waits its turn on one chain, so the card
//  never moves backwards, and the ones that block (the launch sweep, the enabled check, the request) run off the main
//  actor.

import ActivityKit
import ContextCore
import Foundation

@MainActor
final class LiveActivityController {
  private let log: SessionLog
  /// The screen whose card is up, or asked for. Its next session is the only thing that asks again, so a card
  /// that could not start (Live Activities off, or the request refused) is said once per session and never
  /// requested from the background.
  private var kind: LiveActivityKind?
  /// The card itself, known only once the chain has run its request.
  private var activity: Activity<GrabberActivityAttributes>?
  /// Ended at the finish but still on the lock screen for a few minutes; RESET, Back, leaving or a new start take
  /// it down at once. `finishedKind` is known at once, the card once the chain has run its end.
  private var finishedKind: LiveActivityKind?
  private var finishedActivity: Activity<GrabberActivityAttributes>?
  private var lastKey: String?
  /// ActivityKit's work, one call after another.
  private var chain: Task<Void, Never>?
  /// How long a finished card stays on the lock screen.
  private static let finishedFor: TimeInterval = 4 * 60
  /// Stories 1801–1807: the call on the card while it shows (`LiveActivityCallTracker.showing`), and the screen's
  /// latest card, kept to draw beside it. With no call, nothing below changes what the screens' cards do.
  private var call: LiveActivityCall?
  private var callTracker = LiveActivityCallTracker()
  private var screen: Screen?
  private var callExpiry: Task<Void, Never>?

  private struct Screen {
    var state: GrabberActivityAttributes.ContentState
    var content: LiveActivityContent
    var kind: LiveActivityKind
    var staleAt: Date?
    var fields: [String: Any]
  }

  init(log: SessionLog) {
    self.log = log
  }

  /// A card left by a launch that was killed mid-session no longer counts true: the app calls this at launch,
  /// before any request, so every card up afterwards is this launch's.
  func endLeftovers() {
    let log = log
    enqueue {
      await Task.detached {
        let began = Date()
        let leftovers = Activity<GrabberActivityAttributes>.activities
        log.event("live_activity", ["action": "sweep", "count": leftovers.count, "ms": Self.ms(since: began)])
        for leftover in leftovers {
          await leftover.end(nil, dismissalPolicy: .immediate)
          log.event(
            "live_activity", ["action": "end", "reason": "leftover", "kind": leftover.attributes.kind, "ok": true])
        }
      }.value
    }
  }

  /// `kind`'s state changed: push its card if what it says changed. nil content ends `kind`'s card at once (only
  /// that screen's: the other screen's card is not this screen's to end). `stepEndsAt` is the exact end of the
  /// step on the wall clock, nil when paused or finished.
  func sync(_ content: LiveActivityContent?, kind: LiveActivityKind, stepEndsAt: Double?) {
    guard let content else {
      if call != nil, screen?.kind == kind {
        screen = nil
        applyWithCall()
        return
      }
      if self.kind == kind || finishedKind == kind { end(kind, reason: "reset") }
      return
    }
    let key = "\(kind.rawValue)|\(content.key)"
    guard key != lastKey else { return }
    lastKey = key
    let endsAt =
      stepEndsAt.map { Date(timeIntervalSince1970: $0) } ?? Date().addingTimeInterval(TimeInterval(content.secondsLeft))
    let state = GrabberActivityAttributes.ContentState(
      title: content.title, subtitle: content.subtitle, compactLabel: content.compactLabel,
      accent: content.accent.rawValue, endsAt: endsAt, stepSeconds: content.stepSeconds,
      secondsLeft: content.secondsLeft, paused: content.paused, finished: content.finished,
      screenKind: kind.rawValue)
    // A running card goes stale a minute after its step should have ended: the app has stopped moving it.
    let staleAt = content.paused || content.finished ? nil : endsAt.addingTimeInterval(60)
    let fields: [String: Any] = [
      "kind": kind.rawValue, "title": content.title, "subtitle": content.subtitle, "seconds": content.secondsLeft,
    ]
    screen = Screen(state: state, content: content, kind: kind, staleAt: staleAt, fields: fields)
    if call != nil {
      applyWithCall()
      return
    }

    if let current = self.kind, current != kind {
      // The other screen's card: one at a time.
      self.kind = nil
      endCurrent(reason: "replaced", kind: current)
    }
    guard self.kind == kind else {
      if content.finished { return }  // finished before a card was ever shown: nothing to say "done" on
      self.kind = kind
      start(state, kind: kind, staleAt: staleAt, fields: fields)
      return
    }
    if content.finished {
      endFinished(state, kind: kind, fields: fields)
      return
    }
    enqueue {
      guard let activity = self.activity else { return }  // the card never started: nothing to push
      await activity.update(ActivityContent(state: state, staleDate: staleAt))
      // Swiped off the lock screen, or ended by iOS: the push went nowhere.
      let live = activity.activityState == .active
      var event = fields.merging(["action": "update", "ok": live]) { $1 }
      if !live { event["message"] = "activity is \(activity.activityState)" }
      self.log.event("live_activity", event)
    }
  }

  /// The finish: the card says so and stays on the lock screen a few minutes more.
  private func endFinished(
    _ state: GrabberActivityAttributes.ContentState, kind: LiveActivityKind, fields: [String: Any]
  ) {
    self.kind = nil
    finishedKind = kind
    enqueue {
      guard let activity = self.activity else { return }
      self.activity = nil
      self.finishedActivity = activity
      await activity.end(
        ActivityContent(state: state, staleDate: nil),
        dismissalPolicy: .after(Date().addingTimeInterval(Self.finishedFor)))
      self.log.event("live_activity", fields.merging(["action": "end", "reason": "finished", "ok": true]) { $1 })
    }
  }

  /// RESET, Back, or leaving the screen: `kind`'s card goes now, finished or not.
  func end(_ kind: LiveActivityKind, reason: String) {
    if screen?.kind == kind { screen = nil }
    if call != nil, self.kind != nil {
      // The call keeps the card: it is updated to the call alone, never ended and asked for again.
      if finishedKind == kind { dismissFinished(reason: reason) }
      applyWithCall()
      return
    }
    if finishedKind == kind { dismissFinished(reason: reason) }
    guard self.kind == kind else { return }
    lastKey = nil
    self.kind = nil
    endCurrent(reason: reason, kind: kind)
  }

  /// The request, after any finished card still on show is taken down (a new start replaces it). Nothing here
  /// waits for it: the clock and the first cue are already going.
  private func start(
    _ state: GrabberActivityAttributes.ContentState, kind: LiveActivityKind, staleAt: Date?, fields: [String: Any]
  ) {
    dismissFinished(reason: "restart")
    let log = log
    enqueue {
      let started = await Task.detached { () -> Activity<GrabberActivityAttributes>? in
        let askedAt = Date()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
          log.event(
            "live_activity",
            [
              "action": "unavailable", "kind": kind.rawValue, "message": "Live Activities are off for this app",
              "ms": Self.ms(since: askedAt),
            ])
          return nil
        }
        let requestedAt = Date()
        do {
          let activity = try Activity.request(
            attributes: GrabberActivityAttributes(kind: kind.rawValue),
            content: ActivityContent(state: state, staleDate: staleAt), pushType: nil)
          log.event(
            "live_activity",
            fields.merging(["action": "start", "ok": true, "id": activity.id, "ms": Self.ms(since: requestedAt)]) {
              $1
            })
          return activity
        } catch {
          log.event(
            "error",
            fields.merging([
              "where": "live_activity", "action": "start", "message": "\(error)", "ms": Self.ms(since: requestedAt),
            ]) { $1 })
          return nil
        }
      }.value
      // Ended or replaced while the request was in flight: that end is next on the chain and takes it down.
      if let started { self.activity = started }
    }
  }

  private nonisolated static func ms(since date: Date) -> Int { Int(Date().timeIntervalSince(date) * 1000) }

  /// The finished card, still on show, goes now.
  private func dismissFinished(reason: String) {
    guard let kind = finishedKind else { return }
    finishedKind = nil
    enqueue {
      guard let activity = self.finishedActivity else { return }
      self.finishedActivity = nil
      await activity.end(nil, dismissalPolicy: .immediate)
      self.log.event("live_activity", ["action": "dismiss", "reason": reason, "kind": kind.rawValue, "ok": true])
    }
  }

  private func endCurrent(reason: String, kind: LiveActivityKind) {
    enqueue {
      guard let activity = self.activity else { return }
      self.activity = nil
      await activity.end(nil, dismissalPolicy: .immediate)
      self.log.event("live_activity", ["action": "end", "reason": reason, "kind": kind.rawValue, "ok": true])
    }
  }

  // MARK: - The call (stories 1801–1807)

  /// Story 1814: a call that commits to the iPhone's call screen takes down any call card left from the last call at
  /// once, so the two never show together. A timer's or breathing's card stays as it is.
  func dismissCall() {
    callExpiry?.cancel()
    callTracker = LiveActivityCallTracker()
    guard call != nil || finishedKind == .call else { return }
    call = nil
    if finishedKind == .call { dismissFinished(reason: "iphone_call_screen") }
    applyWithCall()
  }

  /// The call changed: calling, live, muted, ended, failed or cancelled. An ending shows for a few seconds, then the
  /// card goes back to whatever is still running, or goes.
  func syncCall(_ tracker: LiveActivityCallTracker) {
    callTracker = tracker
    let had = call
    call = tracker.showing(now: Date().timeIntervalSince1970)
    callExpiry?.cancel()
    if let endedAt = call?.endedAt {
      let left = max(0, endedAt + LiveActivityCall.shownFor - Date().timeIntervalSince1970)
      callExpiry = Task { @MainActor [weak self] in
        try? await Task.sleep(for: .seconds(left))
        guard let self, !Task.isCancelled else { return }
        self.syncCall(self.callTracker)
      }
    }
    if had == nil, call == nil { return }
    applyWithCall()
  }

  /// The card as the call and the screen's latest card make it now (`LiveActivityPlan`).
  private func applyWithCall() {
    let callFields: [String: Any] = ["kind": "call", "call": call?.key ?? "none"]
    guard let plan = LiveActivityPlan.plan(screen: screen?.content, call: call) else {
      // Nothing left to show: a call-only card that ended is already on its way out; anything else goes now.
      lastKey = nil
      if let current = kind {
        kind = nil
        endCurrent(reason: "call_over", kind: current)
      }
      return
    }
    guard let call else {
      // The call is over and something still runs: its card as it is now.
      guard let screen else { return }
      lastKey = "\(screen.kind.rawValue)|\(screen.content.key)"
      if screen.content.finished {
        // It finished while the call had the card: its finish, as it would have had without the call.
        if kind != nil { endFinished(screen.state, kind: screen.kind, fields: screen.fields) }
        return
      }
      push(screen.state, kind: screen.kind, staleAt: screen.staleAt, fields: screen.fields)
      return
    }
    // The screen's own key still gates its repeats; the call's changes come through `syncCall`.
    lastKey = screen.map { "\($0.kind.rawValue)|\($0.content.key)" }
    let part = GrabberActivityAttributes.CallPart(
      id: call.id, title: call.title, detail: call.detail, connectedAt: Self.connectedAt(call), going: call.going)
    var state: GrabberActivityAttributes.ContentState
    var staleAt: Date?
    if plan.lock == .screen, let screen {
      state = screen.state
      staleAt = screen.staleAt
    } else {
      state = GrabberActivityAttributes.ContentState(
        title: call.title, subtitle: call.detail, compactLabel: "", accent: "green", endsAt: Date(), stepSeconds: 0,
        secondsLeft: 0, paused: false, finished: !call.going, screenKind: LiveActivityKind.call.rawValue)
    }
    state.call = part
    state.lockShowsCall = plan.lock == .call
    state.islandShowsCall = plan.island == .call
    let kind = screen?.kind ?? .call
    if screen == nil, !call.going {
      // A call-only card that ended: it says so, and iOS takes it down a few seconds later even if the app sleeps.
      endCallOnly(
        state, fields: callFields, at: (call.endedAt ?? Date().timeIntervalSince1970) + LiveActivityCall.shownFor)
      return
    }
    push(state, kind: kind, staleAt: staleAt, fields: callFields)
  }

  private static func connectedAt(_ call: LiveActivityCall) -> Date? {
    if case .live(let since) = call.phase { return Date(timeIntervalSince1970: since) }
    return nil
  }

  /// Updates the card that is up, or asks for one (the app is in front: a call is placed from it).
  private func push(
    _ state: GrabberActivityAttributes.ContentState, kind: LiveActivityKind, staleAt: Date?, fields: [String: Any]
  ) {
    guard self.kind != nil else {
      self.kind = kind
      start(state, kind: kind, staleAt: staleAt, fields: fields)
      return
    }
    self.kind = kind
    enqueue {
      guard let activity = self.activity else { return }
      await activity.update(ActivityContent(state: state, staleDate: staleAt))
      let live = activity.activityState == .active
      var event = fields.merging(["action": "update", "ok": live]) { $1 }
      if !live { event["message"] = "activity is \(activity.activityState)" }
      self.log.event("live_activity", event)
    }
  }

  private func endCallOnly(_ state: GrabberActivityAttributes.ContentState, fields: [String: Any], at: Double) {
    guard self.kind != nil else { return }
    kind = nil
    finishedKind = .call
    enqueue {
      guard let activity = self.activity else { return }
      self.activity = nil
      self.finishedActivity = activity
      await activity.end(
        ActivityContent(state: state, staleDate: nil),
        dismissalPolicy: .after(Date(timeIntervalSince1970: at)))
      self.log.event("live_activity", fields.merging(["action": "end", "reason": "call_ended", "ok": true]) { $1 })
    }
  }

  private func enqueue(_ work: @escaping @MainActor () async -> Void) {
    let previous = chain
    chain = Task { @MainActor in
      await previous?.value
      await work()
    }
  }
}
