//  The Live Activity as both sides see it (spec 2026-10-04-native-live-activity-design.md): compiled into the app
//  (which starts and moves it) and the widget extension (which draws it). One shape for every screen that has a
//  card; plain values only, so the extension needs nothing else from the app.

import ActivityKit
import Foundation

struct GrabberActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var title: String
    var subtitle: String
    var compactLabel: String
    /// A colour token: red / green / amber / white.
    var accent: String
    /// When the step ends; the countdown runs to it on the phone's clock. Unused when paused or finished.
    var endsAt: Date
    var stepSeconds: Int
    /// The still time shown when paused.
    var secondsLeft: Int
    var paused: Bool
    var finished: Bool
    /// Stories 1801–1807: the call, when one is on the card; which part draws the lock screen and which the island.
    /// Optional, so a card from an older build still reads.
    var call: CallPart?
    var lockShowsCall: Bool?
    var islandShowsCall: Bool?
    /// gymTimer / breathe / call: whose card this is now; the tap's link follows it. Optional, for an older card.
    var screenKind: String?
  }

  /// The call as the card draws it (`LiveActivityCall`).
  struct CallPart: Codable, Hashable {
    /// The call the card was made for: Hang up acts only on it (`LiveActivityCall.hangUp`).
    var id: String
    var title: String
    var detail: String
    /// While live: the timer counts up from here on the phone's clock.
    var connectedAt: Date?
    /// Calling or live: Hang up shows.
    var going: Bool
  }

  /// gymTimer / breathe / call: what the card was first asked for (`ContentState.screenKind` says whose it is now).
  var kind: String
}
