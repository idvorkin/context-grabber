import XCTest

@testable import ContextCore

/// Story 1798 (context-grabber-p5s4): an open chat's header shows the chips its row shows, from each read of the thread.
/// Real answers from the live Cockpit on 2026-12-06 (last two messages kept, texts redacted): the Mac builder thread
/// igor2-88g.2035, which wears *MacBook Pro*, and igor2-88g.2044, which Igor started and wears none.
final class ChatThreadHeaderChipsTests: XCTestCase {
  private func answer(_ key: String) throws -> Data {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("Fixtures/chat-thread-chips.json")
    let all = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    let answers = try XCTUnwrap(all["answers"] as? [String: Any])
    return try JSONSerialization.data(withJSONObject: try XCTUnwrap(answers[key]))
  }

  func testAMacThreadsReadCarriesItsMachineChip() throws {
    var poll = ChatThreadPoll()
    XCTAssertNil(poll.chips, "nothing read: the row speaks for it")
    _ = poll.apply(status: 200, etag: nil, body: try answer("igor2-88g.2035"))
    let chips = try XCTUnwrap(poll.chips)
    XCTAssertEqual(chips.map(\.label), ["MacBook Pro"])
    XCTAssertEqual(chips.first?.icon, "laptopcomputer")
    XCTAssertEqual(chips.first?.tint, .purple)
  }

  func testAThreadIgorStartedHasNoChipsOnceRead() throws {
    var poll = ChatThreadPoll()
    _ = poll.apply(status: 200, etag: nil, body: try answer("igor2-88g.2044"))
    XCTAssertEqual(poll.chips, [], "absent is none, never the row's old ones")
  }

  func testTheNextReadShowsTheChipsTheThreadHasNow() throws {
    var poll = ChatThreadPoll()
    _ = poll.apply(status: 200, etag: nil, body: try answer("igor2-88g.2035"))
    var gone = try XCTUnwrap(try JSONSerialization.jsonObject(with: try answer("igor2-88g.2035")) as? [String: Any])
    gone["chips"] = nil
    gone["chip"] = nil
    _ = poll.apply(status: 200, etag: nil, body: try JSONSerialization.data(withJSONObject: gone))
    XCTAssertEqual(poll.chips, [])
  }

  func testAnUnchangedOrFailedReadKeepsWhatTheHeaderShows() throws {
    var poll = ChatThreadPoll()
    _ = poll.apply(status: 200, etag: "e1", body: try answer("igor2-88g.2035"))
    _ = poll.apply(status: 304, etag: "e1", body: Data())
    XCTAssertEqual(poll.chips?.map(\.label), ["MacBook Pro"])
    _ = poll.apply(status: 503, etag: nil, body: Data())
    XCTAssertEqual(poll.chips?.map(\.label), ["MacBook Pro"])
  }

  func testChipsComeInTheCockpitsOrderAndAMalformedOneIsLeftOut() {
    let body = Data(
      #"{"ok": true, "messages": [], "chips": [{"label": "MacBook Pro", "icon": "laptopcomputer"}, {"icon": "x"}, {"label": "Page"}]}"#
        .utf8)
    XCTAssertEqual(ChatThreadPoll.chips(body).map(\.label), ["MacBook Pro", "Page"])
    let older = Data(#"{"ok": true, "messages": [], "chip": {"label": "Page"}}"#.utf8)
    XCTAssertEqual(ChatThreadPoll.chips(older).map(\.label), ["Page"])
  }
}
