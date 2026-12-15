//  The daily strip's items (#236), apart from the strip's store so the widgets read them through ExtensionCore
//  (plan 2026-12-14-extension-core-plan.md).

public enum DailyItem: String, CaseIterable, Sendable {
  case gym, meditation, journal, balloons, magic

  public var isCounter: Bool { self == .balloons || self == .magic }
}
