// Stories 1751 and 2051 (bead context-grabber-3hcl): a new chat waiting on the iPhone is asked after by whichever Chats
// read lands last. The oracle is the spec's *A new chat*: every time Chats loads, whatever loaded it, the watch asks
// the iPhone where that chat is; a read overtaken by a newer one changes nothing.

import WatchRelayKit
import XCTest

/// A fetch the test answers when it chooses, so two reads can overlap.
@MainActor
private final class Gate {
  private var waiting: [CheckedContinuation<String, Never>] = []
  var count: Int { waiting.count }

  func fetch() async -> String {
    await withCheckedContinuation { waiting.append($0) }
  }

  func answer(_ index: Int, with value: String) {
    waiting[index].resume(returning: value)
  }
}

@MainActor
final class WatchChatsReadsTests: XCTestCase {
  private var landed: [String] = []
  private var asks = 0

  private func read(_ reads: WatchChatsReads, _ fetch: () async -> String, counts: Bool = true) async -> Bool {
    await reads.read(
      fetch: fetch,
      land: { answer in
        self.landed.append(answer)
        return counts
      },
      thenAsk: { self.asks += 1 })
  }

  private func waitFor(_ gate: Gate, fetches n: Int) async {
    while gate.count < n { await Task.yield() }
  }

  func testAReadAloneLandsAndAsksOnce() async {
    let reads = WatchChatsReads()
    let ok = await read(reads, { "list" })
    XCTAssertTrue(ok)
    XCTAssertEqual(landed, ["list"])
    XCTAssertEqual(asks, 1)
  }

  func testAReloadDuringARefreshAsksOnceAndTheRefreshNeither() async {
    let reads = WatchChatsReads()
    let gate = Gate()
    let refresh = Task { await self.read(reads, gate.fetch) }
    await waitFor(gate, fetches: 1)
    // A read mark's reload starts while the refresh waits on the iPhone.
    let reload = Task { await self.read(reads, gate.fetch) }
    await waitFor(gate, fetches: 2)
    gate.answer(1, with: "reload")
    let reloadLanded = await reload.value
    gate.answer(0, with: "refresh")
    let refreshLanded = await refresh.value
    XCTAssertTrue(reloadLanded)
    XCTAssertFalse(refreshLanded, "overtaken")
    XCTAssertEqual(landed, ["reload"], "an older answer never lands over a newer one")
    XCTAssertEqual(asks, 1, "the waiting chat is asked after once, by the read that landed")
  }

  func testTheOvertakingReadAsksEvenWhenTheOlderOneComesBackFirst() async {
    let reads = WatchChatsReads()
    let gate = Gate()
    let refresh = Task { await self.read(reads, gate.fetch) }
    await waitFor(gate, fetches: 1)
    let reload = Task { await self.read(reads, gate.fetch) }
    await waitFor(gate, fetches: 2)
    gate.answer(0, with: "refresh")
    _ = await refresh.value
    XCTAssertEqual(asks, 0, "the overtaken refresh doesn't ask")
    gate.answer(1, with: "reload")
    _ = await reload.value
    XCTAssertEqual(landed, ["reload"])
    XCTAssertEqual(asks, 1)
  }

  func testAReadThatDoesntCountNeverAsks() async {
    let reads = WatchChatsReads()
    let ok = await read(reads, { "cancelled" }, counts: false)
    XCTAssertFalse(ok)
    XCTAssertEqual(asks, 0)
  }
}
