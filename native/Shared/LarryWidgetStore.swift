//  Stories 1781–1787 (spec 2026-12-03-larry-widget-design.md): the Larry widget's reading in the App Group. Compiled
//  into the app, which writes it, and the widget extension, which draws it.

import ExtensionCore
import Foundation
import WidgetKit

enum LarryWidgetStore {
  static let kind = "LarryWidget"
  private static let key = "larry_widget"
  private static var defaults: UserDefaults? { UserDefaults(suiteName: UsageTileStore.group) }

  static func read() -> LarryWidgetSnapshot { LarryWidgetSnapshot.decode(defaults?.data(forKey: key)) ?? .init() }

  /// False when the App Group is not there (a build signed without it).
  static func write(_ snapshot: LarryWidgetSnapshot) -> Bool {
    guard let defaults else { return false }
    defaults.set(snapshot.encoded(), forKey: key)
    WidgetCenter.shared.reloadTimelines(ofKind: kind)
    return true
  }
}
