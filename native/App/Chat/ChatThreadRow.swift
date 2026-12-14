//  A thread's row on the chat list: its chips, its hold menus, and a row still waiting in this phone's outbox.

import BugKit
import ContextCore
import SwiftUI
import UIKit

/// #1564, story 1705: the Cockpit's chip on a thread's row, drawn as given; a symbol the phone doesn't know shows the
/// label alone.
struct ThreadChip: View {
  let chip: ChatThreadChip

  var body: some View {
    HStack(spacing: 3) {
      if let icon = chip.icon, UIImage(systemName: icon) != nil { Image(systemName: icon) }
      Text(chip.label)
    }
    .font(.caption2.weight(.semibold))
    .foregroundStyle(color)
    .lineLimit(1)
    .padding(.horizontal, 6).padding(.vertical, 2)
    .background(color.opacity(0.15), in: Capsule())
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("chat-thread-chip")
  }

  private var color: Color {
    switch chip.tint {
    case .blue: return .blue
    case .green: return .green
    case .orange: return .orange
    case .purple: return .purple
    case .gray: return .secondary
    }
  }
}

/// #1564, story 1706: *Open <name>* and *Copy link* for a thread the Cockpit gave a link; nothing for any other.
struct ThreadLinkMenu: View {
  let chat: ChatModel
  let thread: ChatSummary

  var body: some View {
    if let link = thread.link {
      Button("Open \(link.label)", systemImage: "safari") {
        ChatViewHooks.ThreadLinkAction.open.perform(link, thread: thread.key, chat: chat, from: "menu")
      }
      Button("Copy link", systemImage: "doc.on.doc") {
        ChatViewHooks.ThreadLinkAction.copy.perform(link, thread: thread.key, chat: chat, from: "menu")
      }
    }
  }
}

/// Story 1708: the actions the Cockpit describes for a thread, after the row's own. `open` goes to the browser, `copy`
/// copies, and `post` goes to the Cockpit, waiting on the phone while it can't be reached (story 1709).
struct ThreadActionsMenu: View {
  let chat: ChatModel
  let thread: ChatSummary

  var body: some View {
    ForEach(thread.actions) { action in
      Button(role: action.destructive ? .destructive : nil) {
        run(action)
      } label: {
        if let icon = action.icon, UIImage(systemName: icon) != nil {
          Label(action.label, systemImage: icon)
        } else {
          Text(action.label)
        }
      }
      .accessibilityIdentifier("chat-thread-action-\(action.id)")
    }
  }

  private func run(_ action: ChatThreadAction) {
    switch action.kind {
    case .open:
      guard let url = action.url else { return }
      chat.logAction("thread_action", ["thread": thread.key, "id": action.id, "kind": "open", "from": "menu"])
      UIApplication.shared.open(url)
    case .copy:
      guard let url = action.url else { return }
      UIPasteboard.general.url = url
      chat.logAction("thread_action", ["thread": thread.key, "id": action.id, "kind": "copy", "from": "menu"])
    case .post:
      Task { await chat.perform(action, thread: thread.key, from: "menu") }
    }
  }
}

extension ChatViewHooks.ThreadLinkAction {
  @MainActor
  func perform(_ link: ChatThreadLink, thread: String, chat: ChatModel, from: String) {
    switch self {
    case .open:
      chat.logAction("thread_link_open", ["thread": thread, "from": from])
      UIApplication.shared.open(link.url)
    case .copy:
      UIPasteboard.general.url = link.url
      chat.logAction("thread_link_copy", ["thread": thread, "from": from])
    }
  }
}

/// #1576, story 1710: on an iPhone the list's card sits close to the screen's edges; an iPad and the Mac keep the
/// system's margins.
struct CompactListMargins: ViewModifier {
  let compact: Bool

  func body(content: Content) -> some View {
    if compact { content.contentMargins(.horizontal, 8, for: .scrollContent) } else { content }
  }
}

struct ThreadRow: View {
  /// #1577, story 1711: an iPhone's row is denser than an iPad's.
  @Environment(\.horizontalSizeClass) private var rowWidth
  let thread: ChatSummary
  /// #878: the thread's bead is an open ask.
  var decisionWaiting = false
  /// #1443: a search's words, marked in the title and the message line; none outside a search.
  var terms: [String] = []
  /// Story 1709: the Cockpit's actions tapped here and not yet taken by it.
  var waitingActions: [ChatPendingAction] = []
  /// Story 1709: an action the Cockpit didn't do because a newer message came.
  var actionNote: String?

  private func text(_ s: String) -> Text {
    terms.isEmpty ? Text(s) : Text(ChatAskHitRow.marked(s, terms))
  }

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Circle().fill(thread.unread > 0 ? Color.accentColor : .clear).frame(width: 9, height: 9).padding(.top, 6)
      VStack(alignment: .leading, spacing: 2) {
        HStack(alignment: .firstTextBaseline) {
          if thread.pinned {
            Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary).accessibilityLabel("Pinned")
          }
          text(thread.title).font(.body.weight(thread.unread > 0 ? .semibold : .regular)).lineLimit(2)
          Spacer(minLength: 8)
          if let at = thread.lastAt {
            if rowWidth == .compact {
              // #1577, story 1711: an iPhone says how long ago in the fewest characters ("4m", "20h"). Worked out when
              // the row is drawn, so a row whose thread hasn't changed can lag until it is drawn again.
              Text(ChatListTime.compact(at, now: .now)).font(.caption).monospacedDigit()
                .foregroundStyle(.secondary).fixedSize()
            } else {
              Text(at, format: .relative(presentation: .numeric, unitsStyle: .abbreviated)).font(.caption)
                .foregroundStyle(.secondary)
            }
          }
        }
        // Story 1707: up to three of the Cockpit's chips, in its order. #1576, story 1710: on a line of their own under the
        // title, each at full size, so a label is never cut short and never pushes the title or the time aside.
        if !thread.chips.isEmpty {
          WordFlow(spacing: 4, lineSpacing: 3) {
            ForEach(Array(thread.chips.enumerated()), id: \.offset) { _, chip in
              ThreadChip(chip: chip).fixedSize()
            }
          }
          .padding(.vertical, 1)
        }
        text(thread.lastLine)
          .font(.subheadline)
          .foregroundStyle(.secondary).lineLimit(2)
        if decisionWaiting {
          Label("Decision waiting", systemImage: "questionmark.bubble").font(.caption).foregroundStyle(.orange)
        }
        if thread.showsLooksDone {
          Label("Looks done", systemImage: "checkmark.seal").font(.caption).foregroundStyle(.secondary)
        }
        if !waitingActions.isEmpty {
          Label(
            "Not sent yet: " + waitingActions.map(\.label).joined(separator: ", "),
            systemImage: "clock.arrow.circlepath"
          )
          .font(.caption).foregroundStyle(.orange)
          .accessibilityIdentifier("chat-thread-action-waiting")
        }
        if let actionNote {
          Label(actionNote, systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
            .accessibilityIdentifier("chat-thread-action-note")
        }
      }
    }
    .accessibilityElement(children: .combine)
  }
}

/// What a refusal's copied problem carries; a file's name says which one it was (story 487).
func refusalExtra(_ item: InboxItem) -> [String: JSONValue] {
  var extra: [String: JSONValue] = [
    "item": .string(item.id), "kind": .string(item.kind.rawValue), "thread": .string(item.thread ?? ""),
  ]
  if let name = item.fileName { extra["file"] = .string(name) }
  return extra
}

/// Story 488: a refused file goes again, the same message; a refused picture too (story 2036).
struct SendAgainButton: View {
  let item: InboxItem
  let inbox: InboxModel

  var body: some View {
    if item.canSendAgain {
      Button("Send again") { inbox.sendAgain(item) }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("chat-send-again")
    }
  }
}

struct PendingThreadRow: View {
  let item: InboxItem
  let inbox: InboxModel
  let thumbnail: CGImage?
  /// #565: the last send found the Cockpit not answering.
  let away: Bool
  let logger: BugLogger
  private var notSent: String { away ? "Not sent yet · the Cockpit isn't answering" : "Not sent yet" }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .top) {
        if let thumbnail {
          Image(decorative: thumbnail, scale: 1).resizable().scaledToFill().frame(width: 44, height: 44).clipped()
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        VStack(alignment: .leading, spacing: 2) {
          Text(ChatSend.title(for: item)).lineLimit(2)
          if item.status == .waiting { Text(notSent).font(.caption).foregroundStyle(.orange) }
        }
      }
      if item.status == .refused {
        BugProblemView(
          problem: .grabber(ChatSend.refusal(of: item), context: "ChatListView.send", extra: refusalExtra(item)),
          logger: logger)
        SendAgainButton(item: item, inbox: inbox)
      }
    }
    .accessibilityIdentifier("chat-pending-\(item.status)")
  }
}

#if DEBUG
  #Preview("Thread rows") {
    List {
      ForEach(PreviewFixtures.threads) { thread in
        ThreadRow(
          thread: thread, decisionWaiting: thread.key == "igor2-88g.1620",
          // Story 1709: a page chat whose *Archive* hasn't reached the Cockpit yet.
          waitingActions: thread.chips.count > 1
            ? [ChatPendingAction(thread: thread.key, id: "archive", label: "Archive", queuedAt: 0)] : [])
      }
    }
  }
#endif
