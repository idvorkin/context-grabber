//  Story 1836 (UI review 2026-12-13, finding 6; spec 2026-11-19-errors-file-themselves-design.md, *One look for every
//  error*): the Cockpit page's dark panel when the page can't load. The title, the Tailscale hint, the address and Try
//  again stay the page's own; the error under them is the app's one copyable card.

import BugKit
import SwiftUI

struct CockpitErrorPanel: View {
  let problem: BugProblem
  let url: String
  /// Whether an address is set, so the Tailscale hint can help.
  let hint: Bool
  let retry: () -> Void
  let logger: BugLogger?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        Text("Can't reach the Cockpit").font(.title3.weight(.bold)).foregroundStyle(.white)
        if hint {
          Text("Check that Tailscale is connected and the machine serving the Cockpit is awake.")
            .font(.subheadline).foregroundStyle(Color(white: 0.67))
        }
        Text(url).font(.system(.footnote, design: .monospaced)).foregroundStyle(cockpitAccent)
          .textSelection(.enabled)
        Button("Try again", action: retry)
          .font(.system(size: 15, weight: .semibold))
          .padding(.horizontal, 18).padding(.vertical, 10)
          .background(Color(red: 0.141, green: 0.204, blue: 0.278), in: RoundedRectangle(cornerRadius: 8))
          .foregroundStyle(cockpitAccent)
          .accessibilityIdentifier("cockpit-retry")
        BugProblemView(problem: problem, logger: logger)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(24)
    }
    .accessibilityIdentifier("cockpit-error")
  }
}

#if DEBUG
  private enum CockpitErrorFixtures {
    static let url = "https://cockpit.example.ts.net/"
    static func problem(_ why: String) -> BugProblem {
      .grabber(
        why, context: "CockpitView.load", extra: ["url": .string(url), "log": "session-2026-12-14.jsonl"],
        autoFile: false)
    }
  }

  #Preview("Can't reach the Cockpit") {
    CockpitErrorPanel(
      problem: CockpitErrorFixtures.problem("The request timed out. (NSURLErrorDomain -1001)"),
      url: CockpitErrorFixtures.url, hint: true, retry: {}, logger: nil
    )
    .background(cockpitBackground.ignoresSafeArea())
    .preferredColorScheme(.dark)
  }

  #Preview("Cockpit away, no hint") {
    CockpitErrorPanel(
      problem: CockpitErrorFixtures.problem("The Cockpit answered 502 (Bad Gateway)."), url: CockpitErrorFixtures.url,
      hint: false,
      retry: {}, logger: nil
    )
    .background(cockpitBackground.ignoresSafeArea())
    .preferredColorScheme(.dark)
  }
#endif
