//  #1599 (spec 2026-12-02-watch-app-design.md): Grabber on the Apple Watch. It opens on the chats (story 1717); every
//  read goes through PhoneLink's route, the phone or a direct endpoint.

import SwiftUI
import WatchRelayKit

@main
struct GrabberWatchApp: App {
  @State private var phone = PhoneLink()

  var body: some Scene {
    WindowGroup {
      NavigationStack(path: $phone.path) {
        ThreadsView(
          threads: phone.threads, problem: phone.problem, updatedAt: phone.updatedAt, loading: phone.loading,
          refresh: { await phone.refresh() }
        )
        .navigationDestination(for: WatchThread.self) { thread in
          ThreadView(
            title: thread.title, state: phone.thread[thread.key] ?? WatchThreadView(),
            pending: phone.pending(in: thread.key),
            refresh: { await phone.open(thread.key) },
            reply: { await phone.reply($0, to: thread.key) },
            retry: { await phone.retry($0) }
          )
          .task { await phone.open(thread.key) }
        }
      }
      // Opening the app refreshes even when the session never activates (no paired phone), so the screen says why
      // it's empty instead of looking like there are no chats (story 1721).
      .task { await phone.refresh() }
    }
  }
}
