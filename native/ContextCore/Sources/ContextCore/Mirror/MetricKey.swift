//  The Mirror's metrics (stories 003–005), apart from their configs and series so the widgets read them through
//  ExtensionCore (plan 2026-12-14-extension-core-plan.md); `MetricKey.config` is in Weekly.swift.

public enum MetricKey: String, CaseIterable, Sendable {
  case steps, heartRate, sleep, activeEnergy, walkingDistance, weight, meditation, hrv, restingHeartRate,
    exerciseMinutes, movement

  /// The ten series a grab and the export read (Movement is drawn from three of them).
  public static let series: [MetricKey] = [
    .steps, .heartRate, .sleep, .activeEnergy, .walkingDistance, .weight, .meditation, .hrv, .restingHeartRate,
    .exerciseMinutes,
  ]

  /// Heart-rate-shaped days (avg, range, quartiles) rather than one value a day.
  public var isRanged: Bool { self == .heartRate || self == .hrv || self == .restingHeartRate }
}
