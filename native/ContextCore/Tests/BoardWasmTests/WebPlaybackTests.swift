import BoardCore
import Foundation
import XCTest

@testable import BoardWasm

/// Story 1373 (spec 2026-11-22-board-rules-on-the-web-design.md, Interface 24): the web board's playback is the app's
/// own `BoardPlayback`, its timeline, frames and taps, on hand-worked strokes and seeded ones.
final class WebPlaybackTests: XCTestCase {
  private func data(_ object: Any) throws -> Data { try JSONSerialization.data(withJSONObject: object) }

  /// Round trip through JSON, as the reply goes to the page.
  private func json(_ object: [String: Any]) throws -> [String: Any] {
    try XCTUnwrap(JSONSerialization.jsonObject(with: data(object)) as? [String: Any])
  }

  private func load(_ strokes: [[String: Any]]) throws -> (BoardPlayback, [String: Any]) {
    let loaded = WebPlayback.load(try data(["strokes": strokes]))
    return (try XCTUnwrap(loaded.playback, "\(loaded.answer)"), loaded.answer)
  }

  /// Two strokes drawn over time with a long pause between them, and two that share a moment (a paste).
  func testHandWorkedTimeline() throws {
    let base = 1_764_000_000.0
    let (playback, answer) = try load([
      ["began": base, "offsets": [0, 0.5, 1]],
      ["began": base + 10, "offsets": [0, 2]],
      ["began": base + 20, "offsets": [0, 1]],
      ["began": base + 20.0005],
    ])
    // 1 s, a 9 s pause played as 0.5, 2 s, an 8 s pause played as 0.5, the paste at once: 4 s.
    let reply = try json(answer)
    XCTAssertEqual(reply["count"] as? Int, 4)
    XCTAssertEqual(try XCTUnwrap(reply["length"] as? Double), 4, accuracy: 1e-9)
    XCTAssertEqual(reply["timed"] as? Int, 2)
    XCTAssertEqual(reply["shared"] as? Int, 2)
    XCTAssertEqual(try XCTUnwrap(reply["real_span"] as? Double), 20, accuracy: 1e-6)  // the paste ends as it begins
    XCTAssertEqual(reply["skip"] as? Double, 10)
    XCTAssertEqual(reply["long_pause"] as? Double, 2)
    XCTAssertEqual(reply["pause_plays"] as? Double, 0.5)
    XCTAssertEqual(reply["together"] as? Double, 0.001)
    XCTAssertEqual(reply["speeds"] as? [Double], [0.7, 1, 1.25, 1.5, 2])

    // Halfway through the first stroke: two of its three points drawn.
    let mid = try json(WebPlayback.frame(playback, at: 0.6))
    XCTAssertEqual(mid["shown"] as? [Int], [0])
    XCTAssertEqual(mid["partial"] as? [String: Int], ["index": 0, "points": 2])
    XCTAssertEqual(mid["latest"] as? Int, 0)
    // Before anything: nothing, and no latest.
    let start = try json(WebPlayback.frame(playback, at: 0))
    XCTAssertEqual(start["shown"] as? [Int], [])
    XCTAssertTrue(start["partial"] is NSNull)
    XCTAssertTrue(start["latest"] is NSNull)
    // In the pause: the first done, no partial.
    let pause = try json(WebPlayback.frame(playback, at: 1.2))
    XCTAssertEqual(pause["shown"] as? [Int], [0])
    XCTAssertTrue(pause["partial"] is NSNull)
    // At the end: all of them, in the drawing's order.
    let end = try json(WebPlayback.frame(playback, at: 4))
    XCTAssertEqual(end["shown"] as? [Int], [0, 1, 2, 3])
    XCTAssertEqual(playback.start(of: 1), 1.5)
  }

  /// Seeded strokes, some together, some with bad offsets: every frame is the app's own.
  func testSeededFramesAreTheApps() throws {
    for seed in UInt64(1)...30 {
      var rng = Seeded(seed)
      var strokes: [[String: Any]] = []
      var clock = 1_764_000_000.0
      for _ in 0..<rng.int(1...40) {
        clock += Double(rng.int(0...4000)) / 1000
        var offsets: [Double] = []
        var at = 0.0
        for _ in 0..<rng.int(0...12) {
          at += Double(rng.int(0...200)) / 1000
          offsets.append(rng.int(0...9) == 0 ? at - 0.5 : at)
        }
        strokes.append(["began": clock, "offsets": offsets])
      }
      // The app's playback over the numbers as the page's JSON carries them (Foundation writes a double in 15 digits).
      let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: data(strokes)) as? [[String: Any]])
      let app = try sent.map { stroke in
        BoardPlayback.Stroke(
          began: try XCTUnwrap(stroke["began"] as? Double),
          offsets: try XCTUnwrap(stroke["offsets"] as? [Any]).map { try XCTUnwrap(($0 as? NSNumber)?.doubleValue) })
      }
      let expected = BoardPlayback(app)
      let (playback, answer) = try load(strokes)
      XCTAssertEqual(playback, expected, "seed \(seed)")
      XCTAssertEqual(try json(answer) as NSDictionary, try json(WebPlayback.summary(expected)) as NSDictionary)
      var t = -0.1
      while t <= expected.length + 0.2 {
        let frame = expected.frame(at: t)
        let asked = try json(WebPlayback.frame(playback, at: t))
        XCTAssertEqual(asked["shown"] as? [Int], frame.shown, "seed \(seed) at \(t)")
        XCTAssertEqual(
          asked["partial"] as? [String: Int], frame.partial.map { ["index": $0.index, "points": $0.points] })
        XCTAssertEqual(asked["latest"] as? Int, expected.latest(at: t))
        t += 0.05
      }
    }
  }

  /// A stroke with no time, or a time that isn't one, fails out loud with nothing loaded.
  func testUnreadableStrokesSaySo() throws {
    func error(_ object: Any) throws -> String? {
      let loaded = WebPlayback.load(try data(object))
      XCTAssertNil(loaded.playback)
      return loaded.answer["error"] as? String
    }
    XCTAssertEqual(try error(["nothing": 1]), "no strokes")
    XCTAssertEqual(try error(["strokes": [["began": 1.0], ["offsets": [0]]]]), "stroke 1 has no began")
    XCTAssertEqual(try error(["strokes": [["began": "soon"]]]), "stroke 0 has no began")
    XCTAssertEqual(
      try error(["strokes": [["began": 1.0, "offsets": [0, "x"]]]]), "stroke 0 has an offset that is not a number")
    XCTAssertEqual(WebPlayback.load(Data("not json".utf8)).answer["error"] as? String, "no strokes")
    // Left out, empty or null offsets: the stroke appears at once (only the two 1 s gaps between them play).
    let (playback, _) = try load([["began": 5.0], ["began": 6.0, "offsets": []], ["began": 7.0, "offsets": NSNull()]])
    XCTAssertEqual(playback.length, 2)
    XCTAssertEqual(playback.timed, 0)
  }

  /// A tap means the stroke with the nearest point within reach, as the app's playback picks it.
  func testNearestIsTheApps() throws {
    let strokes: [[String: Any]] = [
      ["index": 0, "points": [[0, 0], [100, 0]]],
      ["index": 3, "points": [[0, 30], [100, 30]]],
    ]
    func asked(_ x: Double, _ y: Double, _ reach: Double) throws -> Any? {
      try json(WebPlayback.nearest(data(["x": x, "y": y, "reach": reach, "strokes": strokes])))["index"]
    }
    XCTAssertEqual(try asked(50, 10, 24) as? Int, nil)  // nearest point (0 or 100) is more than 24 away
    XCTAssertEqual(try asked(5, 10, 24) as? Int, 0)
    XCTAssertEqual(try asked(5, 22, 24) as? Int, 3)
    XCTAssertTrue(try asked(500, 500, 24) is NSNull)
    XCTAssertEqual(WebPlayback.nearest(try data(["reach": 3]))["error"] as? String, "no x and y")
  }
}
