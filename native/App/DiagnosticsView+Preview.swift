//  Previews of the home screen and its Settings (bead context-grabber-l4ly). The home screen and the Settings sheet both
//  read the app's model, which starts Health, location and the Cockpit, so these lay out the same pieces on their own:
//  the launcher grid as Home draws it (three to a line, Settings last), a problem under it on purpose, and the Settings
//  rows that need no model. Render with `just render-preview App/DiagnosticsView+Preview.swift [out.png] [index]`.
//  Debug only.

#if DEBUG
  import BugKit
  import ContextCore
  import SwiftUI

  @MainActor
  enum HomePreview {
    static func screen(problem: BugProblem? = nil) -> some View {
      NavigationStack {
        List {
          Section {
            VStack(spacing: 10) {
              ForEach(HomeLayout.lines(HomeRow.ids + [HomeRow.settings.id]), id: \.self) { line in
                HStack(spacing: 10) {
                  ForEach(line, id: \.self) { id in
                    if let row = HomeRow.row(id) {
                      TileArt(row: row, size: 88)
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .padding(4)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                    }
                  }
                  ForEach(line.count..<HomeLayout.perLine, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
                }
              }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
          } footer: {
            if let problem { BugProblemView(problem: problem, logger: PreviewFixtures.logger) }
          }
        }
        .navigationTitle("Grabber")
      }
    }
  }

  #Preview("Home: the launchers") { HomePreview.screen() }

  #Preview("Home: a launcher that would not open (error on purpose)") {
    HomePreview.screen(
      problem: .grabber(
        "The Workout Supermix would not open.", context: "Home.open_workout_supermix", autoFile: false))
  }

  #Preview("Settings: the rows that need no model") {
    NavigationStack {
      List {
        Section {
          Label("Launchers", systemImage: "square.grid.3x3")
          BugKitAboutLink()
          NavigationLink("Tracing") { TracingSettingsView() }
        }
        WhiteboardCockpitSettingsSection()
      }
      .navigationTitle("Settings")
    }
  }

  #Preview("Settings: tracing") { NavigationStack { TracingSettingsView().navigationTitle("Tracing") } }
#endif
