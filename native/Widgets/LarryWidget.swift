//  Stories 1781–1787 (spec 2026-12-03-larry-widget-design.md): decisions and chats on the home screen, laid out like
//  the watch app. It draws what the app last read, with its age, and every tap is a link straight to what was tapped.

import ExtensionCore
import SwiftUI
import WidgetKit

struct LarryWidget: Widget {
  struct Entry: TimelineEntry {
    let date: Date
    let snapshot: LarryWidgetSnapshot
  }

  struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), snapshot: .sample(at: Date())) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
      // The gallery shows made-up chats, never Igor's.
      let now = Date()
      completion(Entry(date: now, snapshot: context.isPreview ? .sample(at: now) : LarryWidgetStore.read()))
    }

    /// Now, and again as a reading turns old; the app asks for a redraw when it reads something new.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
      let snapshot = LarryWidgetStore.read()
      let now = Date()
      let entries = ([now] + snapshot.turnsStale(after: now)).map { Entry(date: $0, snapshot: snapshot) }
      completion(Timeline(entries: entries, policy: .never))
    }
  }

  struct EntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
      LarryWidgetView(snapshot: entry.snapshot, now: entry.date, large: family == .systemLarge)
        .containerBackground(.background, for: .widget)
    }
  }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: LarryWidgetStore.kind, provider: Provider()) { EntryView(entry: $0) }
      .configurationDisplayName("Larry")
      .description("Decisions waiting, your recent chats and New chat.")
      .supportedFamilies([.systemMedium, .systemLarge])
  }
}

enum LarryWidgetLinks {
  static func url(_ target: LarryWidgetTarget) -> URL? { URL(string: AppLink.link(for: .larryWidget(target))) }
}

/// A row or button that opens `target`; with no link it only shows.
private struct Tap<Content: View>: View {
  let target: LarryWidgetTarget
  @ViewBuilder let content: () -> Content

  var body: some View {
    if let url = LarryWidgetLinks.url(target) { Link(destination: url, label: content) } else { content() }
  }
}

struct LarryWidgetView: View {
  let snapshot: LarryWidgetSnapshot
  let now: Date
  let large: Bool

  private var old: Bool { snapshot.isOld(now: now) }

  var body: some View {
    VStack(spacing: 6) {
      HStack(spacing: 6) {
        Tap(target: .newChat) {
          pill { Label("New chat", systemImage: "square.and.pencil") }
        }
        .accessibilityIdentifier("larry-new-chat")
        Tap(target: .decisions) {
          pill {
            HStack(spacing: 4) {
              Label("Decisions", systemImage: "checkmark.circle")
              Spacer(minLength: 2)
              Text(snapshot.countText(now: now, large: large)).foregroundStyle(.orange)
            }
          }
        }
        .accessibilityLabel("Decisions, \(spokenCount)")
        .accessibilityIdentifier("larry-decisions")
      }
      if large, let newest = snapshot.newest {
        Tap(target: .ask(id: newest.id)) {
          row {
            Image(systemName: "questionmark.bubble").foregroundStyle(.orange)
            Text(newest.title).font(.subheadline.weight(.semibold)).lineLimit(1)
            Spacer(minLength: 0)
          }
        }
        .accessibilityIdentifier("larry-newest")
      }
      chats
      Spacer(minLength: 0)
      age
    }
    .widgetURL(LarryWidgetLinks.url(.list))
  }

  private var spokenCount: String {
    let count = snapshot.countText(now: now, large: large)
    return count == "–" ? "not known" : count
  }

  @ViewBuilder private var chats: some View {
    if let chats = snapshot.chats {
      if chats.rows.isEmpty { Text("No chats yet").font(.footnote).foregroundStyle(.secondary) }
      ForEach(chats.rows.prefix(large ? LarryWidgetSnapshot.rowLimit : 2)) { chat in
        Tap(target: .chat(thread: chat.key)) { chatRow(chat) }
          .accessibilityIdentifier("larry-chat-\(chat.key)")
      }
    } else {
      Text("Open Grabber to load your chats").font(.footnote).foregroundStyle(.secondary)
    }
  }

  private func chatRow(_ chat: LarryWidgetSnapshot.Chat) -> some View {
    row {
      if chat.unread { Circle().fill(.blue).frame(width: 7, height: 7).accessibilityLabel("Unread") }
      VStack(alignment: .leading, spacing: 0) {
        Text(chat.title).font(.subheadline.weight(.semibold)).lineLimit(1)
        if large, let speaker = chat.speaker {
          Text(speaker).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
      }
      Spacer(minLength: 4)
      if let at = chat.lastAt {
        // Live: a widget isn't drawn again as a minute passes.
        Text(at, style: .relative).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
          .multilineTextAlignment(.trailing).frame(maxWidth: 90, alignment: .trailing)
      }
    }
  }

  @ViewBuilder private var age: some View {
    if let at = snapshot.readAt {
      Text("Read \(at, style: .relative) ago").font(.caption2).foregroundStyle(old ? Color.orange : .secondary)
        .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func pill(@ViewBuilder _ label: () -> some View) -> some View {
    label().font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
      .padding(.horizontal, 10)
      .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
      .background(.fill.secondary, in: .capsule)
  }

  private func row(@ViewBuilder _ content: () -> some View) -> some View {
    HStack(spacing: 6) { content() }
      .padding(.horizontal, 10)
      .frame(maxWidth: .infinity, minHeight: large ? 40 : 30, alignment: .leading)
      .background(.fill.tertiary, in: .rect(cornerRadius: 12))
  }
}
