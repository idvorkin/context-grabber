//  Stories 2061–2070: the Larry today widget in every size, on the Lock Screen, before its first read and with its
//  private text hidden, drawn at each family's iPhone size (the iPad's for extra large) on offline data. Debug builds
//  only; `just render-preview native/App/Previews/LarryTodayPreviews.swift <out.png> <index>` renders one.

#if DEBUG
  import ContextCore
  import SwiftUI
  import WidgetKit

  private enum LarryTodayPreview {
    static let now = Date()

    static var day: LarryToday {
      LarryToday(
        top: ["Ship the Larry today widget", "Walk after lunch, before the 2 pm call", "Call Mom about Sunday"],
        asks: [
          .init(title: "Lunch on Friday: where?", thread: "igor2-88g.878", url: nil, index: 0),
          .init(
            title: "Which hotel for the New York trip, the one by the park or downtown?", thread: nil, url: nil,
            index: 1),
          .init(title: "Renew the profile now or on Monday?", thread: "igor2-88g.881", url: nil, index: 2),
        ],
        body: .init(weightLb: 185, goalLb: 180, goalBy: "Dec 31", lastWorkout: nil, daysSinceWorkout: 3),
        readAt: now.addingTimeInterval(-12 * 60))
    }

    /// The full screen's cap: three priorities and six decisions, every one long enough for two lines.
    static var full: LarryToday {
      let long = " — and a second clause long enough to wrap onto the next line"
      return LarryToday(
        top: day.top.map { $0 + long },
        asks: (0..<6).map { .init(title: "Decision \($0 + 1)\(long)", thread: nil, url: nil, index: $0) },
        body: day.body, readAt: day.readAt)
    }

    static var empty: LarryToday {
      LarryToday(top: [], asks: [], body: .init(), readAt: now.addingTimeInterval(-3 * 3600))
    }

    static func size(_ family: WidgetFamily) -> CGSize {
      switch family {
      case .systemSmall: CGSize(width: 170, height: 170)
      case .systemMedium: CGSize(width: 364, height: 170)
      case .systemLarge: CGSize(width: 364, height: 382)
      case .systemExtraLarge: CGSize(width: 715, height: 330)
      // Story 2070: the iPhone's full screen, as measured on the iPhone 17 simulator (iOS 27.3, 402 x 874).
      case .systemExtraLargePortrait: CGSize(width: 350, height: 566)
      case .accessoryRectangular: CGSize(width: 172, height: 76)
      case .accessoryCircular: CGSize(width: 76, height: 76)
      default: CGSize(width: 260, height: 26)
      }
    }

    @ViewBuilder static func widget(_ today: LarryToday?, _ family: WidgetFamily) -> some View {
      let home = !family.isAccessory
      LarryTodayView(today: today, now: now, family: family) {
        if home && family != .systemSmall {
          Image(systemName: "arrow.clockwise").font(.subheadline.weight(.semibold))
            .foregroundStyle(LarryTodayPalette.gray)
        }
      }
      .padding(home ? 16 : 6)
      .frame(width: size(family).width, height: size(family).height)
      .background(home ? AnyShapeStyle(LarryTodayPalette.ground) : AnyShapeStyle(Color.black.opacity(0.35)))
      .foregroundStyle(home ? AnyShapeStyle(LarryTodayPalette.ink) : AnyShapeStyle(Color.white))
      .clipShape(.rect(cornerRadius: home ? 22 : 12))
    }
  }

  extension WidgetFamily {
    fileprivate var isAccessory: Bool {
      self == .accessoryCircular || self == .accessoryRectangular || self == .accessoryInline
    }
  }

  #Preview("Larry today small") { LarryTodayPreview.widget(LarryTodayPreview.day, .systemSmall) }
  #Preview("Larry today medium") { LarryTodayPreview.widget(LarryTodayPreview.day, .systemMedium) }
  #Preview("Larry today large") { LarryTodayPreview.widget(LarryTodayPreview.day, .systemLarge) }
  #Preview("Larry today large dark") {
    LarryTodayPreview.widget(LarryTodayPreview.day, .systemLarge).preferredColorScheme(.dark)
  }
  #Preview("Larry today extra large") { LarryTodayPreview.widget(LarryTodayPreview.day, .systemExtraLarge) }
  #Preview("Larry today full screen") { LarryTodayPreview.widget(LarryTodayPreview.day, .systemExtraLargePortrait) }
  #Preview("Larry today full screen dark") {
    LarryTodayPreview.widget(LarryTodayPreview.day, .systemExtraLargePortrait).preferredColorScheme(.dark)
  }
  #Preview("Larry today full screen, nine long rows") {
    LarryTodayPreview.widget(LarryTodayPreview.full, .systemExtraLargePortrait)
  }
  #Preview("Larry today lock screen") {
    VStack(spacing: 12) {
      LarryTodayPreview.widget(LarryTodayPreview.day, .accessoryRectangular)
      LarryTodayPreview.widget(LarryTodayPreview.day, .accessoryCircular)
      LarryTodayPreview.widget(LarryTodayPreview.day, .accessoryInline)
    }
    .padding()
    .background(Color.indigo)
  }
  #Preview("Larry today redacted") {
    VStack(spacing: 12) {
      LarryTodayPreview.widget(LarryTodayPreview.day, .systemLarge)
      LarryTodayPreview.widget(LarryTodayPreview.day, .accessoryRectangular)
    }
    .redacted(reason: .privacy)
  }
  #Preview("Larry today before a read, and nothing waiting") {
    VStack(spacing: 12) {
      LarryTodayPreview.widget(nil, .systemMedium)
      LarryTodayPreview.widget(LarryTodayPreview.empty, .systemLarge)
    }
  }
#endif
