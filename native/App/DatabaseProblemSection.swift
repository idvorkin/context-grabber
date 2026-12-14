//  Story 5001 (bead context-grabber-eb5n): part of the database that didn't open at launch, on home, copyable. It
//  stays until the next launch, since nothing in between opens the store again.

import BugKit
import SwiftUI

struct DatabaseProblemSection: View {
  let problem: BugProblem
  let logger: BugLogger

  var body: some View {
    Section {
      BugProblemView(problem: problem, logger: logger)
    }
  }
}

#if DEBUG
  #Preview("Database: one store didn't open (error on purpose)") {
    Form {
      DatabaseProblemSection(
        problem: .grabber(
          "Part of Grabber's database didn't open (locations): what it holds won't be read or saved until the app "
            + "starts again. SQLite 1: views may not be indexed [CREATE INDEX IF NOT EXISTS idx_locations_timestamp]",
          context: "AppDatabase.open",
          extra: [
            "path": .string("Documents/SQLite/context-grabber.db"), "failed": .array([.string("locations")]),
          ], autoFile: false),
        logger: { _, _ in })
    }
  }
#endif
