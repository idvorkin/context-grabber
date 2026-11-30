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
    XCTAssertEqual(row.chip?.label, "Page")
    XCTAssertEqual(row.chip?.icon, "doc.richtext")
    XCTAssertEqual(row.chip?.tint, .blue)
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
    XCTAssertEqual(row.chip?.label, "PR")
    XCTAssertNil(row.chip?.icon)
    XCTAssertEqual(row.chip?.tint, .gray)
  }

  func testMalformedChipsLeaveTheThreadAndValidLink() throws {
    for chip in [#"{"icon": "doc"}"#, #"{"label": "Page", "icon": 5}"#, #"{"label": "Page", "tint": true}"#] {
      let row = try XCTUnwrap(list(#"{"key": "a", "chip": \#(chip), "link": {"url": "https://a.b/c"}}"#).first)
      XCTAssertEqual(row.key, "a")
      XCTAssertNil(row.chip, chip)
      XCTAssertEqual(row.link?.url.absoluteString, "https://a.b/c")
    }
  }

  func testOnlyAWebAddressIsALink() {
    for bad in [
      "javascript:alert(1)", "file:///etc/passwd", "grabbernative://chat", "https:///missing-host", "not a url", "",
      "https://example.com/blog page", "https://example.com/bad%2", " https://example.com",
    ] {
      let rows = list(#"{"key": "a", "link": {"url": "\#(bad)"}}"#)
      XCTAssertEqual(rows.count, 1, bad)
      XCTAssertNil(rows.first?.link, bad)
    }
  }

  func testMalformedLinkLabelsLeaveTheThreadAndValidChip() throws {
    for label in ["{}", #""  ""#] {
      let row = try XCTUnwrap(
        list(#"{"key": "a", "chip": {"label": "Page"}, "link": {"url": "https://a.b/c", "label": \#(label)}}"#).first)
      XCTAssertEqual(row.key, "a")
      XCTAssertNil(row.link, label)
      XCTAssertEqual(row.chip?.label, "Page")
    }
  }

  func testALinkWithoutALabelIsNamedByItsHostAndPath() throws {
    for (url, expected) in [
      ("https://idvorkin.com/ai-journal", "idvorkin.com/ai-journal"),
      ("http://example.com", "example.com"),
      ("http://example.com/", "example.com/"),
      ("https://example.com/blog%20page/?q=a#b", "example.com/blog page/"),
    ] {
      let row = try XCTUnwrap(list(#"{"key": "a", "link": {"url": "\#(url)"}}"#).first)
      XCTAssertEqual(row.link?.label, expected)
      XCTAssertEqual(row.link?.url.absoluteString, url)
    }
  }

  func testNullOptionalFieldsUseTheSameDefaultsAsMissingFields() throws {
    let row = try XCTUnwrap(
      list(
        #"{"key": "a", "chip": {"label": "Page", "icon": null, "tint": null}, "link": {"url": "https://a.b/c", "label": null}}"#
      ).first)
    XCTAssertNil(row.chip?.icon)
    XCTAssertEqual(row.chip?.tint, .gray)
    XCTAssertEqual(row.link?.label, "a.b/c")
  }

  func testPrivateCockpitLinksRequireAServerLabel() throws {
    let lavish = "https://C-5004.SQUEAKER-TEETH.TS.NET.:8444/review/page"
    let thread = "https://c-5004.squeaker-teeth.ts.net/#thread/a"
    for url in [lavish, thread] {
      let unnamed = try XCTUnwrap(list(#"{"key": "a", "link": {"url": "\#(url)"}}"#).first)
      XCTAssertNil(unnamed.link)
      let named = try XCTUnwrap(list(#"{"key": "a", "link": {"url": "\#(url)", "label": "Larry’s page"}}"#).first)
      XCTAssertEqual(named.link?.label, "Larry’s page")
      XCTAssertEqual(named.link?.url.absoluteString, url)
    }
  }

  func testArchivingReadingAndDecliningKeepTheChipAndLink() throws {
    let row = try XCTUnwrap(
      list(
        #"{"key": "p", "unread": 2, "looks_done": true, "chip": {"label": "Page"}, "link": {"url": "https://a.b/c"}}"#
      ).first)
    let archived = row.archiving(true)
    for changed in [archived, archived.archiving(false), row.read(), row.declined()] {
      XCTAssertEqual(changed.chip?.label, "Page")
      XCTAssertNil(changed.chip?.icon)
      XCTAssertEqual(changed.chip?.tint, .gray)
      XCTAssertEqual(changed.link?.url.absoluteString, "https://a.b/c")
      XCTAssertEqual(changed.link?.label, "a.b/c")
    }
  }
}
