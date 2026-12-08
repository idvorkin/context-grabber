//  Bead context-grabber-ky59: BoardDebugTimingTests' cases that send to the Cockpit (`InboxItem`, `ChatSend`,
//  `BoardEventsSend.request`, which live in ContextCore, not BoardCore), so BoardDebugTimingTests itself runs with the board's tests (`just board-test`).
//  Story 1112 (bead context-grabber-7zmj) and story 1101.

import Foundation
import XCTest

@testable import ContextCore

#if canImport(CoreGraphics)
  import CoreGraphics
#endif

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

final class BoardDebugTimingInboxTests: XCTestCase {
  func testThePicturesMessageCarriesItsBuildAndTimings() throws {
    var picture = WhiteboardPicture(
      board: "b1", title: "Plan", rect: CGRect(x: 0, y: 0, width: 100, height: 50), scale: 2, pictureID: "p1",
      report: BoardTurnReport(
        rev: 3,
        events: [
          .pen(down: true, idleMs: 0, t: 900),
          .mic(BoardMicTiming(on: 1000, since: 1000, words: 1400, off: 5000, text: 5600, sent: 6100, chars: 12)),
        ]))
    picture.build = "abc1234 main"
    picture.report?.events.append(
      .post(
        BoardPostTiming(
          t: 6500, build: "abc1234 main", from: "button", renderMs: 40, encodeMs: 25, strokesMs: 120, uploadMs: 230,
          bytes: 81_000)))
    let item = InboxItem(id: "p1", kind: .image, sharedAt: 6500, note: "Your turn", thread: "t9", whiteboard: picture)
    let request = try ChatSend.messageRequest(item, attachment: "r", cockpit: "https://c.example")
    let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    XCTAssertEqual(body["build"] as? String, "abc1234 main")
    XCTAssertEqual(body["rev"] as? Int, 3)
    let events = try XCTUnwrap(body["events"] as? [[String: Any]])
    XCTAssertEqual(events.map { $0["type"] as? String }, ["pen", "mic", "post"])
    XCTAssertEqual(
      events[2] as NSDictionary,
      [
        "type": "post", "t": 6500, "build": "abc1234 main", "from": "button", "render_ms": 40, "encode_ms": 25,
        "strokes_ms": 120, "upload_ms": 230, "bytes": 81_000,
      ] as NSDictionary)
  }

  /// Story 1101: every picture's message names the board, on a thread already started as on the first, from the outbox.
  func testEveryPicturesMessageCarriesTheBoardsName() throws {
    let picture = WhiteboardPicture(
      board: "b1", title: "Ink lab", rect: CGRect(x: 0, y: 0, width: 10, height: 10), scale: 1, pictureID: "p1")
    let queued = try JSONDecoder().decode(WhiteboardPicture.self, from: JSONEncoder().encode(picture))
    for thread in ["t9", nil] {
      let item = InboxItem(id: "p1", kind: .image, sharedAt: 1, note: "n", thread: thread, whiteboard: queued)
      let request = try ChatSend.messageRequest(item, attachment: "r", cockpit: "https://c.example")
      let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
      XCTAssertEqual(body["board_title"] as? String, "Ink lab", "thread \(thread ?? "new")")
    }
    let strokes = try WhiteboardStrokes.request(picture: picture, strokes: [], cockpit: "https://c.example")
    let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(strokes.httpBody)) as? [String: Any])
    XCTAssertEqual(sent["board_title"] as? String, "Ink lab")
    let unnamed = WhiteboardPicture(board: "b1", title: "", rect: .zero, scale: 1)
    XCTAssertNil(unnamed.wire["board_title"], "no name, no field")
  }

  func testEventsSentBetweenTurnsNameTheBuild() throws {
    let request = try BoardEventsSend.request(
      board: "b1", report: BoardTurnReport(rev: 1), cockpit: "https://c.example", build: "abc1234 main")
    let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    XCTAssertEqual(body["build"] as? String, "abc1234 main")
    XCTAssertEqual(body["board"] as? String, "b1")
  }
}
