//  Previews of Places (bead context-grabber-l4ly) on a made-up two days: each day's card, its strip and its rows, one
//  open to its stays, and the problem a failed import shows. PlacesView itself needs the app's model and the location
//  tracker, so these show its day cards. Render with `just render-preview App/Places/PlacesView+Preview.swift`. Debug only.

#if DEBUG
  import BugKit
  import ContextCore
  import SwiftUI

  @MainActor
  enum PlacesPreview {
    static let places = PlacesModel(log: PreviewFixtures.log, database: PreviewFixtures.database, archiveSends: false)

    /// Two days as the summary JSON has them: home, the gym and the office, some transit, a night with no data.
    static let days: [PlaceDaySummary] = {
      let h = 3_600_000.0
      let start = (Calendar.current.startOfDay(for: Date()).timeIntervalSince1970 - 86_400) * 1000
      func seg(_ from: Double, _ to: Double, _ kind: String, _ place: String? = nil) -> [String: Any] {
        var row: [String: Any] = ["startOffsetMs": from * h, "endOffsetMs": to * h, "kind": kind]
        if let place { row["placeId"] = place }
        return row
      }
      func visit(_ place: String, _ s: Double, _ from: Double, _ to: Double) -> [String: Any] {
        ["placeId": place, "startTime": s + from * h, "endTime": s + to * h, "durationMinutes": Int((to - from) * 60)]
      }
      func day(_ key: String, _ offset: Double, _ open: Bool) -> [String: Any] {
        let s: Double = start + offset
        let places: [[String: Any]] = [
          ["placeId": "Home", "totalMinutes": 840], ["placeId": "Office", "totalMinutes": 300],
          ["placeId": "Gym", "totalMinutes": 90],
        ]
        let visits: [[String: Any]] = [
          visit("Home", s, 2.3, 8.5), visit("Gym", s, 9, 10.5), visit("Office", s, 11, 16), visit("Home", s, 16.6, 24),
        ]
        var strip: [[String: Any]] = [
          seg(0, 2.3, "noData"), seg(2.3, 8.5, "stay", "Home"), seg(8.5, 9, "transit"), seg(9, 10.5, "stay", "Gym"),
          seg(10.5, 11, "transit"), seg(11, 16, "stay", "Office"), seg(16, 16.6, "transit"),
          seg(16.6, open ? 20 : 24, "stay", "Home"),
        ]
        if open { strip.append(seg(20, 24, "future")) }
        var row: [String: Any] = [:]
        row["dateKey"] = key
        row["elapsedMinutes"] = 1440
        row["totalStayMinutes"] = 1230
        row["transitMinutes"] = 70
        row["noDataMinutes"] = 140
        row["dayLengthMs"] = 24 * h
        row["places"] = places
        row["visits"] = visits
        row["stripSegments"] = strip
        return row
      }
      let fmt = DateFormatter()
      fmt.dateFormat = "yyyy-MM-dd"
      let json = [
        day(fmt.string(from: Date()), 24 * h, true),
        day(fmt.string(from: Date(timeIntervalSinceNow: -86_400)), 0, false),
      ]
      guard let data = try? JSONSerialization.data(withJSONObject: json),
        let decoded = try? JSONDecoder().decode([PlaceDaySummary].self, from: data)
      else { return [] }
      return decoded
    }()

    static func list(problem: BugProblem? = nil) -> some View {
      NavigationStack {
        List {
          if let problem { BugProblemView(problem: problem, logger: PreviewFixtures.logger) }
          Section("Days") {
            ForEach(Array(days.enumerated()), id: \.offset) { i, day in
              DayCard(day: day, places: places, expanded: i == 0, onTap: {})
            }
          }
        }
        .navigationTitle("Places")
      }
    }
  }

  #Preview("Places: two days, today open") { PlacesPreview.list() }

  #Preview("Places: an import that failed (error on purpose)") {
    PlacesPreview.list(
      problem: .grabber("The file is gone.", context: "Places.import_pick", autoFile: false))
  }
#endif
