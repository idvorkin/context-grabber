//  Previews of Today, the Health mirror (bead context-grabber-l4ly), on fixture numbers: the cards as the grid lays them
//  out, and the problem row a failed grab shows. TodayView itself needs the app's model, which starts HealthKit, so these
//  show its parts. Render with `just render-preview App/Mirror/TodayView+Preview.swift [out.png] [index]`. Debug only.

#if DEBUG
  import BugKit
  import ContextCore
  import SwiftUI

  @MainActor
  enum TodayPreview {
    /// A plausible day: a short night, a walk, an ordinary heart.
    static var health: HealthData {
      var h = HealthData()
      h.steps = 8421
      h.sleepHours = 6.8
      h.bedtime = "23:40"
      h.wakeTime = "06:28"
      h.hrv = 48
      h.exerciseMinutes = 32
      h.heartRate = 61
      h.restingHeartRate = 55
      h.activeEnergy = 410
      h.walkingDistance = 6200
      h.weight = 80
      h.meditationMinutes = 6
      return h
    }

    static func page(problem: BugProblem? = nil) -> some View {
      let cards = MirrorText.cards(health, weekly: [:], now: jsMillis(Date()), clock: .current)
      return NavigationStack {
        ScrollView {
          VStack(alignment: .leading, spacing: 14) {
            if let problem { BugProblemView(problem: problem, logger: PreviewFixtures.logger) }
            Text(SummaryText.buildSummary(health, locationCount: 0)).font(.callout).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
              ForEach(cards, id: \.key) { MetricCardView(card: $0) }
            }
          }
          .padding(.horizontal, 16)
        }
        .navigationTitle("Today")
      }
    }
  }

  #Preview("Today: the cards") { TodayPreview.page() }

  #Preview("Today: Health unavailable (error on purpose)") {
    TodayPreview.page(
      problem: .grabber("Health is not available on this device.", context: "Today.grab", autoFile: false))
  }
#endif
