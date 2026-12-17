//  Stories 2061–2069 (spec 2026-12-16-larry-today-widget-design.md): Larry today, the day's top three, the decisions
//  waiting and the body figures, asked of the Cockpit by the widget itself about every half hour and on its refresh
//  button. Views in Shared/LarryTodayView.swift, the reading in Shared/LarryTodayStore.swift.

import AppIntents
import ExtensionCore
import SwiftUI
import WidgetKit

/// The refresh button: asks the Cockpit again without opening the app. WidgetKit reloads the timeline after it runs,
/// and the timeline does the asking.
struct RefreshLarryTodayIntent: AppIntent {
  static let title: LocalizedStringResource = "Refresh Larry today"
  static let description = IntentDescription("Asks the Cockpit for today's priorities and decisions again.")

  func perform() async throws -> some IntentResult { .result() }
}

struct LarryTodayWidget: Widget {
  struct Entry: TimelineEntry {
    let date: Date
    let today: LarryToday?
  }

  /// About every half hour; iOS picks the moments.
  static let every: TimeInterval = 30 * 60

  struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), today: .sample(at: Date())) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
      // The gallery shows a made-up day, never Igor's.
      let now = Date()
      completion(Entry(date: now, today: context.isPreview ? .sample(at: now) : LarryTodayStore.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
      Task {
        let today = await LarryTodayStore.refresh(from: "timeline")
        let now = Date()
        // A second entry at local midnight, so the days since the workout count on with the day.
        var dates = [now]
        if let midnight = Calendar.current.nextDate(
          after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime),
          midnight < now.addingTimeInterval(LarryTodayWidget.every)
        {
          dates.append(midnight)
        }
        let entries = dates.map { Entry(date: $0, today: today) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(LarryTodayWidget.every))))
      }
    }
  }

  struct EntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
      switch family {
      case .accessoryCircular, .accessoryRectangular, .accessoryInline:
        LarryTodayView(today: entry.today, now: entry.date, family: family) { EmptyView() }
          .widgetURL(URL(string: LarryToday.decisionsLink))
          .containerBackground(.clear, for: .widget)
      default:
        LarryTodayView(today: entry.today, now: entry.date, family: family) {
          if family != .systemSmall {
            // Never invalidatableContent() on this label: the tap would open the app instead (AGENTS.md).
            Button(intent: RefreshLarryTodayIntent()) {
              Image(systemName: "arrow.clockwise").font(.subheadline.weight(.semibold))
                .foregroundStyle(LarryTodayPalette.gray)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Refresh")
            .accessibilityIdentifier("larry-today-refresh")
          }
        }
        .containerBackground(LarryTodayPalette.ground, for: .widget)
      }
    }
  }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: LarryTodayStore.kind, provider: Provider()) { EntryView(entry: $0) }
      .configurationDisplayName("Larry today")
      .description("Today's top three, the decisions waiting, your weight and days since a workout.")
      .supportedFamilies([
        // The iPad's wide extra large, and (story 2070) the iPhone's full screen, the tall extra large of iOS 27.
        .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .systemExtraLargePortrait,
        .accessoryRectangular, .accessoryCircular, .accessoryInline,
      ])
  }
}
