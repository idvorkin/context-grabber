//  Bead context-grabber-dev, #897, story 1837: a sentence that has shown *sent* for 8 seconds, with no new words and
//  the agent still without it, says *not heard yet*. The bridge sends nothing for a sentence it never got to the
//  agent, so the phone counts. The session runs every snapshot change through `settle` and then `follow`.

import Foundation

final class CallUnheardWatch {
  /// Igor's calls of 3–7 Dec 2026: of 149 sentences sent and then heard with no new words between, nine in ten were
  /// heard within 4.4 s and the slowest in 8.3 s (call screen spec, the live line).
  static let afterMs: Double = 8000

  private let scheduler: CallScheduler
  private let log: (String, [String: Any]) -> Void
  /// Asks the session to mark this row *not heard yet*.
  private let mark: (Int) -> Void
  /// The live row whose *sent* is being timed, since when (elapsed clock), and whether its mark showed.
  private var watched: (id: Int, since: Double, timer: CallTimer?, shown: Bool)?

  init(scheduler: CallScheduler, log: @escaping (String, [String: Any]) -> Void, mark: @escaping (Int) -> Void) {
    self.scheduler = scheduler
    self.log = log
    self.mark = mark
  }

  /// The mark lives only on a sent live line of a call that could have answered: anything else drops it.
  static func settle(_ s: inout CallSnapshot) {
    let canShow = s.isActive && !s.muted && !s.onHold && !s.reconnecting
    for i in s.captions.indices where s.captions[i].unheard {
      if !canShow || !s.captions[i].pending || !s.captions[i].sent { s.captions[i].unheard = false }
    }
  }

  /// Whether the mark may be set on `row` now: the same rule `settle` keeps.
  static func canMark(_ row: CaptionRow, in s: CallSnapshot) -> Bool {
    s.isActive && !s.muted && !s.onHold && !s.reconnecting && row.who == .igor && row.pending && row.sent
  }

  /// Starts the 8 seconds when the live line turns *sent*, and stops them when it stops being sent: new words, heard,
  /// settled, or the call gone. A sentence that ends heard is logged with its wait, and so is one whose mark showed.
  /// A mute, a hold or a reconnect stops the 8 seconds, and they start over when it ends.
  func follow(_ s: CallSnapshot) {
    let live = s.isActive ? s.captions.last { $0.who == .igor && $0.pending && $0.sent } : nil
    if let live, live.id == watched?.id {
      if !Self.canMark(live, in: s) {
        watched?.timer?.cancel()
        watched?.timer = nil
      } else if watched?.timer == nil, !live.unheard {
        arm(live.id)
      }
      return
    }
    if let w = watched {
      w.timer?.cancel()
      let row = s.captions.first { $0.id == w.id }
      let outcome = row?.heard == true ? "heard" : (row?.pending == true ? "spoke_again" : "settled")
      if outcome == "heard" || w.shown {
        log(
          "call_caption_wait",
          ["outcome": outcome, "waited_ms": (scheduler.elapsed - w.since).rounded(), "unheard_shown": w.shown])
      }
      watched = nil
    }
    guard let live else { return }
    watched = (live.id, scheduler.elapsed, nil, false)
    if Self.canMark(live, in: s) { arm(live.id) }
  }

  private func arm(_ id: Int) {
    watched?.timer = scheduler.after(Self.afterMs) { [weak self] in
      guard let self, self.watched?.id == id else { return }
      self.watched?.timer = nil
      self.mark(id)
    }
  }

  /// The session set the mark: the wait is logged when it ends.
  func shown(_ text: String) {
    guard let w = watched, !w.shown else { return }
    watched?.shown = true
    log("call_caption_unheard", ["text": text, "waited_ms": (scheduler.elapsed - w.since).rounded()])
  }
}
