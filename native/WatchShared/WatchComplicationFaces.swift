//  Stories 1755, 1756, 1761 and 2007–2009: what Grabber's complications draw, in each family. Compiled into the complications and the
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

/// The Smart Stack's card (stories 2007–2009): the top decision and its recommended option, and how old they are.
struct TopDecisionFace: View {
  let glance: WatchGlance?
  let now: Date

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      switch WatchDecisionCard(glance, at: now) {
      case .unknown:
        Text("Decisions").font(.headline)
        Text("Open Grabber to check").font(.footnote).foregroundStyle(.secondary)
      case .none:
        Text("No decisions waiting").font(.headline)
        age("Checked ")
      case .waiting(let count, let top):
        if let top {
          HStack(spacing: 4) {
            Text(count == 1 ? "Decision" : "1 of \(count)").widgetAccentable()
            age("")
          }
          .font(.caption2).layoutPriority(1)
          // At the Smart Stack's 80 pt height the option leaves the title one line; without one it gets more.
          Text(top.title).font(.headline).lineLimit(top.recommended == nil ? 3 : 2).privacySensitive()
          if let recommended = top.recommended {
            Label(recommended, systemImage: "star.fill").font(.footnote).lineLimit(1).privacySensitive()
              .layoutPriority(1)
          }
        } else {
          Text(WatchGlance.line(glance)).font(.headline).widgetAccentable()
          age("Checked ")
        }
      case .old(let count, let title):
        age("As of ").foregroundStyle(.orange).layoutPriority(1)
        if let title {
          Text(title).font(.headline).lineLimit(2).privacySensitive()
        } else {
          Text(WatchGlance.line(glance)).font(.headline)
        }
        if title != nil, count > 1 { Text(WatchGlance.line(glance)).font(.caption2).foregroundStyle(.secondary) }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder private func age(_ lead: String) -> some View {
    if let at = glance?.countedAt {
      Text("\(lead)\(at, style: .relative) ago").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
    }
  }
}

#if DEBUG
  /// The launch hook's gallery: each complication in each family, at about its size on a 46 mm face.
  struct ComplicationGallery: View {
    /// `GRABBER_WATCH_GALLERY=cards`: the card current and old; `cards-empty`: none waiting and never counted.
    var cards: Cards? = nil

    enum Cards { case decision, empty }

    /// The launch hook's value: `1`, `cards` or `cards-empty`; nil for anything else.
    init?(hook: String?) {
      switch hook {
      case "1": cards = nil
      case "cards": cards = .decision
      case "cards-empty": cards = .empty
      default: return nil
      }
    }
    private let three = WatchGlance(decisions: 3, countedAt: Date().addingTimeInterval(-300))
    private let two = WatchGlance(.unread, count: 2, countedAt: Date().addingTimeInterval(-60))

    private func decisions(_ count: Int, minutesAgo: Double) -> WatchGlance {
      // A title near the card's limit, to see the recommended option survive it.
      let ask = WatchAsk(
        id: "igor2-88g.2001",
        title: "Ship the watch app with the next OTA, or wait for the Smart Stack card and the unread count to land first?",
        context: "", options: [WatchOption(key: "ship", label: "Ship it with the next OTA", mark: "Recommended")])
      return WatchGlance(
        asks: Array(repeating: ask, count: count), countedAt: Date().addingTimeInterval(-60 * minutesAgo))
    }

    /// At the Smart Stack's size on a 46 mm watch (194 × 80.5 pt, Apple's widget guidelines).
    private func card(_ glance: WatchGlance?) -> some View {
      TopDecisionFace(glance: glance, now: Date())
        .padding(.horizontal, 8).padding(.vertical, 4)
        .frame(width: 194, height: 80.5).background(.quaternary, in: .rect(cornerRadius: 12))
    }

    @ViewBuilder private func cards(_ which: Cards) -> some View {
      switch which {
      case .decision:
        card(decisions(3, minutesAgo: 5))
        card(decisions(3, minutesAgo: 150))
      case .empty:
        card(decisions(0, minutesAgo: 2))
        card(nil)
      }
    }

    private func round(_ face: some View) -> some View {
      face.frame(width: 44, height: 44).clipShape(.circle)
    }

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: 6) {
          if let cards { self.cards(cards) } else { faces }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
      }
      .accessibilityIdentifier("watch-complication-gallery")
    }

    @ViewBuilder private var faces: some View {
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
  }
#endif
