//  A local calendar day as the strip, the accessory log and the usage tile key it (YYYY-MM-DD), in ExtensionCore so the
//  widgets have it without the accessory log's database (plan 2026-12-14-extension-core-plan.md).

import Foundation

public enum LocalDayKey {
  /// Local calendar day (YYYY-MM-DD) for an instant.
  public static func of(_ date: Date, calendar: Calendar = .current) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }
}
