//  ChatModel: The list: its reads, their problems, the outage and the retry.

import BugKit
import ContextCore
import Foundation

extension ChatModel {
  // MARK: The list

  private func watchReadFailed(_ why: String) {
    guard !watchReadFailing else { return }
    watchReadFailing = true
    log.event("chat", ["action": "watch_read_failed", "reason": why])
  }

  func readWatchThreads(timeout: TimeInterval) async -> [ChatSummary]? {
    guard !inbox.offline, cockpit != ChatCockpit.nowhere else { return nil }
    let ticket = listOrder.start()
    let rows: [ChatSummary]
    do {
      let read = try await readList(timeout: timeout)
      guard let fresh = read.rows else {
        // Only the watch hears this failure: it moves nothing, so an older phone read may still land (story 2001).
        watchReadFailed("HTTP \(read.status)")
        return nil
      }
      rows = fresh
      watchReadFailing = false
    } catch {
      // Only the watch hears this failure: it moves nothing, so an older phone read may still land (story 2001).
      watchReadFailed(error.localizedDescription)
      return nil
    }
    // In the order of the phone's own reads, so the watch never gets an older list than the phone has (story 2001).
    return ChatReadClock.watchList(listOrder.finish(ticket), read: rows, shown: threads) { landed in
      threads = shown(landed)
      listReadLanded()
      return threads
    }
  }

  func refreshList(reason: String) async {
    inbox.reload()
    showWaitingActions()
    guard !inbox.offline else { return }
    // Story 1709: what waited goes first, so the list read after it shows its effect.
    await sendWaitingActions(why: reason)
    guard cockpit != ChatCockpit.nowhere else {
      return listFailed(ChatCockpit.noAddress, reason: reason, kind: .other, problem: ChatCockpit.noAddress)
    }
    let ticket = listOrder.start()
    do {
      let (read, _, status) = try await readList(step: TraceStep.listRead(reason: reason))
      // An older read finishing after a newer one has shown never puts its answer or problem back (exg6).
      guard listOrder.mayShow(ticket) else {
        return await refreshOvertaken(ticket, reason: reason)
      }
      guard let rows = read else {
        if CockpitDown.isDown(status: status) {
          return listDownFailed(CockpitDown.how(status: status), why: "HTTP \(status)", reason: reason)
        }
        return listFailed(
          "the Cockpit answered HTTP \(status)", reason: reason, kind: CockpitOutage.kind(status: status))
      }
      listOrder.landed(ticket)
      threads = shown(rows)
      listReadLanded()
      if reason == "pull" { archiveProblem = nil }
      // On screen is seen: a reply shown in the list never notifies later. A refresh behind Home does not count.
      if listOnScreen { recordShown(rows) }
      // #878: the rows' *Decision waiting* and the Decisions row come from the open asks.
      await decisions.refresh(reason: reason)
      log.event(
        "chat",
        [
          "action": "refreshed", "why": reason, "threads": rows.count,
          "unread": rows.filter { !$0.done && $0.unread > 0 }.count,
        ])
    } catch  where ChatReadOrder.isCancellation(error) {
      // Leaving the list mid-read, or iOS cutting it short, is not a failure: what the list showed stays (exg6).
      log.event("chat", ["action": "refresh_cancelled", "why": reason])
    } catch {
      guard listOrder.mayShow(ticket) else {
        return await refreshOvertaken(ticket, reason: reason)
      }
      if CockpitDown.isDown(error) {
        return listDownFailed(CockpitDown.how(error), why: error.localizedDescription, reason: reason)
      }
      listFailed(
        error.localizedDescription, reason: reason, kind: CockpitOutage.kind(error),
        problem: CockpitReach.problem(error, otherwise: Self.listFailure))
    }
  }

  /// A list read is what shows now, so the list has no problem and any outage is over.
  func listReadLanded() {
    logOutageEnded(changeProblems { $0.listLanded(now: Self.nowMs) })
  }

  /// A newer list read came first: the decisions are still read, and a retry goes on while no newer read has landed.
  private func refreshOvertaken(_ ticket: ChatReadClock.Ticket, reason: String) async {
    log.event("chat", ["action": "refresh_stale", "why": reason])
    await decisions.refresh(reason: reason)
    // Last, because `retryList` cancels the retry this runs in; one already cancelled has a newer retry.
    if reason == "retry", !Task.isCancelled, !listOrder.hasNewer(than: ticket) { retryList() }
  }

  /// The Cockpit's list with this phone's archive changes over it, nil when it could not be read, and the newest read's
  /// (bead context-grabber-zzri). The caller publishes it with no await in between. `step`: how it is timed, if at all
  /// (story 1921).
  func readList(
    timeout: TimeInterval? = nil, step: TraceStep? = nil
  ) async throws -> (rows: [ChatSummary]?, newest: [ChatSummary]?, status: Int) {
    let epoch = archiver.epoch
    let ticket = listCache.start()
    var request = try ticket.poll.request(cockpit: cockpit)
    if let timeout { request.timeoutInterval = timeout }
    let (data, response) = try await AppTracing.data(for: request, step: step)
    let http = response as? HTTPURLResponse
    let status = http?.statusCode ?? 0
    // A 304 is the list held, unchanged: the rows last read, with this phone's archive changes over them.
    guard
      let answer = listCache.answered(
        ticket, status: status, etag: http?.value(forHTTPHeaderField: "ETag"),
        decoded: status == 200 ? ChatWire.summaries(data) : nil)
    else { return (nil, nil, status) }
    // Started before an archive change or its answer, it would put the thread back where it was: read again.
    if !archiver.isCurrent(epoch) { return try await readList(timeout: timeout, step: step) }
    return (archiver.overlaid(answer.rows), archiver.overlaid(answer.newest), 200)
  }

  private static let listFailure = ChatReadProblems.listFailure

  private func listFailed(_ why: String, reason: String, kind: CockpitOutage.Kind, problem: String? = nil) {
    let shown = problem ?? "\(Self.listFailure): \(why)"
    let failure = changeProblems { $0.listFailed(shown, kind: kind, now: Self.nowMs) }
    fileOutage(failure.report)
    log.event("chat", ["action": "refresh_failed", "why": reason, "reason": why])
    if failure.retry { retryList() }
  }

  /// Stories 1604–1606: the list's read found the Cockpit down. The banner, with the rows last read kept under it,
  /// shows at once on an empty list, else at the second failure in a row; the list keeps reading meanwhile.
  private func listDownFailed(_ how: String, why: String, reason: String) {
    let failure = changeProblems {
      $0.listDown(how, loaded: !threads.isEmpty, now: Self.nowMs, timeZone: .current)
    }
    fileOutage(failure.report)
    log.event(
      "chat",
      [
        "action": "refresh_failed", "why": reason, "reason": why, "down": true, "shown": failure.shown,
        "failures": failure.failures,
      ])
    retryList()
  }

  /// Story 1602: while the Cockpit is away the list reads again until it reads or the list leaves the screen.
  private func retryList() {
    guard listOnScreen else { return }
    listRetry?.cancel()
    listRetry = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.listRetrySeconds))
      guard let self, !Task.isCancelled, self.listOnScreen, self.problems.listKeepsRetrying else { return }
      await self.refreshList(reason: "retry")
    }
  }

  /// Story 1136: an outage that has lasted long enough files its one report, with the screen's context.
  func fileOutage(_ outage: ChatReadProblems.OutageReport?) {
    guard let outage else { return }
    log.event(
      "chat",
      [
        "action": "cockpit_outage", "state": "filed", "ms": outage.ms, "failures": outage.failures,
        "where": outage.context,
      ])
    var fields: [String: JSONValue] = outage.thread.map { ["thread": .string($0)] } ?? ["cockpit": .string(cockpit)]
    fields["outage_ms"] = .int(Int(outage.ms))
    fields["failures"] = .int(outage.failures)
    let report = BugProblem.grabber(outage.message, context: outage.context, extra: fields)
    Task { await BugProblemFiler.current?.file(report) }
  }

  /// Story 1136: a read got through, so any outage is over.
  func logOutageEnded(_ ended: CockpitOutage.Ended?) {
    guard let ended else { return }
    log.event(
      "chat",
      ["action": "cockpit_outage", "state": "ended", "ms": ended.ms, "failures": ended.failures, "filed": ended.filed])
  }

  static var nowMs: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
}
