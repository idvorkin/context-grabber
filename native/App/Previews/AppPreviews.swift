//  SwiftUI previews of the screens agents change most (Igor 2026-11-24 "Add previews too"), on PreviewFixtures'
//  offline data. Render one from the command line with `just render-preview`. Debug builds only.

#if DEBUG
  import BugKit
  import ContextCore
  import SwiftUI

  #Preview("Chat list") {
    NavigationStack {
      ChatListView(chat: PreviewFixtures.chat, voice: PreviewFixtures.voice, logger: PreviewFixtures.logger)
    }
  }

  #Preview("Decision card") {
    @Previewable @State var contextOpen = false
    ChatDecisionCard(
      decisions: PreviewFixtures.chat.decisions, ask: PreviewFixtures.ask, place: "thread", voice: nil,
      logger: PreviewFixtures.logger, draft: ChatDecisionDraft(ask: PreviewFixtures.ask.id),
      contextOpen: $contextOpen, fold: {}
    )
    .padding()
  }

  #Preview("Decisions row and line") {
    List {
      ChatDecisionsRow(count: 3)
      ChatDecisionLine(text: "You decided: Any device, clashes refused out loud")
    }
  }

  #Preview("Home tiles") {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))], spacing: 12) {
        ForEach(HomeRow.all + [HomeRow.settings]) { row in
          TileArt(row: row, size: 88)
            .padding(4)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
            .accessibilityLabel(row.title)
        }
      }
      .padding()
    }
  }

  /// On purpose: the list with no Cockpit address, so a reviewer can tell "looks broken" (this) from "is broken".
  #Preview("Chat list, no Cockpit (error on purpose)") {
    NavigationStack {
      ChatListView(chat: PreviewFixtures.brokenChat, voice: PreviewFixtures.voice, logger: PreviewFixtures.logger)
    }
  }
  // Story 445: Settings → Updates on a made-up build list (no network): two newer builds, then no Cockpit at all.
  #Preview("Updates: newer builds") {
    let running = BugKitRunningBuild(
      bundleID: "com.idvorkin.grabbernative", version: "1.0", build: "4197",
      commit: "26c1de6cf4bc8af560f451b0240c08f1b7dd9680")
    let index = CockpitBuildIndex(builds: [
      CockpitBuild(
        name: "grabber", bundleID: "com.idvorkin.grabbernative", title: "Grabber", version: "1.0", build: "4231",
        sha: "d64d6bfe9aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", builtAt: "2026-11-30T16:00:00Z",
        install: "itms-services://?action=download-manifest&url=https://example.invalid/grabber.plist"),
      CockpitBuild(
        name: "grabber", bundleID: "com.idvorkin.grabbernative", title: "Grabber", version: "1.0", build: "4210",
        sha: "785db0c1abbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", builtAt: "2026-11-30T02:00:00Z",
        install: "itms-services://?action=download-manifest&url=https://example.invalid/grabber-2.plist"),
      CockpitBuild(
        name: "grabber", bundleID: "com.idvorkin.grabbernative", title: "Grabber", version: "1.0", build: "4197",
        sha: "26c1de6cf4bc8af560f451b0240c08f1b7dd9680", builtAt: "2026-11-29T20:07:39Z",
        install: "itms-services://?action=download-manifest&url=https://example.invalid/grabber-3.plist"),
    ])
    let data = (try? JSONEncoder().encode(index)) ?? Data()
    return NavigationStack {
      BugKitUpdatesView(
        cockpit: URL(string: "https://cockpit.example.invalid"), running: running, load: { _ in data })
    }
  }

  #Preview("Updates: no Cockpit") {
    NavigationStack {
      BugKitUpdatesView(
        cockpit: nil,
        running: BugKitRunningBuild(
          bundleID: "com.idvorkin.grabbernative", commit: "26c1de6cf4bc8af560f451b0240c08f1b7dd9680"))
    }
  }
#endif
