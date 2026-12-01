//  #1574, story 088: after a route change, does the microphone's tap still match the input it listens to?
//  A tap keeps the format it was armed with; a headset that takes over mid-call can run the input at another rate.

public struct MicTapFormat: Equatable, Sendable {
  public let rate: Double
  public let channels: Int

  public init(rate: Double, channels: Int) {
    self.rate = rate
    self.channels = channels
  }

  /// True when the input now runs at a format the armed tap was not built for. An input with no format yet
  /// (rate 0, mid-switch) is not judged: the next route change or re-arm says.
  public func isStale(against input: Self) -> Bool {
    guard input.rate > 0, input.channels > 0 else { return false }
    return input.rate != rate || input.channels != channels
  }
}
