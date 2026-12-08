import Foundation
import XCTest

@testable import ContextCore

#if canImport(CoreGraphics)
  import CoreGraphics
#endif

/// Bead context-grabber-n35d (story 1006, #894): a text of Larry's that a change of his lettered onto the board is his,
/// as the iPad's Keep remembers it, so his later reply kept over it makes no room. The oracle is the spec's *Only Igor's
/// own ink makes room* ("a text of his, ink his changes drew"). Before the fix the replay gave such a text a time after
/// the picture and never counted it his, so Keep all pushed it as if Igor had written it.
final class BoardReplayTheirsTests: XCTestCase {
  private func fixture(_ name: String) throws -> Any {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("Fixtures/board-ops/\(name).json")
    return try JSONSerialization.jsonObject(with: Data(contentsOf: url))
  }

  /// The family reply's picture: after every stroke of the fixture board.
  private let picture: Int64 = 1_763_432_004_500
  private let row = "12c6abcb46e7"

  func testKeepAllOverATextHisChangeLetteredMovesNothing() throws {
    var replay = BoardReplay(try BoardSnapshot(json: try fixture("family-board")))
    // His change letters a text with notes (a group) where the reply's top boxes land (1564.8 to 1764.8).
    let change: [String: Any] = [
      "board": "13f700bf-ddcb-4a89-a6b7-64c0047f24e3", "base_rev": replay.board.rev ?? 0, "label": "a label",
      "list": [
        ["op": "add_text", "id": "label", "x": 150, "y": 1600, "text": "Judge", "size": 34],
        ["op": "set_meta", "ids": ["label"], "meta": ["group": "g"]],
      ],
    ]
    replay.run(try BoardReplay.Step.steps(change, key: "change"))
    XCTAssertEqual(replay.outcomes.last?.action, "applied", "\(replay.outcomes.last?.wire ?? [:])")
    let lettered = try XCTUnwrap(replay.board.texts.first { $0.id == "label" }, "the text is lettered, not a ghost")
    XCTAssertGreaterThan(lettered.t, picture, "it was lettered after his picture, so only its owner can spare it")

    replay.run(try BoardReplay.Step.steps(fixture("family-marks"), key: "family") + [.keepAll(seen: [row: picture])])
    let outcome = try XCTUnwrap(replay.outcomes.last)
    XCTAssertEqual(outcome.action, "kept")
    XCTAssertEqual(outcome.covered, 0, "his own text is never Igor's to push: \(outcome.wire)")
    XCTAssertNil(outcome.room)
    XCTAssertEqual(outcome.moved, [:])
  }
}
