// #1564, stories 1705 and 1706: a thread's chip and link from the Cockpit's thread list. The expectations come from the
// spec ("A thread's chip and link"): optional, shown as given, unknown colour is grey, non-web links dropped, an
// older Cockpit or a malformed field changes nothing.

import XCTest

@testable import ContextCore

final class ChatThreadChipTests: XCTestCase {
  private func list(_ thread: String) -> [ChatSummary] {
    let body = "{\"ok\": true, \"threads\": [" + thread + "]}"
    return ChatWire.summaries(Data(body.utf8)) ?? []
  }

  func testAPageChatCarriesItsChipAndLink() throws {
    let rows = list(
      #"{"key": "p", "title": "Page chat: blog", "last_ts": "2026-11-30T06:33:00-08:00", "chip": {"label": "Page", "icon": "doc.richtext", "tint": "blue"}, "link": {"url": "https://idvorkin.com/blog-editing-workflow", "label": "blog-editing-workflow"}}"#
    )
    let row = try XCTUnwrap(rows.first)
    XCTAssertEqual(row.chip, ChatThreadChip(label: "Page", icon: "doc.richtext", tint: .blue))
    XCTAssertEqual(row.link?.url.absoluteString, "https://idvorkin.com/blog-editing-workflow")
    XCTAssertEqual(row.link?.label, "blog-editing-workflow")
  }

  func testAnOlderCockpitsThreadHasNeither() throws {
    let row = try XCTUnwrap(list(#"{"key": "a", "title": "A"}"#).first)
    XCTAssertNil(row.chip)
    XCTAssertNil(row.link)
  }

  func testAnUnknownColourIsGreyAndTheSymbolIsOptional() throws {
    let row = try XCTUnwrap(list(#"{"key": "a", "chip": {"label": "PR", "tint": "magenta"}}"#).first)
    XCTAssertEqual(row.chip, ChatThreadChip(label: "PR", icon: nil, tint: .gray))
  }

  func testAChipWithoutALabelIsDroppedAndTheThreadStillLists() throws {
    let rows = list(#"{"key": "a", "title": "A", "chip": {"icon": "doc"}}"#)
    XCTAssertEqual(rows.map(\.key), ["a"])
    XCTAssertNil(rows[0].chip)
  }

  func testOnlyAWebAddressIsALink() {
    for bad in ["javascript:alert(1)", "file:///etc/passwd", "grabbernative://chat", "not a url", ""] {
      let rows = list(#"{"key": "a", "link": {"url": "\#(bad)"}}"#)
      XCTAssertEqual(rows.count, 1, bad)
      XCTAssertNil(rows.first?.link, bad)
    }
  }

  func testALinkWithoutALabelIsNamedByItsHostAndPath() throws {
    let row = try XCTUnwrap(list(#"{"key": "a", "link": {"url": "https://idvorkin.com/ai-journal"}}"#).first)
    XCTAssertEqual(row.link?.label, "idvorkin.com/ai-journal")
    let bare = try XCTUnwrap(list(#"{"key": "b", "link": {"url": "http://example.com/"}}"#).first)
    XCTAssertEqual(bare.link?.label, "example.com")
  }

  func testArchivingReadingAndDecliningKeepTheChipAndLink() throws {
    let row = try XCTUnwrap(
      list(
        #"{"key": "p", "unread": 2, "looks_done": true, "chip": {"label": "Page"}, "link": {"url": "https://a.b/c"}}"#
      ).first)
    for changed in [row.archiving(true), row.read(), row.declined()] {
      XCTAssertEqual(changed.chip, row.chip)
      XCTAssertEqual(changed.link, row.link)
    }
  }
}
