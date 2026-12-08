//  #1699, story 1808: the bridge is told every microphone and output the phone can use, which ones carry the call, and
//  whether a microphone was picked. The oracle is the call screen spec's *Larry's audio control panel*: sent when the
//  call connects and whenever the list or the live route changes, never when nothing changed, never a hardware address.

import ContextCore
import XCTest

final class CallDeviceListTests: XCTestCase {
  static let usb = AudioDevice(id: "USB-S70", name: "S70-RX-C", type: "USBAudio")
  static let airPods = AudioDevice(id: "BT-AirPods", name: "Igor's AirPods Pro", type: "BluetoothHFP")
  static let phoneMic = AudioDevice(id: "Built-In Microphone", name: "iPhone Microphone", type: "MicrophoneBuiltIn")
  static let auto = AudioDevice(id: "auto", name: "Automatic", type: "auto")
  static let speaker = AudioDevice(id: "speaker", name: "Speaker", type: "Speaker")

  static func devices(_ inputs: [AudioDevice], live: AudioDevice?, chosen: String? = nil) -> CallDeviceList {
    CallDeviceList(
      snapshot: AudioRouteSnapshot(
        inputs: inputs, outputs: [auto, speaker], currentInput: live, currentOutput: speaker),
      chosenInput: chosen)
  }

  static let both = devices([usb, airPods, phoneMic], live: airPods)

  private func object(_ s: String) -> [String: Any] {
    (try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any]) ?? [:]
  }

  func testTheFrameListsTheMicrophonesTheLiveOneAndWhatCanBeSwitched() {
    let frame = object(
      CallProtocol.devicesFrame(Self.both, reason: "start", at: "2026-12-08T14:00:00.000Z"))
    XCTAssertEqual(frame["type"] as? String, "devices")
    XCTAssertEqual(frame["reason"] as? String, "start")
    XCTAssertEqual(frame["at"] as? String, "2026-12-08T14:00:00.000Z")
    let inputs = frame["inputs"] as? [[String: Any]]
    XCTAssertEqual(inputs?.map { $0["name"] as? String }, ["S70-RX-C", "Igor's AirPods Pro", "iPhone Microphone"])
    // The alias: `printf %s USB-S70 | shasum -a 256`, first 12 characters.
    XCTAssertEqual(inputs?.first?["id"] as? String, "cbc486798ef1")
    XCTAssertEqual(inputs?.first?["type"] as? String, "USBAudio")
    XCTAssertEqual((frame["outputs"] as? [[String: Any]])?.map { $0["id"] as? String }, ["auto", "speaker"])
    let current = frame["current"] as? [String: Any]
    XCTAssertEqual((current?["input"] as? [String: Any])?["name"] as? String, "Igor's AirPods Pro")
    XCTAssertEqual((current?["output"] as? [String: Any])?["name"] as? String, "Speaker")
    XCTAssertTrue(frame["chosen_input"] is NSNull, "Automatic")
    let can = frame["capabilities"] as? [String: Any]
    XCTAssertEqual(can?["selectInput"] as? Bool, true)
    XCTAssertEqual(can?["selectOutput"] as? Bool, false, "outputs come in a later step")
  }

  func testAPickedMicrophoneIsNamedAndNoMicrophoneIsNull() {
    let picked = object(
      CallProtocol.devicesFrame(
        Self.devices([Self.usb, Self.phoneMic], live: Self.usb, chosen: "USB-S70"), reason: "pick", at: "t"))
    XCTAssertEqual(picked["chosen_input"] as? String, "cbc486798ef1")
    let none = object(CallProtocol.devicesFrame(Self.devices([], live: nil), reason: "route_change", at: "t"))
    XCTAssertTrue((none["current"] as? [String: Any])?["input"] is NSNull)
    XCTAssertEqual((none["inputs"] as? [Any])?.count, 0)
  }
}

final class CallDeviceAliasTests: XCTestCase {
  static let bluetooth = AudioDevice(id: "AA:BB:CC:DD:EE:FF-tsco", name: "Igor's AirPods Pro", type: "BluetoothHFP")

  func testAnAliasIsStableDistinctAndNeverTheHardwareAddress() {
    // Oracle: `printf %s <uid> | shasum -a 256`, first 12 characters.
    XCTAssertEqual(CallDeviceAlias.alias("AA:BB:CC:DD:EE:FF-tsco"), "12d286eea51c")
    XCTAssertEqual(CallDeviceAlias.alias("BT-AirPods"), "c324d1b4c6f5")
    XCTAssertEqual(CallDeviceAlias.alias("USB-S70"), CallDeviceAlias.alias("USB-S70"))
    XCTAssertNotEqual(CallDeviceAlias.alias("USB-S70"), CallDeviceAlias.alias("BT-AirPods"))
    XCTAssertEqual(CallDeviceAlias.alias("auto"), "auto", "the devices menu's own words aren't hardware")
    XCTAssertEqual(CallDeviceAlias.alias("speaker"), "speaker")
  }

  func testNoHardwareAddressReachesTheBridgeInAFrameAReplyOrThePick() throws {
    let devices = CallDeviceListTests.devices(
      [CallDeviceListTests.usb, Self.bluetooth], live: Self.bluetooth, chosen: Self.bluetooth.id)
    // iOS dropped the headset between the verdict and the switch: the list no longer holds the port its error names.
    let dropped = CallDeviceListTests.devices([CallDeviceListTests.usb], live: CallDeviceListTests.usb)
    let refusal = #"AudioRouteError(message: "Input not available: AA:BB:CC:DD:EE:FF-tsco")"#
    let frames = [
      CallProtocol.devicesFrame(devices, reason: "route_change", at: "t"),
      CallProtocol.devicesFrame(
        devices, reason: "set_input", at: "t", reply: .switched(requestId: "r1", iosRefusal: nil)),
      CallProtocol.devicesFrame(
        dropped, reason: "set_input", at: "t", reply: .switched(requestId: "r2", iosRefusal: refusal)),
    ]
    let address = try NSRegularExpression(pattern: "[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}")
    for frame in frames {
      XCTAssertEqual(address.numberOfMatches(in: frame, range: NSRange(frame.startIndex..., in: frame)), 0, frame)
      let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(frame.utf8)) as? [String: Any])
      let current = object["current"] as? [String: Any]
      let ids =
        ((object["inputs"] as? [[String: Any]] ?? []) + (object["outputs"] as? [[String: Any]] ?? []))
        .compactMap { $0["id"] as? String }
        + [(current?["input"] as? [String: Any])?["id"] as? String, object["chosen_input"] as? String].compactMap { $0 }
      XCTAssertTrue(ids.allSatisfy { !$0.contains(":") }, "\(ids)")
    }
    let answer = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(frames[2].utf8)) as? [String: Any])
    XCTAssertEqual(answer["ok"] as? Bool, false)
    XCTAssertEqual(answer["error"] as? String, "iOS refused the switch")
    XCTAssertNil(
      (try JSONSerialization.jsonObject(with: Data(frames[1].utf8)) as? [String: Any])?["error"], "a switch that went")
  }

  func testTheBridgesAliasNamesThePortToSwitchTo() {
    let devices = CallDeviceListTests.devices([CallDeviceListTests.usb, Self.bluetooth], live: CallDeviceListTests.usb)
    XCTAssertEqual(CallSetInput.verdict(id: "12d286eea51c", devices: devices, live: true), .go(Self.bluetooth.id))
    XCTAssertEqual(
      CallSetInput.verdict(id: Self.bluetooth.id, devices: devices, live: true), .refuse(CallSetInput.notListed),
      "the raw uid is no id on the bridge")
    XCTAssertEqual(
      CallSetInput.verdict(id: "000000000000", devices: devices, live: true), .refuse(CallSetInput.notListed))
  }
}

final class CallSessionDeviceListTests: XCTestCase {
  private func harness() -> CallHarness {
    let t = CallHarness()
    t.devices = CallDeviceListTests.both
    return t
  }

  private func devicesFrames(_ t: CallHarness) -> [[String: Any]] { devicesOn(t.socket) }

  private func devicesOn(_ s: FakeSocket) -> [[String: Any]] {
    s.frames.filter { $0["type"] as? String == "devices" }
  }

  func testTheListGoesRightAfterTheStartFrame() {
    let t = harness()
    t.session.start(.eleven)
    t.socket.open()
    XCTAssertEqual(t.socket.types.prefix(2), ["start", "devices"])
    XCTAssertEqual(devicesFrames(t).first?["reason"] as? String, "start")
  }

  func testAChangedListSendsOneFrameAndTheSameListSendsNone() {
    let t = harness()
    t.goLive()
    t.session.devicesChanged(CallDeviceListTests.both, reason: "route_change")
    XCTAssertEqual(devicesFrames(t).count, 1, "the start already sent this list")
    let withoutAirPods = CallDeviceListTests.devices(
      [CallDeviceListTests.usb, CallDeviceListTests.phoneMic], live: CallDeviceListTests.usb)
    t.session.devicesChanged(withoutAirPods, reason: "route_change")
    t.session.devicesChanged(withoutAirPods, reason: "route_change")
    XCTAssertEqual(devicesFrames(t).count, 2)
    XCTAssertEqual(devicesFrames(t).last?["reason"] as? String, "route_change")
    XCTAssertEqual(t.last("call_sent")?["frame"] as? String, "devices")
    let picked = CallDeviceListTests.devices(
      [CallDeviceListTests.usb, CallDeviceListTests.phoneMic], live: CallDeviceListTests.usb, chosen: "USB-S70")
    t.session.devicesChanged(picked, reason: "pick")
    XCTAssertEqual(devicesFrames(t).count, 3, "a pick of the live mic is still a change")
  }

  func testNothingIsSentBeforeTheSocketOpensOrAfterTheCallEnds() {
    let t = harness()
    t.devices = nil
    t.session.devicesChanged(CallDeviceListTests.both, reason: "route_change")
    t.session.start(.eleven)
    t.session.devicesChanged(CallDeviceListTests.both, reason: "route_change")
    XCTAssertTrue(t.socket.texts.isEmpty, "connecting, socket not open")
    t.socket.open()
    XCTAssertFalse(t.socket.types.contains("devices"), "no provider: no list at the start")
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "eleven", "session": "s1"])
    t.session.stop()
    let sent = t.socket.texts.count
    t.session.devicesChanged(CallDeviceListTests.both, reason: "route_change")
    XCTAssertEqual(t.socket.texts.count, sent)
  }

  func testAListChangedDuringAReconnectGoesOnceAfterTheResume() {
    let t = harness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "k"])
    let second = t.nextSocket()
    t.socket.drop()
    let withoutAirPods = CallDeviceListTests.devices(
      [CallDeviceListTests.usb, CallDeviceListTests.phoneMic], live: CallDeviceListTests.usb)
    t.devices = withoutAirPods
    t.session.devicesChanged(withoutAirPods, reason: "route_change")
    second.open()
    XCTAssertTrue(devicesOn(second).isEmpty, "reconnecting: nothing until the resume")
    second.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resumed": true,
      "last_reply_complete": true, "transport": "websocket",
    ])
    XCTAssertEqual(devicesOn(second).count, 1)
    XCTAssertEqual(devicesOn(second).first?["reason"] as? String, "route_change")
    let inputs = devicesOn(second).first?["inputs"] as? [[String: Any]]
    XCTAssertEqual(inputs?.count, 2, "the list without the AirPods")
    t.session.devicesChanged(withoutAirPods, reason: "route_change")
    XCTAssertEqual(devicesOn(second).count, 1, "the same list sends nothing")
  }

  func testAnUnchangedListIsNotResentAfterTheResume() {
    let t = harness()
    t.session.start(.gemini, voice: .tony)
    t.socket.open()
    t.socket.say(["type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resume_token": "k"])
    let second = t.nextSocket()
    t.socket.drop()
    second.open()
    second.say([
      "type": "ready", "out_rate": 24000, "backend": "gemini", "session": "s1", "resumed": true,
      "last_reply_complete": true, "transport": "websocket",
    ])
    XCTAssertTrue(devicesOn(second).isEmpty)
  }

  func testANewCallTellsTheBridgeAgain() {
    let t = harness()
    t.goLive()
    t.session.stop()
    t.session.start(.eleven)
    t.socket.open()
    XCTAssertEqual(devicesFrames(t).count, 1, "the new socket's own start list")
  }
}
