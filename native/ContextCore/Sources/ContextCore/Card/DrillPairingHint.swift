//  What the drill's Stats says about pairing: how to pair (story 575, which replaced story 571's "ask Larry for a pair
//  link", #1356), and what to do when the ledger refuses the phone's key (story 227, #1371; spec
//  docs/superpowers/specs/2026-10-04-swift-native-app-design.md, *Think of a card*). The trainer's message names only
//  the status; a 401 or 403 means the pairing has lapsed or was refused, and the way back is *Pair* and the approve
//  card in the Cockpit Inbox. Pure.

import Foundation

public enum DrillPairingHint {
  /// The trainer's failure message, with what to do when the ledger refused the key; any other failure as it was.
  public static func explained(_ message: String) -> String {
    guard refusesKey(message) else { return message }
    return message
      + ". The phone's pairing has lapsed or was refused: tap Pair below and approve the card in your Cockpit Inbox."
  }

  /// How to pair (story 575): *Pair* files an approve card in the Cockpit Inbox. A link from Larry still works, under
  /// *Have a code?*.
  public static let howToPair = "Tap Pair, then approve the card in your Cockpit Inbox."

  /// What Stats says above *Pair*: the pairing's status, and how to pair while it's needed.
  public static func pairingMessage(_ status: String, needsPairing: Bool) -> String {
    needsPairing ? status + " " + howToPair : status
  }

  /// The trainer says `the ledger answered <status>` (ThinkACardCore's `LedgerError`).
  private static func refusesKey(_ message: String) -> Bool {
    message.hasSuffix("the ledger answered 401") || message.hasSuffix("the ledger answered 403")
  }
}
