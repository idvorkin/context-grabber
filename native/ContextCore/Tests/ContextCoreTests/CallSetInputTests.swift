//  #1699, story 1822: Larry switches the microphone. The oracle is the call screen spec's *Larry's audio control panel*:
//  a listed microphone, or Automatic, goes as a tap in the devices menu; one not listed, or no live call, is refused
//  and leaves the route; the answer is the `devices` frame with the request id, ok and the reason; a line says who
//  switched it. Frames agreed with Larry 2026-12-08: `set_input` {id|null, request_id}; the reply rides `devices`.

import ContextCore
import XCTest

final class CallSetInputTests: XCTestCase {
  private func object(_ s: String) -> [String: Any] {
    (try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any]) ?? [:]
  }

  func testTheBridgesSetInputIsRead() {
    XCTAssertEqual(
      CallProtocol.parse(#"{"type":"set_input","id":"USB-S70","request_id":"r1"}"#),
      .setInput(id: "USB-S70", requestId: "r1"))
    for automatic in [
      #"{"type":"set_input","id":null,"request_id":"r2"}"#, #"{"type":"set_input","request_id":"r2"}"#,
      #"{"type":"set_input","id":"","request_id":"r2"}"#,
    ] {
      XCTAssertEqual(CallProtocol.parse(automatic), .setInput(id: nil, requestId: "r2"), automatic)
    }
    XCTAssertEqual(CallProtocol.parse(#"{"type":"set_input","id":"x"}"#), .setInput(id: "x", requestId: nil))
    XCTAssertNil(CallProtocol.parse(#"{"type":"set_input","id":7}"#), "a number is no microphone id")
  }

  func testAListedMicrophoneOrAutomaticGoesAndTheRestIsRefused() {
    let both = CallDeviceListTests.both
    XCTAssertEqual(CallSetInput.verdict(id: "cbc486798ef1", devices: both, live: true), .go("USB-S70"))
    XCTAssertEqual(CallSetInput.verdict(id: nil, devices: both, live: true), .go(nil))
    XCTAssertEqual(
      CallSetInput.verdict(id: "Wired-Headset", devices: both, live: true), .refuse(CallSetInput.notListed))
    XCTAssertEqual(
      CallSetInput.verdict(id: "cbc486798ef1", devices: both, live: false), .refuse(CallSetInput.notLive))
  }

  func testTheReplyRidesTheDevicesFrame() {
    let ok = object(
      CallProtocol.devicesFrame(
        CallDeviceListTests.both, reason: "set_input", at: "t", reply: CallDeviceReply(requestId: "r1", ok: true)))
    XCTAssertEqual(ok["type"] as? String, "devices")
    XCTAssertEqual(ok["reason"] as? String, "set_input")
    XCTAssertEqual(ok["request_id"] as? String, "r1")
    XCTAssertEqual(ok["ok"] as? Bool, true)
    XCTAssertNil(ok["error"])
    let refused = object(
      CallProtocol.devicesFrame(
        CallDeviceListTests.both, reason: "set_input", at: "t",
        reply: CallDeviceReply(requestId: nil, ok: false, error: CallSetInput.notListed)))
    XCTAssertTrue(refused["request_id"] is NSNull)
    XCTAssertEqual(refused["ok"] as? Bool, false)
    XCTAssertEqual(refused["error"] as? String, "no microphone with that id")
    XCTAssertNil(object(CallProtocol.devicesFrame(CallDeviceListTests.both, reason: "pick", at: "t"))["ok"])
  }

  func testTheLineNamesTheMicrophoneLarryPicked() {
    let usb = CallDeviceListTests.devices(
      [CallDeviceListTests.usb, CallDeviceListTests.airPods], live: CallDeviceListTests.usb, chosen: "USB-S70")
    XCTAssertEqual(CallSetInput.note(usb), "Larry switched the mic to S70-RX-C")
    XCTAssertEqual(CallSetInput.note(CallDeviceListTests.both), "Larry switched the mic to Automatic")
    let stillOnAirPods = CallDeviceListTests.devices(
      [CallDeviceListTests.usb, CallDeviceListTests.airPods], live: CallDeviceListTests.airPods, chosen: "USB-S70")
    XCTAssertEqual(CallSetInput.note(stillOnAirPods), "Larry switched the mic to S70-RX-C")
  }
}

final class CallSessionSetInputTests: XCTestCase {
  func testTheBridgesAskReachesTheAppAndTheAnswerAlwaysGoes() {
    let t = CallHarness()
    t.devices = CallDeviceListTests.both
    var asked: [(String?, String?)] = []
    t.session.onSetInput = { asked.append(($0, $1)) }
    t.goLive()
    t.socket.say(["type": "set_input", "id": "USB-S70", "request_id": "r1"])
    XCTAssertEqual(asked.count, 1)
    XCTAssertEqual(asked.first?.0, "USB-S70")
    XCTAssertEqual(asked.first?.1, "r1")
    XCTAssertEqual(t.last("call_bridge")?["kind"] as? String, "set_input")
    // The same devices as the start's list still answer: the reply always goes.
    t.session.devicesReply(CallDeviceListTests.both, reply: CallDeviceReply(requestId: "r1", ok: false, error: "x"))
    let reply = t.socket.frames.last { $0["type"] as? String == "devices" }
    XCTAssertEqual(reply?["reason"] as? String, "set_input")
    XCTAssertEqual(reply?["request_id"] as? String, "r1")
    XCTAssertEqual(reply?["ok"] as? Bool, false)
    XCTAssertEqual(t.last("call_sent")?["frame"] as? String, "devices")
    XCTAssertEqual(t.last("call_sent")?["answer"] as? String, "refused")
    XCTAssertNil(t.last("call_sent")?["ok"], "a refused request is an answer, not call trouble")
  }

  func testNoAnswerGoesWithNoSocket() {
    let t = CallHarness()
    t.session.devicesReply(CallDeviceListTests.both, reply: CallDeviceReply(requestId: "r1", ok: true))
    XCTAssertTrue(t.socket.texts.isEmpty)
  }

  func testTheSwitchLeavesALineAmongTheCaptions() {
    let t = CallHarness()
    t.goLive()
    t.session.deviceNote("Larry switched the mic to S70-RX-C")
    XCTAssertTrue(t.texts.contains("note:Larry switched the mic to S70-RX-C"), "\(t.texts)")
  }
}
