// Stories 1751 and 2051 (bead context-grabber-3hcl): the most recently started Chats read can land and ask after a new
// chat waiting on the iPhone. The oracle is the spec's *A new chat*: every time Chats loads, the watch asks
// the iPhone where that chat is; a read overtaken by a newer one changes nothing.

import Foundation
import WatchRelayKit
import XCTest

/// A fetch the test answers when it chooses, so two reads can overlap.
@MainActor
private final class Gate {
  private var waiting: [CheckedContinuation<String, Never>] = []
  /// Tests waiting in `arrived`, each woken by the fetch that makes its count, or by its alarm with the count then.
  private var counting: [(id: UUID, count: Int, wake: CheckedContinuation<Int?, Never>)] = []
  var count: Int { waiting.count }

  func fetch() async -> String {
    await withCheckedContinuation {
      waiting.append($0)
      let due = counting.filter { $0.count <= waiting.count }
      counting.removeAll { due.map(\.id).contains($0.id) }
      due.forEach { $0.wake.resume(returning: nil) }
    }
  }

  /// Returns once `n` fetches wait on the gate, signalled by the fetch itself; fails after `timeout` real seconds,
  /// which a hang reaches and load does not (bead context-grabber-qret: the yield spin it replaces hung instead).
  func arrived(_ n: Int, timeout: Duration = .seconds(30), file: StaticString = #filePath, line: UInt = #line) async {
    guard count < n else { return }
    let id = UUID()
    let alarm = Task { @MainActor in
      try await Task.sleep(for: timeout)
      self.giveUp(id)
    }
    let shortBy = await withCheckedContinuation { counting.append((id, n, $0)) }
    alarm.cancel()
    if let had = shortBy { XCTFail("only \(had) of \(n) fetches came in \(timeout)", file: file, line: line) }
  }

  private func giveUp(_ id: UUID) {
    guard let index = counting.firstIndex(where: { $0.id == id }) else { return }
    counting.remove(at: index).wake.resume(returning: waiting.count)
  }

  func answer(_ index: Int, with value: String) {
    waiting[index].resume(returning: value)
  }
}

@MainActor
final class WatchChatsReadsTests: XCTestCase {
  private var landAttempts: [String] = []
  private var asks: [String] = []

  private func read(
    _ name: String, using reads: WatchChatsReads, fetch: () async -> String, counts: Bool = true
  ) async {
    await reads.read(
      fetch: fetch,
      land: { answer in
        self.landAttempts.append(answer)
        return counts
      },
      thenAsk: { self.asks.append(name) })
  }

  private func waitFor(_ gate: Gate, fetches n: Int, file: StaticString = #filePath, line: UInt = #line) async {
    await gate.arrived(n, file: file, line: line)
  }

  func testAReadAloneLandsAndAsksOnce() async {
    let reads = WatchChatsReads()
    await read("refresh", using: reads, fetch: { "list" })
    XCTAssertEqual(landAttempts, ["list"])
    XCTAssertEqual(asks, ["refresh"])
  }

  func testAReloadDuringARefreshAsksOnceAndTheRefreshNeither() async {
    let reads = WatchChatsReads()
    let gate = Gate()
    let refresh = Task { await self.read("refresh", using: reads, fetch: gate.fetch) }
    await waitFor(gate, fetches: 1)
    // A read mark's reload starts while the refresh waits on the iPhone.
    let reload = Task { await self.read("reload", using: reads, fetch: gate.fetch) }
    await waitFor(gate, fetches: 2)
    gate.answer(1, with: "reload")
    await reload.value
    XCTAssertEqual(landAttempts, ["reload"])
    XCTAssertEqual(asks, ["reload"], "the reload asks while the refresh still waits")
    gate.answer(0, with: "refresh")
    await refresh.value
    XCTAssertEqual(landAttempts, ["reload"], "an older answer never lands over a newer one")
    XCTAssertEqual(asks, ["reload"])
  }

  func testTheOvertakingReadAsksEvenWhenTheOlderOneComesBackFirst() async {
    let reads = WatchChatsReads()
    let gate = Gate()
    let refresh = Task { await self.read("refresh", using: reads, fetch: gate.fetch) }
    await waitFor(gate, fetches: 1)
    let reload = Task { await self.read("reload", using: reads, fetch: gate.fetch) }
    await waitFor(gate, fetches: 2)
    gate.answer(0, with: "refresh")
    await refresh.value
    XCTAssertTrue(landAttempts.isEmpty, "the overtaken refresh doesn't land")
    XCTAssertTrue(asks.isEmpty, "the overtaken refresh doesn't ask")
    gate.answer(1, with: "reload")
    await reload.value
    XCTAssertEqual(landAttempts, ["reload"])
    XCTAssertEqual(asks, ["reload"])
  }

  func testAReadThatDoesntCountNeverAsks() async {
    let reads = WatchChatsReads()
    await read("refresh", using: reads, fetch: { "cancelled" }, counts: false)
    XCTAssertEqual(landAttempts, ["cancelled"])
    XCTAssertTrue(asks.isEmpty)
  }
}
