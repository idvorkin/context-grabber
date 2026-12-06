//  Bead context-grabber-4016: a reconnecting call's tries and its 90 s grace run on elapsed time. The wall clock jumps
//  when the phone's time is set or corrected, which would end a reconnect early or stretch it. `ContinuousClock` keeps
//  counting while the phone sleeps (`SuspendingClock` and `DispatchTime` stop), as the bridge's own 90 s does.

/// Milliseconds since this clock was made, for `CallScheduler.elapsed`.
public struct CallElapsedClock: Sendable {
  private let origin: ContinuousClock.Instant

  public init() { origin = ContinuousClock.now }

  public var ms: Double { Self.ms(origin.duration(to: ContinuousClock.now)) }

  static func ms(_ duration: Duration) -> Double {
    let parts = duration.components
    return Double(parts.seconds) * 1_000 + Double(parts.attoseconds) / 1e15
  }
}
