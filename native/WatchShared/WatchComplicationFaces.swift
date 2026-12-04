//  Stories 1755, 1756 and 1761: what Grabber's complications draw, in each family. Compiled into the complications and the
//  watch app, so the app's debug gallery (launch hook GRABBER_WATCH_GALLERY) shows the very views a face shows.

import SwiftUI
import WatchRelayKit
import WidgetKit

/// A count on the face (stories 1755, 1761): a dash before any count, a check mark at none.
struct CountFace: View {
  let kind: WatchGlance.Kind
  let glance: WatchGlance?
  let family: WidgetFamily

  private var icon: String { kind == .decisions ? "checkmark.circle" : "bubble.left" }

  var body: some View {
    let count = WatchGlance.count(glance)
    switch family {
    case .accessoryInline:
      Label(WatchGlance.line(glance, kind), systemImage: icon)
    case .accessoryCorner:
      Image(systemName: icon).font(.title3)
        .widgetLabel(WatchGlance.line(glance, kind))
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 0) {
        Text(count).font(.title2.bold()).widgetAccentable()
        Text(WatchGlance.caption(glance, kind)).font(.footnote)
        if let at = glance?.countedAt {
          Text("\(at, style: .relative) ago").font(.caption2).foregroundStyle(.secondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    default:
      ZStack {
        AccessoryWidgetBackground()
        if glance?.count == 0 {
          Image(systemName: "checkmark").font(.title3.bold())
        } else {
          VStack(spacing: -2) {
            Text(count).font(.title3.bold()).widgetAccentable()
            Image(systemName: icon).font(.caption2)
          }
        }
      }
    }
  }
}

/// *New chat* (story 1756): a compose mark.
struct NewChatFace: View {
  let family: WidgetFamily

  var body: some View {
    switch family {
    case .accessoryInline:
      Label("New chat", systemImage: "square.and.pencil")
    case .accessoryCorner:
      Image(systemName: "square.and.pencil").font(.title3).widgetLabel("New chat")
    default:
      ZStack {
        AccessoryWidgetBackground()
        Image(systemName: "square.and.pencil").font(.title3).widgetAccentable()
      }
    }
  }
}

#if DEBUG
  /// The launch hook's gallery: each complication in each family, at about its size on a 46 mm face.
  struct ComplicationGallery: View {
    private let three = WatchGlance(decisions: 3, countedAt: Date().addingTimeInterval(-300))
    private let two = WatchGlance(.unread, count: 2, countedAt: Date().addingTimeInterval(-60))

    private func round(_ face: some View) -> some View {
      face.frame(width: 44, height: 44).clipShape(.circle)
    }

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 6) {
            round(CountFace(kind: .decisions, glance: three, family: .accessoryCircular))
            round(CountFace(kind: .unread, glance: two, family: .accessoryCircular))
            round(CountFace(kind: .unread, glance: nil, family: .accessoryCircular))
            round(NewChatFace(family: .accessoryCircular))
          }
          CountFace(kind: .unread, glance: two, family: .accessoryRectangular)
          CountFace(kind: .decisions, glance: three, family: .accessoryInline).font(.footnote)
          CountFace(kind: .unread, glance: two, family: .accessoryInline).font(.footnote)
          NewChatFace(family: .accessoryInline).font(.footnote)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
      }
      .accessibilityIdentifier("watch-complication-gallery")
    }
  }
#endif
