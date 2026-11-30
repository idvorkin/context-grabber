import XCTest

@testable import ContextCore

/// Story 227 (#1371): a Stats load the ledger refused says the pairing lapsed and how to pair again.
final class DrillPairingHintTests: XCTestCase {
  func testARefusedKeySaysWhatToDo() {
    let said = DrillPairingHint.explained("Could not load the stats: the ledger answered 401")
    XCTAssertTrue(said.hasPrefix("Could not load the stats: the ledger answered 401. "), said)
    XCTAssertTrue(said.contains("pairing has lapsed or was refused"), said)
    // Story 575: the way back is *Pair* and the approve card, not a link from Larry.
    XCTAssertTrue(said.contains("tap Pair below and approve the card in your Cockpit Inbox"), said)
    XCTAssertFalse(said.contains("ask Larry"), said)
    XCTAssertTrue(
      DrillPairingHint.explained("Could not load the stats: the ledger answered 403").contains("Cockpit Inbox"))
  }

  func testAnyOtherFailureReadsAsBefore() {
    for message in [
      "Could not load the stats: the ledger answered 503", "Could not load the stats: the ledger answered 4011",
      "Could not load the stats: The Internet connection appears to be offline.",
    ] {
      XCTAssertEqual(DrillPairingHint.explained(message), message)
    }
  }

  /// Story 575 (replacing 571's pair link): while the phone needs pairing, Stats says to tap Pair and approve.
  func testWhilePairingIsNeededItSaysToTapPairAndApprove() {
    let said = DrillPairingHint.pairingMessage("Not paired with the Cockpit.", needsPairing: true)
    XCTAssertEqual(said, "Not paired with the Cockpit. Tap Pair, then approve the card in your Cockpit Inbox.")
  }

  func testAPairedPhoneSaysOnlyItsPairing() {
    XCTAssertEqual(
      DrillPairingHint.pairingMessage("Paired as Igor's iPhone until Dec 8", needsPairing: false),
      "Paired as Igor's iPhone until Dec 8")
  }
}
