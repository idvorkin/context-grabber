//  Stories 2061–2070 (spec 2026-12-16-larry-today-widget-design.md): how the Larry today widget looks in each size and
//  on the Lock Screen. Compiled into the widget extension, which draws it, and the app, whose previews show it. The
//  refresh button comes from the widget, since its intent runs there.

import ExtensionCore
import SwiftUI
import WidgetKit

/// The pink-and-plum palette of the Claude-app widget Larry made, light and dark.
enum LarryTodayPalette {
  static let ground = color(light: 0xFFBFDC, dark: 0x3E162B)
  static let well = color(light: 0xFFA3CF, dark: 0x53223B)
  static let ink = color(light: 0x331123, dark: 0xFFECF4)
  static let accent = color(light: 0x800953, dark: 0xFFA9D2)
  static let gray = ink.opacity(0.75)

  private static func color(light: UInt32, dark: UInt32) -> Color {
    Color(
      UIColor { traits in
        let hex = traits.userInterfaceStyle == .dark ? dark : light
        return UIColor(
          red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
          blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
      })
  }
}

struct LarryTodayView<Refresh: View>: View {
  let today: LarryToday?
  let now: Date
  let family: WidgetFamily
  @ViewBuilder let refresh: () -> Refresh

  private typealias P = LarryTodayPalette

  var body: some View {
    switch family {
    case .accessoryRectangular: rectangular
    case .accessoryCircular: circular
    case .accessoryInline: Text("\(LarryToday.decisionsText(today)) waiting")
    default: home.foregroundStyle(P.ink).tint(P.accent)
    }
  }

  // MARK: The Lock Screen

  private var rectangular: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Larry").font(.headline).lineLimit(1)
      Text(today.map { $0.top.first ?? "Nothing set today" } ?? "Today's plan, one moment")
        .font(.subheadline).lineLimit(2).privacySensitive()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityIdentifier("larry-today-rectangular")
  }

  private var circular: some View {
    VStack(spacing: 0) {
      Image(systemName: "questionmark").font(.subheadline.weight(.semibold))
      Text(LarryToday.countText(today)).font(.title3.bold()).lineLimit(1).minimumScaleFactor(0.6)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Decisions, \(spokenCount)")
  }

  // MARK: The home screen

  @ViewBuilder private var home: some View {
    if let today {
      switch family {
      case .systemSmall: small(today)
      case .systemMedium: list(today, heading: "Today, \(LarryToday.decisionsText(today))", rows: 4, lines: 1)
      default: big(today)
      }
    } else {
      VStack(alignment: .leading, spacing: 4) {
        Text("Larry").font(.headline)
        Spacer(minLength: 0)
        Text("Today's plan, one moment").font(.subheadline).foregroundStyle(P.gray).lineLimit(2)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .accessibilityIdentifier("larry-today-waiting")
    }
  }

  private func small(_ today: LarryToday) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("Decisions waiting").font(.subheadline).foregroundStyle(P.gray).lineLimit(1).minimumScaleFactor(0.8)
      Text(LarryToday.countText(today)).font(.system(size: 48, weight: .bold)).foregroundStyle(P.accent)
        .contentTransition(.numericText()).accessibilityIdentifier("larry-today-count")
      Spacer(minLength: 0)
      Text(today.top.first.map { "1. \($0)" } ?? "No plan yet").font(.footnote.weight(.semibold)).lineLimit(2)
        .privacySensitive()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .widgetURL(URL(string: LarryToday.decisionsLink))
  }

  private func big(_ today: LarryToday) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 16) {
        stat(today.weightLabel, today.weightText, id: "larry-today-weight", privateLabel: today.body.goalLb != nil)
        stat("Since workout", today.workoutText(now: now), id: "larry-today-workout")
        // The iPad's extra large is wide, not tall: the Inbox box sits beside the figures.
        if family == .systemExtraLarge { inbox(today) }
      }
      // Story 2070: the iPhone's full screen is tall: the Inbox box goes under the figures, and the list gets the
      // height that is left.
      if family == .systemExtraLargePortrait { inbox(today) }
      list(today, heading: "Today and decisions", rows: rows, lines: family == .systemExtraLarge ? 1 : 2)
      Text("Read \(today.readAt, style: .relative) ago").font(.caption2)
        .foregroundStyle(today.isOld(now: now) ? Color.orange : P.gray).lineLimit(1)
        .accessibilityIdentifier("larry-today-age")
    }
  }

  /// The list's rows in the big sizes: the iPhone's full screen has the height for about nine of two lines.
  private var rows: Int { family == .systemExtraLargePortrait ? 9 : 6 }

  private func inbox(_ today: LarryToday) -> some View {
    Link(destination: decisions) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Inbox").font(.subheadline).foregroundStyle(P.gray)
        Text("\(LarryToday.decisionsText(today)) waiting").font(.title3.bold()).foregroundStyle(P.accent)
      }
      .padding(12)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(P.well, in: .rect(cornerRadius: 16))
    }
    .accessibilityIdentifier("larry-today-inbox")
  }

  private func stat(_ label: String, _ value: String, id: String, privateLabel: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(label).font(.subheadline).foregroundStyle(P.gray).lineLimit(1).minimumScaleFactor(0.8)
        .privacySensitive(privateLabel)
      Text(value).font(.title.bold()).foregroundStyle(P.accent).lineLimit(1).minimumScaleFactor(0.7).privacySensitive()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(id)
  }

  /// The heading, then the top three numbered and the decisions, as many as `rows` fit.
  private func list(_ today: LarryToday, heading: String, rows: Int, lines: Int) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text(heading).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
        Spacer(minLength: 4)
        refresh()
      }
      if today.top.isEmpty && today.asks.isEmpty {
        Text("Nothing waiting").font(.subheadline.weight(.semibold))
        Text("No priorities or decisions").font(.footnote).foregroundStyle(P.gray)
      }
      let top = Array(today.top.prefix(rows).enumerated())
      ForEach(top, id: \.offset) { index, line in
        Link(destination: URL(string: today.prioritiesLink) ?? decisions) {
          row(lines: lines) {
            Text("\(index + 1)").font(.footnote.bold()).foregroundStyle(P.accent).frame(width: 18, alignment: .leading)
          } text: {
            Text(line).fontWeight(.semibold)
          }
        }
        .accessibilityIdentifier("larry-today-top-\(index + 1)")
      }
      ForEach(today.asks.prefix(max(0, rows - top.count))) { ask in
        Link(destination: URL(string: LarryToday.link(for: ask)) ?? decisions) {
          row(lines: lines) {
            Image(systemName: "questionmark.circle").font(.footnote.weight(.semibold)).foregroundStyle(P.accent)
              .frame(width: 18, alignment: .leading).accessibilityLabel("Decision")
          } text: {
            Text(ask.title)
          }
        }
        .accessibilityIdentifier("larry-today-ask-\(ask.index)")
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .widgetURL(decisions)
  }

  private func row(
    lines: Int, @ViewBuilder lead: () -> some View, @ViewBuilder text: () -> Text
  ) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      lead()
      text().font(.footnote).lineLimit(lines).multilineTextAlignment(.leading).privacySensitive()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private var decisions: URL {
    // swiftlint:disable:next force_unwrapping
    URL(string: LarryToday.decisionsLink)!  // a literal link, pinned by LarryTodayTests
  }

  private var spokenCount: String {
    let count = LarryToday.countText(today)
    return count == "–" ? "not known" : count
  }
}
