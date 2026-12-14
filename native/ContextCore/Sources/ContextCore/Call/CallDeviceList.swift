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
  /// Computed, not stored: a stored `[String: Any]` is shared mutable state to the concurrency checker.
  static var capabilities: [String: Any] { ["selectInput": true, "selectOutput": false] }

  /// As the bridge sees it: every id an alias (`CallDeviceAlias`), never a port's own uid.
  var fields: [String: Any] {
    let a = CallDeviceAlias.aliased
    var out = AudioRouteSnapshot(
      inputs: snapshot.inputs.map(a), outputs: snapshot.outputs.map(a), currentInput: snapshot.currentInput.map(a),
      currentOutput: snapshot.currentOutput.map(a)
    ).fields
    out["capabilities"] = Self.capabilities
    out["chosen_input"] = chosenInput.map(CallDeviceAlias.alias) ?? NSNull()
    return out
  }

}

/// Story 1822: what a `set_input` came to, carried on the `devices` frame that answers it.
public struct CallDeviceReply: Equatable, Sendable {
  public var requestId: String?
  public var ok: Bool
  /// Why not, when `ok` is false.
  public var error: String?

  public init(requestId: String?, ok: Bool, error: String? = nil) {
    self.requestId = requestId
    self.ok = ok
    self.error = error
  }

  /// The answer to a switch the phone tried. iOS's refusal can name the port by its uid, so the bridge hears only that
  /// iOS refused (story 1073: never a hardware identifier on the bridge).
  public static func switched(requestId: String?, iosRefusal: String?) -> CallDeviceReply {
    CallDeviceReply(
      requestId: requestId, ok: iosRefusal == nil, error: iosRefusal.map { _ in CallSetInput.iosRefused })
  }

  var fields: [String: Any] {
    var out: [String: Any] = ["request_id": requestId ?? NSNull(), "ok": ok]
    if let error { out["error"] = error }
    return out
  }
}

/// Story 1822: whether the bridge's `set_input` may go ahead.
public enum CallSetInput {
  public enum Verdict: Equatable, Sendable {
    /// Switch to this microphone (its port uid; nil: Automatic), as a tap in the devices menu does.
    case go(String?)
    /// Leave the route as it is, and say why.
    case refuse(String)
  }

  public static let notLive = "no call is live"
  public static let notListed = "no microphone with that id"
  public static let iosRefused = "iOS refused the switch"

  /// `id` is the bridge's alias; it goes as the port uid it names. A microphone the list doesn't hold, or a call that
  /// isn't live, is refused; nil (Automatic) always goes.
  public static func verdict(id: String?, devices: CallDeviceList, live: Bool) -> Verdict {
    guard live else { return .refuse(notLive) }
    guard let id else { return .go(nil) }
    return devices.snapshot.inputs.first { CallDeviceAlias.alias($0.id) == id }.map { .go($0.id) } ?? .refuse(notListed)
  }

  /// The call screen's line for a switch the bridge made (spec: never a mystery).
  public static func note(_ devices: CallDeviceList) -> String {
    guard let chosen = devices.chosenInput else { return "Larry switched the mic to Automatic" }
    let name = devices.snapshot.inputs.first { $0.id == chosen }?.name
    return "Larry switched the mic to \(name ?? "another microphone")"
  }
}

extension CallProtocol {
  /// Story 1808: the `devices` frame. `reason`: `start` (the socket opened), `route_change` (iOS moved the route or
  /// the devices), `pick` (a pick in the devices menu) or `set_input` (the answer to the bridge's `set_input`, with
  /// `reply`'s request id, ok and error; story 1822).
  public static func devicesFrame(
    _ devices: CallDeviceList, reason: String, at: String, reply: CallDeviceReply? = nil
  ) -> String {
    var frame = devices.fields.merging(["type": "devices", "reason": reason, "at": at]) { _, new in new }
    if let reply { frame.merge(reply.fields) { _, new in new } }
    return json(frame)
  }

  /// Story 1822: `{"type":"set_input","id":"<alias>"|null,"request_id":"r1"}`; a missing, null or empty id is
  /// Automatic. A non-string id is junk and reads as no message.
  static func setInput(_ m: [String: Any]) -> BridgeMessage? {
    let raw = m["id"]
    guard raw == nil || raw is NSNull || raw is String else { return nil }
    let id = (raw as? String).flatMap { $0.isEmpty ? nil : $0 }
    return .setInput(id: id, requestId: m["request_id"] as? String)
  }
}

extension CallSession {
  /// Story 1808: once the socket is open, devices different from the last ones the bridge was told go as a
  /// `devices` frame; the same devices send nothing. While reconnecting nothing goes: the resume sends the list
  /// again, so a change made meanwhile reaches the bridge once.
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

  /// Story 1822: the answer to a `set_input`, always sent while the socket is open, even with the same devices.
  public func devicesReply(_ devices: CallDeviceList, reply: CallDeviceReply) {
    guard snapshot.isActive, socketOpen, callSocket != nil else { return }
    sentDevices = devices
    // `answer`, never `ok`: a refused request is an answer, not call trouble (the trouble rule reads ok: false).
    var fields: [String: Any] = [
      "reason": "set_input", "answer": reply.ok ? "ok" : "refused", "request_id": reply.requestId ?? "",
    ]
    if let error = reply.error { fields["error"] = error }
    send(
      CallProtocol.devicesFrame(devices, reason: "set_input", at: isoString(deps.scheduler.now), reply: reply),
      frame: "devices", fields)
  }

  /// Story 1822: a line among the captions, so a switch Igor didn't make by hand is never a mystery.
  public func deviceNote(_ text: String) {
    closeLarryRow()
    _ = addRow(.note, text)
    deps.log("call_caption", ["who": "note", "text": text])
  }
}
