//  #1699, stories 1808 and 1822 (spec 2026-08-28-native-call-screen-design.md, *Larry's audio control panel*): the
//  call's microphones and outputs for the bridge, from the same roster as the devices menu, and the bridge's switch.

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

  /// Story 1822: the bridge asked for a microphone. It is a tap in the devices menu (`chooseInput`), so the pick lasts
  /// the call; the answer is the list as it now is, with the request id and whether it worked.
  func remoteSetInput(_ id: String?, requestId: String?) {
    let before = callDevices()
    switch CallSetInput.verdict(id: id, devices: before, live: snapshot.isActive) {
    case .refuse(let why):
      // Larry asked for what isn't there: an answer, not call trouble, so no ok: false.
      event("call_devices", ["action": "remote_input", "refused": why, "chosen": id ?? "automatic"])
      session.devicesReply(before, reply: CallDeviceReply(requestId: requestId, ok: false, error: why))
    case .go(let id):
      let refusal = chooseInput(id, announce: false)
      let after = callDevices()
      event(
        "call_devices",
        ["action": "remote_input", "ok": refusal == nil, "chosen": id ?? "automatic"]
          .merging(refusal.map { ["message": $0] } ?? [:]) { kept, _ in kept })
      session.devicesReply(after, reply: CallDeviceReply(requestId: requestId, ok: refusal == nil, error: refusal))
      if refusal == nil { session.deviceNote(CallSetInput.note(after)) }
    }
  }
}
