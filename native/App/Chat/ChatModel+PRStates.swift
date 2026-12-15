//  ChatModel: A pull request's state on its chip (#736, option C).

import ContextCore
import Foundation

extension ChatModel {
  // MARK: A pull request's state on its chip (#736, option C)

  /// The links as their chips read, with the states known so far.
  func withStates(_ links: [ChatLink]) -> [ChatLink] { ChatPRStates.applied(prStates, to: links) }

  /// Asks the Cockpit for these PRs' states until cancelled: the open thread's and a wide list's `.task`.
  /// ponytail: polls every 30 s (5 s while a ref is pending); /pr-states/stream (SSE, snapshot then deltas, resumed by
  /// Last-Event-ID, ends after 10 min) would flip a chip at once — the upgrade if half a minute feels slow.
  func watchPRStates(_ refs: [String], from place: String) async {
    guard !refs.isEmpty else { return }
    while !Task.isCancelled {
      let pending = await readPRStates(refs, from: place)
      try? await Task.sleep(for: .seconds(pending ? ChatPRStates.pendingSeconds : ChatPRStates.pollSeconds))
    }
  }

  /// One check; true when the Cockpit is still looking a ref up. Offline or with no address it asks nothing.
  private func readPRStates(_ refs: [String], from place: String) async -> Bool {
    guard !inbox.offline, cockpit != ChatCockpit.nowhere else { return false }
    do {
      let (data, response) = try await CockpitHTTP.data(for: try ChatPRStates.request(refs, cockpit: cockpit))
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard status == 200, let answer = ChatPRStates.parse(data) else {
        let said = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
        let why = status == 200 ? "bad answer: \(said ?? "unreadable")" : "HTTP \(status)"
        prStatesFailed(why, refs: refs.count, from: place)
        return false
      }
      if prWatch.answered(refs, answer) { prStates = prWatch.states }
      return answer.pending
    } catch is CancellationError {
    } catch let error as URLError where error.code == .cancelled {
    } catch {
      prStatesFailed(error.localizedDescription, refs: refs.count, from: place)
    }
    return false
  }

  /// The chips keep what they showed; only the log hears of it, once until a check succeeds.
  private func prStatesFailed(_ why: String, refs: Int, from place: String) {
    guard prWatch.failed() else { return }
    log.event("chat", ["action": "pr_states_failed", "reason": why, "refs": refs, "from": place])
  }
}
