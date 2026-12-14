//  Links in a thread (#736): the chips, the strip under a thread's title, every link, and a row's newest few.

import ContextCore
import SwiftUI

/// One link as a chip: a tap opens it where iOS opens that link.
struct LinkChip: View {
  let link: ChatLink
  let open: () -> Void

  var body: some View {
    Button(action: open) {
      HStack(spacing: 4) {
        Image(systemName: icon).foregroundStyle(tint ?? Color.accentColor)
        Text(link.label)
        if let state = link.state { Text(state.rawValue).foregroundStyle(tint ?? .secondary) }
      }
      .font(.caption.weight(.medium))
      .lineLimit(1)
      .padding(.horizontal, 10).padding(.vertical, 5)
      .background(Color(.tertiarySystemFill), in: Capsule())
    }
    .buttonStyle(.borderless)
    .accessibilityLabel(link.chipText)
    .accessibilityHint(ChatLinks.address(link))
    .accessibilityIdentifier("chat-link-chip")
    .accessibilityValue(link.state?.rawValue ?? "")
  }

  /// Story 554: a PR's state in GitHub's colours; nil while it is unknown, and for any other link.
  private var tint: Color? {
    switch link.state {
    case .open: return .green
    case .draft: return .gray
    case .merged: return .purple
    case .closed: return .red
    case nil: return nil
    }
  }

  private var icon: String {
    switch link.kind {
    case .pullRequest: return "arrow.triangle.pull"
    case .gist: return "doc.text"
    case .web: return "link"
    case .inbox: return "tray"
    case .install: return "arrow.down.app"
    }
  }
}

/// Story 1798: the thread's chips under its title, as its row shows them (story 1707's order, story 1710's full size);
/// no line when it has none. A chip does nothing when tapped.
struct ThreadChipsLine: View {
  let chips: [ChatThreadChip]

  var body: some View {
    if !chips.isEmpty {
      WordFlow(spacing: 4, lineSpacing: 3) {
        ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
          ThreadChip(chip: chip).fixedSize()
        }
      }
      .padding(.horizontal, 12).padding(.vertical, 4)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(.systemGroupedBackground))
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("chat-thread-chips")
    }
  }
}

/// Stories 549-552: the thread's links under its title, folded or not as this thread was left.
struct ThreadLinksStrip: View {
  @ObservedObject var chat: ChatModel
  let thread: String
  let links: [ChatLink]
  @State private var allOpen = false
  /// GRABBER_CHAT_LINKS=fold / all: once the strip shows, *Links* or *All links* taps itself, for the simulator.
  @State private var linksHook = LaunchHooks.current.chat.links
  @Environment(\.openURL) private var openURL

  private var folded: Bool { chat.foldedLinks.contains(thread) }

  var body: some View {
    if !links.isEmpty {
      let strip = ChatLinks.strip(links)
      HStack(spacing: 8) {
        Button {
          chat.setLinksFolded(thread, !folded)
        } label: {
          Label(folded ? "Links (\(links.count))" : "Links", systemImage: folded ? "chevron.right" : "chevron.down")
            .font(.caption.weight(.semibold))
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("chat-links-fold")
        .accessibilityValue(folded ? "folded" : "unfolded")
        if !folded {
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
              ForEach(strip.shown) { link in
                LinkChip(link: link) { open(link, from: "strip") }
              }
              if strip.more > 0 {
                Button("All links (\(links.count))") { allOpen = true }
                  .font(.caption.weight(.semibold))
                  .buttonStyle(.borderless)
                  .accessibilityIdentifier("chat-links-all")
              }
            }
          }
        } else {
          Spacer()
        }
      }
      .padding(.horizontal, 12).padding(.vertical, 6)
      // #1595: opaque, so the conversation under the pinned strip never shows through its chips.
      .background(Color(.systemGroupedBackground))
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("chat-links")
      .sheet(isPresented: $allOpen) {
        AllLinksView(links: links) { open($0, from: "all") }
      }
      .task { runLinksHook() }
      .task(id: ChatPRStates.refs(links)) { await chat.watchPRStates(ChatPRStates.refs(links), from: "thread") }
    }
  }

  private func runLinksHook() {
    guard let hook = linksHook else { return }
    linksHook = nil
    switch hook {
    case "fold": chat.setLinksFolded(thread, !folded)
    case "all": allOpen = true
    default: break
    }
  }

  private func open(_ link: ChatLink, from place: String) {
    chat.logLinkOpened(link, thread: thread, from: place)
    openURL(link.url)
  }
}

/// Story 551: every link in the thread, newest first.
private struct AllLinksView: View {
  let links: [ChatLink]
  let open: (ChatLink) -> Void
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List(links) { link in
        Button {
          dismiss()
          open(link)
        } label: {
          VStack(alignment: .leading, spacing: 2) {
            Text(link.chipText).font(.body)
            Text(ChatLinks.address(link)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
          }
        }
      }
      .navigationTitle("All links (\(links.count))")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
      }
      .accessibilityIdentifier("chat-links-all-list")
    }
  }
}

/// Story 553: a wide list's row shows its thread's newest few links.
struct RowLinks: View {
  let chat: ChatModel
  let thread: String
  let links: [ChatLink]
  @Environment(\.openURL) private var openURL

  var body: some View {
    HStack(spacing: 6) {
      ForEach(links.prefix(ChatLinks.rowLimit)) { link in
        LinkChip(link: link) {
          chat.logLinkOpened(link, thread: thread, from: "list")
          openURL(link.url)
        }
      }
    }
  }
}
