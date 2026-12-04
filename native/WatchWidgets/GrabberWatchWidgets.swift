//  Stories 1755–1761 (spec 2026-12-02-watch-app-design.md, *Complications*): Grabber's watch-face complications. They
//  can't reach the Cockpit: they show the count the watch app last kept in the App Group (pushed by the iPhone or read
//  by the watch), and a tap opens the app directly where it points.

import SwiftUI
import WatchRelayKit
import WidgetKit

@main
struct GrabberWatchWidgets: WidgetBundle {
  var body: some Widget {
    DecisionsComplication()
    UnreadComplication()
    NewChatComplication()
  }
}

/// A count (stories 1755, 1761): the decisions waiting, a tap opening *Decisions*; the unread chats, a tap opening
/// Chats.
enum CountComplication {
  static func kind(_ count: WatchGlance.Kind) -> String {
    count == .decisions ? "watch-decisions" : "watch-\(count.rawValue)"
  }

  struct Entry: TimelineEntry {
    let date: Date
    let glance: WatchGlance?
  }

  struct Provider: TimelineProvider {
    let count: WatchGlance.Kind

    private var kept: WatchGlance? { WatchGlance.read(count, from: UserDefaults(suiteName: WatchGlance.appGroup)) }

    func placeholder(in context: Context) -> Entry {
      Entry(date: Date(), glance: WatchGlance(count, count: 2, countedAt: Date()))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
      completion(context.isPreview ? placeholder(in: context) : Entry(date: Date(), glance: kept))
    }

    /// One entry: the watch app reloads the timeline whenever the count changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
      completion(Timeline(entries: [Entry(date: Date(), glance: kept)], policy: .never))
    }
  }

  struct EntryView: View {
    @Environment(\.widgetFamily) private var family
    let count: WatchGlance.Kind
    let entry: Entry

    var body: some View {
      CountFace(kind: count, glance: entry.glance, family: family)
        .widgetURL((count == .decisions ? WatchLink.decisions : WatchLink.chats).url)
        .containerBackground(.clear, for: .widget)
    }
  }

  static func configuration(_ count: WatchGlance.Kind) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind(count), provider: Provider(count: count)) {
      EntryView(count: count, entry: $0)
    }
    .configurationDisplayName(count == .decisions ? "Decisions" : "Unread")
    .description(
      count == .decisions
        ? "How many decisions wait for you in the Inbox." : "How many chats have a reply you haven't read.")
    .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
  }
}

struct DecisionsComplication: Widget {
  var body: some WidgetConfiguration { CountComplication.configuration(.decisions) }
}

struct UnreadComplication: Widget {
  var body: some WidgetConfiguration { CountComplication.configuration(.unread) }
}

/// *New chat* (story 1756): a tap opens the new-chat input, dictation first.
struct NewChatComplication: Widget {
  static let kind = "watch-new-chat"

  struct Entry: TimelineEntry { let date: Date }

  struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
      completion(Timeline(entries: [Entry(date: Date())], policy: .never))
    }
  }

  struct EntryView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
      NewChatFace(family: family)
        .widgetURL(WatchLink.newChat.url).containerBackground(.clear, for: .widget)
    }
  }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.kind, provider: Provider()) { _ in EntryView() }
      .configurationDisplayName("New chat")
      .description("Start a chat with Larry by speaking.")
      .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline])
  }
}

#if DEBUG
  #Preview("Decisions, round", as: .accessoryCircular) {
    DecisionsComplication()
  } timeline: {
    CountComplication.Entry(date: .now, glance: WatchGlance(decisions: 3, countedAt: .now))
    CountComplication.Entry(date: .now, glance: WatchGlance(decisions: 0, countedAt: .now))
    CountComplication.Entry(date: .now, glance: nil)
  }

  #Preview("Unread, round", as: .accessoryCircular) {
    UnreadComplication()
  } timeline: {
    CountComplication.Entry(date: .now, glance: WatchGlance(.unread, count: 2, countedAt: .now))
  }

  #Preview("Decisions, wide", as: .accessoryRectangular) {
    DecisionsComplication()
  } timeline: {
    CountComplication.Entry(date: .now, glance: WatchGlance(decisions: 3, countedAt: .now.addingTimeInterval(-300)))
  }

  #Preview("New chat", as: .accessoryCircular) {
    NewChatComplication()
  } timeline: {
    NewChatComplication.Entry(date: .now)
  }
#endif
