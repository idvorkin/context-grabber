//  Story 1376 (UI review 2026-12-13, finding 6; spec 2026-11-19-errors-file-themselves-design.md, *One look for every
//  error*): the errors at the top of the Boards list, each the app's one copyable card. The sync's is a short sentence,
//  with iCloud's own text behind Copy error, never on screen.

import BugKit
import ContextCore
import SwiftUI

extension WhiteboardStore {
  /// A failed sync as the list's card: the sentence says whether it will try again, the state says what iCloud said.
  /// It files only once the tries are spent (`BoardSyncShown`); while the sync tries again it is a blink.
  nonisolated static func syncProblem(_ failure: BoardSyncFailure, why: String, retryIn: Double?, failures: Int)
    -> BugProblem
  {
    var extra: [String: JSONValue] = [
      "why": .string(why), "step": .string(failure.step.rawValue), "failures": .int(failures),
      "pending": .int(failure.pending), "error": .string("\(failure.error)"),
      "code": .int((failure.error as NSError).code),
    ]
    if let retryIn { extra["retry_in"] = .double(retryIn) }
    if let board = failure.board { extra["board"] = .string(board) }
    if let save = failure.saveError { extra["save_error"] = .string("\(save)") }
    if let delete = failure.deleteError { extra["delete_error"] = .string("\(delete)") }
    return .grabber(
      BoardSyncShown.message(retryIn: retryIn), context: "WhiteboardListView.sync", extra: extra,
      autoFile: BoardSyncShown.files(retryIn: retryIn))
  }
}

/// The list's errors, in the order they are shown: a failed save, a link to a board that isn't here, a board's chat not
/// found, then the sync.
struct WhiteboardListProblems: View {
  let problems: [BugProblem?]
  let logger: BugLogger?

  var body: some View {
    // Keyed by where each one happened, so one card coming or going leaves the others' *Copied* as it was.
    ForEach(problems.compactMap { $0 }, id: \.context) { problem in
      BugProblemView(problem: problem, logger: logger)
    }
  }
}

#if DEBUG
  private enum ListProblemFixtures {
    static let cloudKitText =
      "<CKError 0x600000c3c0f0: \"Network Failure\" (4/-1003); \"A race with the connection inactivity monitor, "
      + "invalid entitlements or a cancelled request\">"

    static func failure(_ step: BoardSyncStep) -> BoardSyncFailure {
      BoardSyncFailure(
        why: "open", step: step, board: "board-1", pending: 1, firstOfLaunch: true,
        error: NSError(domain: "CKErrorDomain", code: 4, userInfo: [NSLocalizedDescriptionKey: cloudKitText]))
    }

    static let retrying = WhiteboardStore.syncProblem(failure(.list), why: "open", retryIn: 15, failures: 1)
    static let stopped = WhiteboardStore.syncProblem(failure(.upload), why: "retry", retryIn: nil, failures: 9)
    static let signedOut = BugProblem.grabber(
      "Not signed into iCloud, so boards stay on this device until it is.", context: "WhiteboardListView.sync",
      extra: ["why": "open", "skipped": "account_3"], autoFile: false)
    static let saveFailed = BugProblem.grabber(
      "The board couldn't be saved on this device.", context: "WhiteboardView.save", autoFile: false)
  }

  private struct ListProblemsPreview: View {
    let problems: [BugProblem?]

    var body: some View {
      NavigationStack {
        List {
          WhiteboardListProblems(problems: problems, logger: nil)
          ForEach(["Board, Dec 13", "Board, Dec 12 (2)", "Morning plan"], id: \.self) { title in
            VStack(alignment: .leading) {
              Text(title)
              Text("Changed 2 hours ago").font(.caption).foregroundStyle(.secondary)
            }
          }
        }
        .listStyle(.plain)
        .navigationTitle("Boards")
      }
    }
  }

  #Preview("Syncing") { ListProblemsPreview(problems: []) }
  #Preview("Sync failing, trying again") { ListProblemsPreview(problems: [ListProblemFixtures.retrying]) }
  #Preview("Sync stopped") { ListProblemsPreview(problems: [ListProblemFixtures.stopped]) }
  #Preview("Not signed in") { ListProblemsPreview(problems: [ListProblemFixtures.signedOut]) }
  #Preview("A failed save and the sync") {
    ListProblemsPreview(problems: [ListProblemFixtures.saveFailed, nil, nil, ListProblemFixtures.retrying])
  }
#endif
