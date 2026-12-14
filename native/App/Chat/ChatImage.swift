//  A picture in a thread, and the jump to the board it came from.

import BugKit
import ContextCore
import SwiftUI

/// Bead context-grabber-dbku: a board to slide in over a thread.
struct BoardJump: Hashable, Identifiable {
  let board: String
  var id: String { board }
}

extension EnvironmentValues {
  /// Bead context-grabber-dbku: how a picture inside a thread jumps to its board, over that same thread (nil outside
  /// one, where the jump goes the link's way).
  @Entry var jumpToBoard: (@MainActor (_ board: String, _ from: String) -> Void)? = nil
  /// Story 1277 (#1384): who logs a tapped chip in a bubble's text; nil logs it as Chat's own (story 1127).
  @Entry var bubbleLinkOpened: (@MainActor (ChatLink) -> Void)? = nil
}

struct ChatImage: View {
  let url: URL
  let message: String
  /// The whiteboard it was sent from: the full-size view offers Jump to board (#603).
  let board: String?
  let chat: ChatModel
  let logger: BugLogger
  /// GRABBER_CHAT_IMAGE=open: the thread's picture opens full size by itself, for the simulator.
  @State private var full = LaunchHooks.current.chat.imageOpen
  @State private var looking = false
  @State private var jumpProblem: BugProblem?
  /// The cover is going down for a jump: the board opens once it has, so no cover is left stuck.
  @State private var leaving = false
  @Environment(\.jumpToBoard) private var jumpToBoard

  private func close(how: String) {
    full = false
    logger("ui", ["action": "close_chat_image", "message": .string(message), "how": .string(how)])
  }

  /// The board is found first, so a missing one leaves the picture open with the reason on it.
  private func jump(to board: String) {
    // Story 569 (#1454): a picture from a web ink board opens the board's page; the picture stays.
    if let web = WebInkBoard(board: board) {
      jumpProblem = nil
      Task { jumpProblem = await chat.openWebBoard(web, "picture") }
      return
    }
    looking = true
    jumpProblem = nil
    let started = ProcessInfo.processInfo.systemUptime
    Task {
      let problem = await chat.findBoard(board, "ChatThreadView.jumpToBoard")
      looking = false
      logger(
        "ui",
        [
          "action": "jump_to_board", "message": .string(message), "board": .string(board),
          "found": .string(problem == nil ? "yes" : "no"),
          "ms": .int(Int((ProcessInfo.processInfo.systemUptime - started) * 1000)),
        ])
      guard full else { return }  // closed while it looked
      jumpProblem = problem
      if problem == nil {
        leaving = true
        // #1137: the cover goes down at once rather than sliding, so the board isn't kept waiting on it.
        var quick = Transaction()
        quick.disablesAnimations = true
        withTransaction(quick) { full = false }
      }
    }
  }

  private func coverDismissed() {
    jumpProblem = nil
    if leaving, let board {
      if let jumpToBoard { jumpToBoard(board, "picture") } else { chat.openBoard(board) }
    }
    leaving = false
  }

  var body: some View {
    AsyncImage(url: url) { phase in
      switch phase {
      case .success(let image):
        image.resizable().scaledToFit().frame(maxWidth: 220, maxHeight: 260)
          .clipShape(RoundedRectangle(cornerRadius: 12))
          .onTapGesture { full = true }
      case .failure(let error):
        BugProblemView(
          problem: .grabber(
            "The picture could not be loaded: \(error.localizedDescription)", context: "ChatThreadView.image",
            extra: ["url": .string(url.absoluteString), "message": .string(message)]), logger: logger)
      default:
        ProgressView().frame(width: 120, height: 90)
      }
    }
    .fullScreenCover(isPresented: $full, onDismiss: coverDismissed) {
      ZStack(alignment: .topTrailing) {
        Color.black.ignoresSafeArea()
        // Stories 821, 822 (#907): pinches, double taps, pans and shares; a swipe down closes it only when fitted.
        ChatImageFull(url: url, message: message, logger: logger) { close(how: "swipe") }
        if let board {
          VStack(spacing: 8) {
            Spacer()
            if let jumpProblem {
              BugProblemView(problem: jumpProblem, logger: logger)
                .padding(8).background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
            }
            Button {
              jump(to: board)
            } label: {
              Text(looking ? "Looking for the board…" : "Jump to board").font(.headline)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(.black.opacity(0.65), in: Capsule())
            }
            .foregroundStyle(.white).disabled(looking).accessibilityIdentifier("chat-image-jump")
          }
          .padding().frame(maxWidth: .infinity)
        }
        // #592: on a white picture (a whiteboard Larry marked up) a bare white Done vanished and left no way back.
        Button {
          close(how: "done")
        } label: {
          Text("Done").font(.headline).padding(.horizontal, 16).padding(.vertical, 8)
            .background(.black.opacity(0.65), in: Capsule())
        }
        .foregroundStyle(.white).padding().accessibilityIdentifier("chat-image-done")
      }
      .onAppear { logger("ui", ["action": "open_chat_image", "message": .string(message)]) }
    }
  }
}
