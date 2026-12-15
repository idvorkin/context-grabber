//  Which screen a Live Activity is for and its colour (spec 2026-10-04-native-live-activity-design.md), apart from
//  `LiveActivityContent`, which builds the card from the timer and breathing engines: the widget extension reads
//  these alone, through ExtensionCore (plan 2026-12-14-extension-core-plan.md).

import Foundation

public enum LiveActivityKind: String, Equatable, Sendable {
  case gymTimer, breathe
  /// Stories 1801–1807: a card that holds only a call (`LiveActivityCall`), nothing else running.
  case call
}

/// Colour tokens; the widget extension turns them into colours.
public enum LiveActivityAccent: String, Equatable, Sendable {
  case red, green, amber, white
}
