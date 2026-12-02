//  Stories 1755 and 1756: what Grabber's complications draw, in each family. Compiled into the complications and the
//  watch app, so the app's debug gallery (launch hook GRABBER_WATCH_GALLERY) shows the very views a face shows.

import SwiftUI
import WatchRelayKit
import WidgetKit

/// The decisions waiting (story 1755): a dash before any count, a check mark at none.
struct DecisionsFace: View {
  let glance: WatchGlance?
  let family: WidgetFamily

  var body: some View {
    let count = WatchGlance.count(glance)
    switch family {
    case .accessoryInline:
      Label(WatchGlance.line(glance), systemImage: "checkmark.circle")
    case .accessoryCorner:
      Image(systemName: "checkmark.circle").font(.title3)
        .widgetLabel(WatchGlance.line(glance))
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 0) {
        Text(count).font(.title2.bold()).widgetAccentable()
        Text(glance?.decisions == 1 ? "decision waiting" : "decisions waiting").font(.footnote)
        if let at = glance?.countedAt {
          Text("\(at, style: .relative) ago").font(.caption2).foregroundStyle(.secondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    default:
      ZStack {
        AccessoryWidgetBackground()
        if glance?.decisions == 0 {
          Image(systemName: "checkmark").font(.title3.bold())
        } else {
          VStack(spacing: -2) {
            Text(count).font(.title3.bold()).widgetAccentable()
            Image(systemName: "checkmark.circle").font(.caption2)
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

    private func round(_ face: some View) -> some View {
      face.frame(width: 44, height: 44).clipShape(.circle)
    }

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 6) {
            round(DecisionsFace(glance: three, family: .accessoryCircular))
            round(DecisionsFace(glance: WatchGlance(decisions: 0, countedAt: Date()), family: .accessoryCircular))
            round(DecisionsFace(glance: nil, family: .accessoryCircular))
            round(NewChatFace(family: .accessoryCircular))
          }
          DecisionsFace(glance: three, family: .accessoryRectangular)
          DecisionsFace(glance: three, family: .accessoryInline).font(.footnote)
          NewChatFace(family: .accessoryInline).font(.footnote)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
      }
      .accessibilityIdentifier("watch-complication-gallery")
    }
  }
#endif
