//  Bead context-grabber-t9yb (story 958): playback's frame ticker. It runs only while playback plays: each tick answers
//  whether to go on, and one that says no ends the loop, so a paused playback, or one at its end, wakes nothing until
//  Play starts it again. Spec: the whiteboard design, *Playing a board back, as Notability does*.

// BoardCore builds for wasm with FoundationEssentials alone: a plain Foundation import there makes Foundation's and
// FoundationEssentials' members ambiguous across the whole module (main 4d92b0cec, 2026-12-09).
#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

@MainActor
public final class BoardPlaybackTicker {
  /// Whether the loop is going.
  public private(set) var isRunning = false
  private var task: Task<Void, Never>?
  private let interval: Duration
  private let sleep: @Sendable (Duration) async -> Void

  /// `interval` between ticks (33 ms is about 30 a second); `sleep` is swapped in tests.
  public init(
    interval: Duration = .milliseconds(33),
    sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
  ) {
    self.interval = interval
    self.sleep = sleep
  }

  /// Ticks `tick` with the seconds since the last tick until it answers false or `stop()`. A ticker already going is
  /// left alone, so every Play can call this.
  public func start(_ tick: @escaping @MainActor (TimeInterval) -> Bool) {
    guard task == nil else { return }
    isRunning = true
    task = Task { [weak self, interval, sleep] in
      var last = ContinuousClock.now
      while !Task.isCancelled {
        await sleep(interval)
        guard !Task.isCancelled, let self else { return }
        let now = ContinuousClock.now
        let seconds = (now - last) / .seconds(1)
        last = now
        if !tick(seconds) { break }
      }
      self?.ended()
    }
  }

  /// Ends the loop now (playback closed).
  public func stop() {
    task?.cancel()
    ended()
  }

  private func ended() {
    task = nil
    isRunning = false
  }
}
