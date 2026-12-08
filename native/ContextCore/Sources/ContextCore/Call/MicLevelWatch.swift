//  Story 1823 (#1698): the first seconds of a call, and of each rebuild, re-arm or route change, one line a second:
//  how loud the mic was and how much of it was exact zeros. The five-second mic lines (MicSound) are too coarse to
//  show a mic that starts silent and when it came back.

import Foundation

public struct MicLevelWatch {
  /// How long a watch lasts after it starts.
  public static let windowMs = 10_000.0
  public static let secondMs = 1_000.0
  /// What a second of exact silence reads as, in dBFS; the five-second lines' peak uses the same.
  public static let silenceDb = -200.0

  private var why: String?
  private var openedAt = 0.0
  private var secondStartedAt = 0.0
  private var sumSquares = 0.0
  private var samples = 0
  private var zeros = 0
  private var peak: Float = 0
  private var buffers = 0

  public init() {}

  public var isOpen: Bool { why != nil }

  /// Starts 10 seconds of lines saying `why`; a second still open from an earlier watch is said first.
  public mutating func open(why: String, at now: Double) -> [[String: Any]] {
    let pending = flush()
    self.why = why
    openedAt = now
    startSecond(at: now)
    return pending.map { [$0] } ?? []
  }

  /// One mic buffer at `now`. Returns the lines for every second that ended before it.
  public mutating func add(_ buffer: [Float], at now: Double) -> [[String: Any]] {
    guard isOpen, !buffer.isEmpty else { return [] }
    var lines: [[String: Any]] = []
    if now - secondStartedAt >= Self.secondMs {
      if let line = flush() { lines.append(line) }
      // A gap with no buffers has no lines: the next second starts at this buffer.
      if now - openedAt >= Self.windowMs {
        why = nil
        return lines
      }
      startSecond(at: now)
    }
    for sample in buffer {
      let value = Double(sample)
      sumSquares += value * value
      if sample == 0 { zeros += 1 }
      peak = max(peak, abs(sample))
    }
    samples += buffer.count
    buffers += 1
    return lines
  }

  /// The call ended: the second in progress, if it had any buffers, and the watch closed.
  public mutating func close() -> [[String: Any]] {
    let pending = flush()
    why = nil
    return pending.map { [$0] } ?? []
  }

  /// The second in progress as a line, if it had any buffers; the watch stays where it was.
  private mutating func flush() -> [String: Any]? {
    guard let why, buffers > 0 else { return nil }
    // Counted from the watch's start, so a gap with no buffers shows as a skipped second.
    let second = Int(((secondStartedAt - openedAt) / Self.secondMs).rounded(.down)) + 1
    let rms = (sumSquares / Double(max(samples, 1))).squareRoot()
    let line: [String: Any] = [
      "action": "level", "why": why, "second": second,
      "rms_db": Self.db(rms), "peak_db": Self.db(Double(peak)),
      "zero_share": (Double(zeros) / Double(max(samples, 1)) * 100).rounded() / 100,
      "buffers": buffers,
    ]
    buffers = 0
    return line
  }

  private mutating func startSecond(at now: Double) {
    secondStartedAt = now
    sumSquares = 0
    samples = 0
    zeros = 0
    peak = 0
    buffers = 0
  }

  static func db(_ linear: Double) -> Double {
    guard linear > 0 else { return silenceDb }
    return (20 * log10(min(1, linear)) * 10).rounded() / 10
  }
}
