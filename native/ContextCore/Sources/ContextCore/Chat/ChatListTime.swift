import Foundation

/// #1577, story 1711: how long ago a thread's newest message was, in the fewest characters, for an iPhone's chat list
/// ("now", "4m", "20h", "3d", then the date). An iPad and the Mac keep the words ("20 hr. ago").
public enum ChatListTime {
  /// The compact time of `date` as seen at `now`, in `calendar`'s time zone. A date in the future (clocks disagree)
  /// reads "now".
  public static func compact(
    _ date: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current
  ) -> String {
    let seconds = now.timeIntervalSince(date)
    if seconds < 60 { return "now" }
    if seconds < 3600 { return "\(Int(seconds / 60))m" }
    if seconds < 86_400 { return "\(Int(seconds / 3600))h" }
    if seconds < 7 * 86_400 { return "\(Int(seconds / 86_400))d" }
    var style = Date.FormatStyle(timeZone: calendar.timeZone).month(.abbreviated).day().locale(locale)
    style.calendar = calendar
    let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
    return sameYear ? date.formatted(style) : date.formatted(style.year(.twoDigits))
  }
}
