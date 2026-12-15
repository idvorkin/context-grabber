//  A span of time in JavaScript milliseconds, apart from Health's readings so breathing's mindful span is in
//  ExtensionCore with the breathing link (plan 2026-12-14-extension-core-plan.md).

/// A mindful session: only its span counts.
public struct TimeSpan: Equatable, Sendable {
  public var start: Double
  public var end: Double
  public init(start: Double, end: Double) {
    self.start = start
    self.end = end
  }
}
