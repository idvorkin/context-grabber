//  #1599 (spec 2026-12-02-watch-app-design.md): Grabber on the Apple Watch. It opens on the chats (story 1717), with
//  *Decisions* above them; a tapped "New decision" alert opens its ask directly (story 1722). Every read goes through
//  PhoneLink's route, the phone or a direct endpoint.

import SwiftUI
import UserNotifications
import WatchKit
import WatchRelayKit

@main
struct GrabberWatchApp: App {
  @WKApplicationDelegateAdaptor private var delegate: WatchAppDelegate

  var body: some Scene {
    WindowGroup {
      @Bindable var phone = delegate.phone
      NavigationStack(path: $phone.path) {
        ThreadsView(
          threads: phone.threads, problem: phone.problem, updatedAt: phone.updatedAt, loading: phone.loading,
          refresh: {
            await phone.refresh()
            await phone.loadAsks()
          }, asksCount: phone.asksLoaded ? phone.asks.count : nil
        )
        .navigationDestination(for: WatchScreen.self) { screen in
          switch screen {
          case .thread(let thread):
            ThreadView(
              title: thread.title, state: phone.thread[thread.key] ?? WatchThreadView(),
              pending: phone.pending(in: thread.key),
              refresh: { await phone.open(thread.key) },
              reply: { await phone.reply($0, to: thread.key) },
              retry: { await phone.retry($0) }
            )
            .task { await phone.open(thread.key) }
          case .decisions:
            AsksView(asks: phone.asks, loaded: phone.asksLoaded, problem: phone.asksProblem) { await phone.loadAsks() }
              .task { await phone.loadAsks() }
          case .ask(let id):
            AskView(
              screen: phone.askScreens[id] ?? WatchAskScreen(ask: phone.asks.first { $0.id == id }),
              answer: { option in
                if let ask = phone.askScreens[id]?.ask ?? phone.asks.first(where: { $0.id == id }) {
                  await phone.answer(ask, with: option)
                }
              },
              retry: { await phone.loadAsk(id) },
              decisions: { phone.path = [.decisions] }
            )
            .task { if phone.askScreens[id] == nil { await phone.loadAsk(id) } }
          }
        }
      }
      // Opening the app refreshes even when the session never activates (no paired phone), so the screen says why
      // it's empty instead of looking like there are no chats (story 1721).
      .task {
        await phone.refresh()
        await phone.loadAsks()
      }
      // A tapped alert's ask, straight on top of the chats with no screen between (story 1722).
      .onChange(of: phone.linkedAsk, initial: true) { _, id in
        guard let id else { return }
        phone.path = [.ask(id)]
        phone.linkedAsk = nil
        Task { await phone.loadAsk(id) }
      }
    }
  }
}

/// Receives the mirrored "New decision" alert's tap (story 1722).
final class WatchAppDelegate: NSObject, WKApplicationDelegate, UNUserNotificationCenterDelegate {
  @MainActor let phone = PhoneLink()

  func applicationDidFinishLaunching() {
    UNUserNotificationCenter.current().delegate = self
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completion: @escaping () -> Void
  ) {
    let id = WatchAskLink.askID(from: response.notification.request.content.userInfo)
    Task { @MainActor in
      if let id { self.phone.linkedAsk = id }
      completion()
    }
  }
}
