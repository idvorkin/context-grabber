//  #1699, story 1808 (spec 2026-08-28-native-call-screen-design.md, *Larry's audio control panel*): the call's
//  microphones and outputs for the bridge, from the same roster as the devices menu.

import ContextCore

extension CallModel {
  /// The roster and the live route now, with the microphone picked for this call (nil: Automatic).
  func callDevices() -> CallDeviceList {
    CallDeviceList(snapshot: router.snapshot(), chosenInput: chosenInput)
  }

  /// Tells the bridge when the list, the live route or the pick changed; the same devices send nothing.
  func sendDevices(reason: String) {
    session.devicesChanged(callDevices(), reason: reason)
  }
}
