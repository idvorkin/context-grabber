//  Bead context-grabber-ky59: BoardOpsTests' one case that sends through the Inbox (`InboxItem`, `ChatSend`, which
//  live in ContextCore, not BoardCore), so BoardOpsTests itself runs with the board's tests (`just board-test`).

import Foundation
import XCTest

@testable import ContextCore

#if canImport(CoreGraphics)
  import CoreGraphics
#endif

final class BoardOpsInboxTests: XCTestCase {
  func testTheTurnMessageCarriesRevResultAndEventsButTheStrokesDont() throws {
    let report = BoardTurnReport(
      rev: 12, opResult: BoardOps.Result(label: "room", ok: false, rev: 11, reason: "stale"),
      events: [.pen(down: true, idleMs: 0, t: 1)], eventsDropped: 2)
    let picture = WhiteboardPicture(
      board: "b1", title: "Plan", rect: CGRect(x: 0, y: 0, width: 10, height: 10), scale: 1, pictureID: "p1",
      report: report)
    let item = InboxItem(id: "p1", kind: .image, sharedAt: 1, note: "turn", thread: "t1", whiteboard: picture)
    let message = try ChatSend.messageRequest(item, attachment: "r", cockpit: "https://c.example")
    let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(message.httpBody)) as? [String: Any])
    XCTAssertEqual(body["rev"] as? Int, 12)
    XCTAssertEqual(
      body["op_result"] as? NSDictionary, ["label": "room", "ok": false, "rev": 11, "reason": "stale"] as NSDictionary)
    XCTAssertEqual((body["events"] as? [[String: Any]])?.count, 1)
    XCTAssertEqual(body["events_dropped"] as? Int, 2)
    XCTAssertEqual(body["board"] as? String, "b1")

    let strokes = try WhiteboardStrokes.request(picture: picture, strokes: [], cockpit: "https://c.example")
    let strokesBody = try XCTUnwrap(
      JSONSerialization.jsonObject(with: XCTUnwrap(strokes.httpBody)) as? [String: Any])
    XCTAssertNil(strokesBody["rev"])
    XCTAssertNil(strokesBody["events"])

    // An outbox item keeps its report, and one written before reports still reads.
    let back = try JSONDecoder().decode(WhiteboardPicture.self, from: JSONEncoder().encode(picture))
    XCTAssertEqual(back.report, report)
    let old = try JSONDecoder().decode(
      WhiteboardPicture.self,
      from: Data(
        #"{"board":"b1","picture_id":"p","title":"T","frame":{"x":0,"y":0,"w":1,"h":1,"scale":1}}"#.utf8))
    XCTAssertNil(old.report)
  }
}
