//  Stories 1833-1835 (UI review 2026-12-13, finding 6; spec 2026-11-19-errors-file-themselves-design.md, *One look for
//  every error*): the call's errors as the app's one copyable card. None files a report of its own: a call that goes
//  wrong files its own (story 248), and live heart rate missing is no bug.

import BugKit
import SwiftUI

enum CallProblems {
  /// A failed call's ending, or a held call's five-minute one (#582).
  static func ending(_ reason: String?, diagnostics: String) -> BugProblem {
    .grabber(
      reason ?? "the call failed", context: "CallView.ending", extra: ["diagnostics": .string(diagnostics)],
      autoFile: false)
  }

  /// A trouble line while the call is live (the mic hears nothing, the bridge is slow).
  static func trouble(_ line: String, diagnostics: String) -> BugProblem {
    .grabber(line, context: "CallView.trouble", extra: ["diagnostics": .string(diagnostics)], autoFile: false)
  }

  /// Stories 1088-1089: why live heart rate didn't start or end.
  static func liveHeartRate(_ note: String) -> BugProblem {
    .grabber(note, context: "CallView.liveHeartRate", autoFile: false)
  }
}

/// One of the call's cards, with an id a test can find, keeping the card's own *copy-error* inside it.
struct CallProblemCard: View {
  let problem: BugProblem
  let logger: BugLogger?
  let id: String

  var body: some View {
    BugProblemView(problem: problem, logger: logger)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier(id)
  }
}

#if DEBUG
  private enum CallProblemFixtures {
    static let diagnostics = "backend: direct\nevents: 42\nbridge: ws://larry.local:8765"
    static let ending = CallProblems.ending("the bridge closed the connection (1006)", diagnostics: diagnostics)
    static let trouble = CallProblems.trouble("The mic hears nothing", diagnostics: diagnostics)
    static let heartRate = CallProblems.liveHeartRate(
      "Live heart rate couldn't start: Exercise Analyzer isn't installed.")
  }

  private struct CallProblemsPreview: View {
    let problems: [(BugProblem, String)]

    var body: some View {
      VStack(alignment: .leading, spacing: 12) {
        Text("ended — 4:12").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
        ForEach(problems, id: \.1) { problem, id in CallProblemCard(problem: problem, logger: nil, id: id) }
        Text("Larry: Let's look at the week.").font(.body)
        Spacer()
      }
      .padding()
    }
  }

  #Preview("A call with no trouble") { CallProblemsPreview(problems: []) }
  #Preview("A failed call") { CallProblemsPreview(problems: [(CallProblemFixtures.ending, "call-error")]) }
  #Preview("Trouble during the call") {
    CallProblemsPreview(problems: [(CallProblemFixtures.trouble, "call-trouble")])
  }
  #Preview("Live heart rate couldn't start") {
    CallProblemsPreview(problems: [(CallProblemFixtures.heartRate, "call-live-hr-note")])
  }
#endif
