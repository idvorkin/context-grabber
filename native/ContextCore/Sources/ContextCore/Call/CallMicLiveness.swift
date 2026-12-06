//  Bead context-grabber-el3k (story 1811): whether the call's microphone tap is delivering right now, read when the
//  bridge refuses a resume. A live tap lets the fresh call keep the running audio rather than start it again, which
//  iOS can refuse with the phone locked (#582). Liveness is the tap's own buffers, not what reached the bridge: during
//  the reconnect gap nothing is sent, yet a working tap keeps delivering.

/// The call audio's microphone, as the refusal path judges it.
public struct CallMicLiveness: Equatable, Sendable {
  /// A tap whose last buffer is older than this is not counted live (buffers come every 100 ms).
  public static let windowMs = 2_000.0

  public var engineRunning: Bool
  /// An audio interruption (a phone call, Siri) has the engine paused.
  public var interrupted: Bool
  /// How long since the tap's last buffer; nil when it has delivered none since it was armed.
  public var lastBufferAgeMs: Double?

  public init(engineRunning: Bool, interrupted: Bool, lastBufferAgeMs: Double?) {
    self.engineRunning = engineRunning
    self.interrupted = interrupted
    self.lastBufferAgeMs = lastBufferAgeMs
  }

  /// No engine at all: an audio layer that can't say is never live.
  public static let unknown = CallMicLiveness(engineRunning: false, interrupted: false, lastBufferAgeMs: nil)

  public var live: Bool { why == "live" }

  /// One word or phrase for the log: `live`, or what stopped it counting.
  public var why: String {
    if !engineRunning { return "engine stopped" }
    if interrupted { return "interrupted" }
    guard let age = lastBufferAgeMs else { return "no buffer" }
    return age <= Self.windowMs ? "live" : "last buffer too old"
  }

  public var fields: [String: Any] {
    [
      "engine_running": engineRunning, "interrupted": interrupted,
      "last_buffer_ms": lastBufferAgeMs.map { $0.rounded() } ?? -1, "why": why,
    ]
  }
}
