// Stories 1713–1715: the "New decision" alert's ask, the app's enrollment, its environment, and the ask link.
// Oracles: the Cockpit contract posted to Larry on 2026-12-01 (thread igor2-88g.1620, cc-lane-asknotify-contract),
// Apple's provisioning-profile shape (a CMS envelope around an XML plist), and APNs' hex token form.

import XCTest

@testable import ContextCore

final class AskPushTests: XCTestCase {
  // MARK: - The alert's ask

  func testAnAlertNamesItsAsk() {
    XCTAssertEqual(
      AskPush.askID(from: ["ask_id": "igor2-88g.1931", "aps": ["alert": ["title": "New decision"]]]), "igor2-88g.1931")
  }

  func testOtherNotificationsNameNoAsk() {
    XCTAssertNil(AskPush.askID(from: ["thread": "igor2-88g.1620"]))  // a chat reply's local notification
    XCTAssertNil(AskPush.askID(from: ["call": true]))
    XCTAssertNil(AskPush.askID(from: ["ask_id": 42]))
  }

  func testAnAskIDThatCouldBreakAURLIsRefused() {
    XCTAssertNil(AskPush.validID(""))
    XCTAssertNil(AskPush.validID("a/b"))
    XCTAssertNil(AskPush.validID("a?b=c"))
    XCTAssertNil(AskPush.validID(String(repeating: "a", count: 129)))
    XCTAssertEqual(AskPush.validID(" igor2-88g.1931 "), "igor2-88g.1931")
  }

  // MARK: - The token

  func testTheTokenIsLowercaseHex() {
    XCTAssertEqual(AskPush.tokenHex(Data([0x00, 0x0f, 0xab, 0xff])), "000fabff")
  }

  // MARK: - The environment, from the build's own profile

  private func profile(aps: String?) -> Data {
    var entitlements = "<key>application-identifier</key><string>45P6D3439T.com.idvorkin.grabbernative</string>"
    if let aps { entitlements += "<key>aps-environment</key><string>\(aps)</string>" }
    let xml = """
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0"><dict><key>Name</key><string>iOS Team Provisioning Profile</string>
      <key>Entitlements</key><dict>\(entitlements)</dict></dict></plist>
      """
    // The CMS envelope's binary bytes on either side, as a real .mobileprovision has.
    return Data([0x30, 0x82, 0x4e, 0x1a, 0x06, 0x09]) + Data(xml.utf8) + Data([0xa0, 0x82, 0x0d, 0x00])
  }

  func testADevelopmentProfileMeansTheSandbox() {
    XCTAssertEqual(AskPush.environment(embeddedProfile: profile(aps: "development")), .sandbox)
  }

  func testAProductionProfileOrNoProfileMeansProduction() {
    XCTAssertEqual(AskPush.environment(embeddedProfile: profile(aps: "production")), .production)
    XCTAssertEqual(AskPush.environment(embeddedProfile: nil), .production)  // TestFlight and the App Store
  }

  func testAProfileWithoutPushIsProductionAndNotACrash() {
    XCTAssertEqual(AskPush.environment(embeddedProfile: profile(aps: nil)), .production)
    XCTAssertEqual(AskPush.environment(embeddedProfile: Data("not a profile".utf8)), .production)
  }

  // MARK: - Enrollment (the contract's POST /push/register)

  func testTheRegistrationIsTheContractsJSON() throws {
    let registration = AskPush.Registration(
      installationID: "6F1A", token: "000fabff", env: .sandbox, bundle: "com.idvorkin.grabbernative",
      deviceName: "Igor iPhone 17", deviceModel: "iPhone18,1", appBuild: "4301")
    let request = try AskPush.registerRequest(registration, cockpit: "https://c-5004.example.ts.net/")
    XCTAssertEqual(request.httpMethod, "POST")
    XCTAssertEqual(request.url?.absoluteString, "https://c-5004.example.ts.net/push/register")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Origin"), "https://c-5004.example.ts.net")
    let body = try XCTUnwrap(request.httpBody)
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: String])
    XCTAssertEqual(
      json,
      [
        "installation_id": "6F1A", "token": "000fabff", "env": "sandbox", "bundle": "com.idvorkin.grabbernative",
        "device_name": "Igor iPhone 17", "device_model": "iPhone18,1", "app_build": "4301",
      ])
  }

  func testNoCockpitAddressIsAnError() {
    let registration = AskPush.Registration(
      installationID: "x", token: "00", env: .sandbox, bundle: "b", deviceName: "d", deviceModel: "m", appBuild: "1")
    XCTAssertThrowsError(try AskPush.registerRequest(registration, cockpit: ""))
  }

  func testTheCockpitsAnswerIsReadOrIgnored() {
    XCTAssertEqual(AskPush.registrationStatus(Data(#"{"status":"pending"}"#.utf8)), "pending")
    XCTAssertEqual(AskPush.registrationStatus(Data(#"{"status":"approved"}"#.utf8)), "approved")
    XCTAssertNil(AskPush.registrationStatus(Data(#"{"status":"weird"}"#.utf8)))
    XCTAssertNil(AskPush.registrationStatus(Data("<html>".utf8)))
  }

  // MARK: - The ask link (story 1714)

  func testTheAlertsLinkOpensTheAsk() {
    XCTAssertEqual(
      AppLink.parse(URL(string: "grabbernative://ask?id=igor2-88g.1931")!).route, .ask(id: "igor2-88g.1931"))
    XCTAssertEqual(
      AppLink.parse(URL(string: "grabbernative://chat?ask=igor2-88g.1931")!).route, .ask(id: "igor2-88g.1931"))
  }

  func testTheAskLinkRoundTrips() {
    let link = AppLink.link(for: .ask(id: "igor2-88g.1931"))
    XCTAssertEqual(link, "grabbernative://chat?ask=igor2-88g.1931")
    XCTAssertEqual(AppLink.parse(URL(string: link)!).route, .ask(id: "igor2-88g.1931"))
  }

  func testABadAskLinkFallsBackToChatAndSaysSo() {
    let parsed = AppLink.parse(URL(string: "grabbernative://ask?id=a%2Fb")!)
    XCTAssertEqual(parsed.route, .chat(thread: nil))
    XCTAssertFalse(parsed.understood)
  }

  func testAnAskOpensChatAndStartsSomething() {
    XCTAssertEqual(AppRoute.ask(id: "x").name, "chat")
    XCTAssertTrue(AppRoute.ask(id: "x").starts)
    XCTAssertEqual(HomeStack.Screen(route: .ask(id: "x")), .chat)
  }

  /// Story 1714, never multi-hop: with Chat already in front, the ask's card opens in place, with nothing closed first.
  func testWithChatInFrontTheAskOpensInPlace() {
    XCTAssertEqual(
      HomeStack.go(to: .ask(id: "x"), up: [.chat], ownWindow: false), [.showHomeWindow, .present(.ask(id: "x"))])
  }

  func testFromHomeTheAskOpensWithNothingToClose() {
    XCTAssertEqual(
      HomeStack.go(to: .ask(id: "x"), up: [], ownWindow: false), [.showHomeWindow, .present(.ask(id: "x"))])
  }
}
