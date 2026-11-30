//  Story 220: Grabber Native's one practice-ledger client (ThinkACardUI's `DrillLedger`), its own and not the
//  trainer app's: the outbox in Application Support, the URL in the standard defaults, the key in this app's Keychain
//  item, and the session log for what each send did.
//  Story 238: while the phone is paired with Larry's box (the trainer's D19), the drill sends with the phone's own key
//  from the Keychain item every app of Igor's on the phone shares (BugKit's `PairedDeviceStore`), and *Stats* pairs
//  from a pasted link or a typed code (the trainer's story 074). The pasted URL and key wait under *Advanced*.
//  Story 575: *Pair* asks the keyring for this app's own key with BugKit's `CockpitPairing` (an approve card in
//  Igor's Cockpit Inbox, a device identity every app of his on the phone shares). That key, once kept, wins over the
//  link pairing.

import BugKit
import ContextCore
import Foundation
import ThinkACardCore
import ThinkACardUI
import UIKit

@MainActor
enum GrabberLedger {
  private static var made: DrillLedger?

  /// The shared group. A Mac build lacks the entitlement, and an unsigned one has no team prefix, so each keeps its
  /// items in its own group.
  private static let sharedGroup: String? = {
    #if targetEnvironment(macCatalyst)
      nil
    #else
      (Bundle.main.object(forInfoDictionaryKey: "PairedDeviceAccessGroup") as? String)
        .flatMap { $0 == "com.idvorkin.paired-device" ? nil : $0 }
    #endif
  }()

  /// The shared pairing item (story 238).
  private static let pairedDevices = KeychainPairedDeviceStore(accessGroup: sharedGroup)

  /// Story 575: this app's request to the keyring, only the scope the drill needs; the key in the app's own group.
  private static let cockpit = CockpitPairing(
    request: .current(app: "grabbernative", appLabel: "Grabber Native", scopes: ["ledger:write"]),
    devices: KeychainCockpitDeviceStore(accessGroup: sharedGroup), keys: KeychainCockpitKeyStore())

  /// The one host a pairing may name: Larry's box, the Cockpit's host.
  static let box = URL(string: CockpitPage.url)?.host ?? ""
  /// Where a code is redeemed: the keyring on the box, which serves pairing on its own port.
  static let pairingHost = "https://\(box):8456"

  /// One for the launch, made on the first drill: two clients would race on the one outbox file.
  static func shared(log: SessionLog) -> DrillLedger {
    if let made { return made }
    let ledger = DrillLedger(
      outbox: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ledger-outbox.json"),
      defaults: .standard, keys: KeychainLedgerKey(service: "com.idvorkin.grabbernative.ledger"), log: log,
      pairing: { pairing(refused: $0) }, pair: { await pair(code: $0, log: log) },
      approve: { await approve(showCode: $0, log: log) })
    made = ledger
    return ledger
  }

  /// Story 575: *Pair* in *Stats*. Files the approve card with the keyring on `pairingHost`, hands the sheet the code
  /// to match, keeps the key once Igor approves, then sends everything that waited. Never logs the code or the key.
  static func approve(showCode: @escaping @MainActor (String) -> Void, log: SessionLog) async -> LedgerPairOutcome {
    guard let host = URL(string: pairingHost) else {
      log.event("pairing", ["how": "failed", "via": "cockpit", "error": "pairing host \(pairingHost) is not a URL"])
      return .failed("This build's pairing host (\(pairingHost)) is not an address.")
    }
    log.event("pairing", ["how": "approve_started", "via": "cockpit"])
    do {
      let key = try await cockpit.pair(cockpit: host) { code in showCode(code) }
      log.event("pairing", ["how": "approved", "via": "cockpit", "expires_at": key.hardExpiresAt.ISO8601Format()])
      await made?.paired()
      return .paired(pairing(refused: false).message)
    } catch let error as CockpitPairingError {
      log.event("pairing", ["how": "failed", "via": "cockpit", "error": error.name])
      return .failed(error.message)
    } catch is CancellationError {
      log.event("pairing", ["how": "stopped", "via": "cockpit"])
      return .failed("Pairing stopped before it was approved. Tap Pair to ask again.")
    } catch {
      log.event("pairing", ["how": "failed", "via": "cockpit", "error": "\(error)"])
      return .failed("Could not pair: \(error)")
    }
  }

  /// The pairing in the drill's terms: the paired key and ledger URL, and BugKit's words for the status. The
  /// approve-card key (575) wins over a link pairing (238) while it is good, and over one that has lapsed too.
  static func pairing(refused: Bool) -> LedgerPairing {
    let device = pairedDevices.load()
    let linkIsGood = device?.services["ledger"] != nil && !PairingStatus(device: device, refused: false).needsPairing
    if let key = cockpit.key, let ledger = key.services["ledger"], !cockpit.status().needsPairing || !linkIsGood {
      if refused { cockpit.keyRefused() }
      let status = cockpit.status()
      var said = status.message
      if case .paired(let until) = status {
        said = "Paired with the Cockpit until \(until.formatted(date: .abbreviated, time: .omitted))"
      }
      return LedgerPairing(
        config: LedgerConfig(url: ledger.absoluteString, key: key.key),
        message: DrillPairingHint.pairingMessage(said, needsPairing: status.needsPairing),
        needsPairing: status.needsPairing)
    }
    let status = PairingStatus(device: device, refused: refused)
    var config = LedgerConfig.off
    if let device, let ledger = device.services["ledger"] {
      config = LedgerConfig(url: ledger.absoluteString, key: device.key)
    }
    // #1356, story 575: while pairing is needed, how to pair.
    let said: String
    switch status {
    case .unpaired: said = CockpitPairingStatus.unpaired.message
    case .expired(let name): said = "\(name)'s key has expired."
    case .refused(let name): said = "The box refused \(name)'s key."
    case .paired, .expiring: said = status.message()
    }
    let message = DrillPairingHint.pairingMessage(said, needsPairing: status.needsPairing)
    return LedgerPairing(config: config, message: message, needsPairing: status.needsPairing)
  }

  /// Story 238: a code from *Stats*, redeemed at the box's pairing host, never a host that was pasted. The code
  /// and the key are never logged.
  static func pair(code: String, log: SessionLog) async -> LedgerPairOutcome {
    var parts = URLComponents()
    parts.scheme = "grabber"
    parts.host = "pair"
    parts.queryItems = [URLQueryItem(name: "code", value: code), URLQueryItem(name: "host", value: pairingHost)]
    guard let url = parts.url, let link = PairingLink(url, box: box) else {
      log.event("pairing", ["how": "failed", "error": "pairing host \(pairingHost) is not on the box \(box)"])
      return .failed("This build's pairing host (\(pairingHost)) is not on the box (\(box)).")
    }
    let before = pairedDevices.load()
    let device = [
      "model": BugAppInfo.hardwareModel(), "os": "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)",
      "app": "grabbernative", "build": BugAppInfo.fromMainBundle(device: "").buildLine,
    ]
    do {
      let paired = try await PairingClient().redeem(link, device: device, replacing: before?.deviceID)
      try pairedDevices.save(paired)
      log.event("pairing", ["how": "paired", "name": paired.name, "expires_at": paired.expiresAt.ISO8601Format()])
      await made?.paired()
      return .paired(PairingStatus(device: paired, refused: false).message())
    } catch let error as PairingError {
      log.event("pairing", ["how": "failed", "error": "\(error)"])
      return .failed(error.message)
    } catch {
      log.event("pairing", ["how": "failed", "error": "\(error)"])
      return .failed("Could not keep the pairing on this phone: \(error)")
    }
  }
}
