//  The words the Gym Timer's audio lines use for what iOS reports (context-grabber-42r), platform-free so they are
//  tested on the host. The route's reasons are AudioRouting.reasonName's.

import Foundation

public enum TimerAudioLog {
  /// Why iOS interrupted the session (AVAudioSession.InterruptionReason's raw value); an unknown one by its number.
  public static func interruptionReason(_ raw: UInt?) -> String {
    switch raw {
    case nil, 0: return "default"
    case 1: return "appWasSuspended"
    case 2: return "builtInMicMuted"
    case 4: return "routeDisconnected"
    case let raw?: return "\(raw)"
    }
  }

  /// The outputs a sound went to, by port type ("Speaker", "BluetoothA2DPOutput"), or "none".
  public static func route(_ portTypes: [String]) -> String {
    portTypes.isEmpty ? "none" : portTypes.joined(separator: ",")
  }

  /// A route change worth a `timer_route` line: not the category change every duck window makes.
  public static func logsRouteChange(_ raw: UInt) -> Bool { raw != 3 }
}
