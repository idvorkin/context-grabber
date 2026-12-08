//  #1699, stories 1808 and 1822 (spec 2026-08-28-native-call-screen-design.md, *Larry's audio control panel*): the
//  phone tells the bridge every microphone and output it can use, which ones carry the call, and whether a microphone
//  was picked, so Larry and the Cockpit can see them and switch the microphone. The roster is the same one the
//  devices menu and the Cockpit page's audio bridge use (`AudioRouteSnapshot`).

import Foundation

/// The devices on a call, as the bridge is told them.
public struct CallDeviceList: Equatable, Sendable {
  public var snapshot: AudioRouteSnapshot
  /// The microphone picked for this call (from the devices menu, or by the bridge); nil: iOS chooses (Automatic).
  public var chosenInput: String?

  public init(snapshot: AudioRouteSnapshot, chosenInput: String?) {
    self.snapshot = snapshot
    self.chosenInput = chosenInput
  }

  /// What the bridge can ask the phone to switch: the microphone now, the output in a later step.
  static let capabilities: [String: Any] = ["selectInput": true, "selectOutput": false]

  var fields: [String: Any] {
    var out = snapshot.fields
    out["capabilities"] = Self.capabilities
    out["chosen_input"] = chosenInput ?? NSNull()
    return out
  }
}

extension CallProtocol {
  /// Story 1808: the `devices` frame. `reason`: `start` (the socket opened), `route_change` (iOS moved the route or
  /// the devices), or `pick` (a pick in the devices menu).
  public static func devicesFrame(_ devices: CallDeviceList, reason: String, at: String) -> String {
    json(devices.fields.merging(["type": "devices", "reason": reason, "at": at]) { _, new in new })
  }
}

extension CallSession {
  /// Story 1808: once the socket is open, devices different from the last ones the bridge was told go as a
  /// `devices` frame; the same devices send nothing.
  public func devicesChanged(_ devices: CallDeviceList, reason: String) {
    guard snapshot.isActive, socketOpen, callSocket != nil, devices != sentDevices else { return }
    sentDevices = devices
    send(
      CallProtocol.devicesFrame(devices, reason: reason, at: isoString(deps.scheduler.now)), frame: "devices",
      [
        "reason": reason, "inputs": devices.snapshot.inputs.count,
        "input": devices.snapshot.currentInput?.name ?? "none", "chosen": devices.chosenInput != nil,
      ])
  }
}
