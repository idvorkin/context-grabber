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
      #if DEBUG
        // Launch hook: the complications' faces, for a simulator screenshot (a face can't be edited from the CLI).
        if let gallery = ComplicationGallery(hook: ProcessInfo.processInfo.environment["GRABBER_WATCH_GALLERY"]) {
          gallery
        } else if ProcessInfo.processInfo.environment["GRABBER_WATCH_SEEN_CHECK"] == "1" {
          SeenCheck()
        } else if let hook = ProcessInfo.processInfo.environment["GRABBER_WATCH_SNOOZE"] {
          SnoozeCheck(hook: hook)
        } else if let hook = ProcessInfo.processInfo.environment["GRABBER_WATCH_HABITS"], hook == "1" || hook == "away" {
          HabitsCheck(away: hook == "away")
        } else {
          chats
        }
      #else
        chats
      #endif
    }
  }

  @ViewBuilder private var chats: some View {
    @Bindable var phone = delegate.phone
    NavigationStack(path: $phone.path) {
      ThreadsView(
        threads: phone.threads, problem: phone.problem, loading: phone.loading,
        refresh: {
          await phone.refresh()
          await phone.loadAsks()
          await phone.loadHabits()
        }, asksCount: phone.decisions.loaded ? phone.decisions.asks.count : nil,
        newChat: phone.newChat,
        openNewChat: { phone.openNewChat() },
        retryNewChat: { await phone.retryNewChat() },
        habits: phone.habits,
        tapHabit: { item in Task { await phone.tapHabit(item) } }
      )
      .task { await phone.loadHabits() }
      .navigationDestination(for: WatchScreen.self) { screen in
        switch screen {
        case .thread(let thread):
          ThreadView(
            title: thread.title, state: phone.thread[thread.key] ?? WatchThreadView(),
            pending: phone.pending(in: thread.key),
            refresh: { await phone.open(thread.key) },
            openReply: { phone.composing = .reply(thread: thread.key) },
            retry: { await phone.retry($0) },
            covered: phone.composing != nil || phone.linkedAsk != nil || phone.path.last != screen,
            // Its own task: scrolling the reply away never cuts the mark short.
            sawEnd: { message in Task { await phone.sawEnd(of: message, in: thread.key) } }
          )
          .task { await phone.open(thread.key) }
        case .decisions:
          AsksView(
            asks: phone.decisions.asks, loaded: phone.decisions.loaded, problem: phone.decisions.problem
          ) { await phone.loadAsks() }
          .task { await phone.loadAsks() }
        case .ask(let id):
          AskView(
            screen: phone.decisions.screen(id),
            answer: { ask, option in await phone.answer(ask, with: option) },
            retry: { await phone.loadAsk(id) },
            decisions: { phone.path = [.decisions] },
            shown: { phone.shown($0) },
            acceptsTap: { phone.acceptsTap(on: $0) },
            snooze: { ask, choice in await phone.snooze(ask, until: choice) }
          )
          .task(id: id) { await phone.openAsk(id) }
        }
      }
    }
    .sheet(item: $phone.composing) { input in
      switch input {
      case .newChat:
        ReplySheet(prompt: "New chat with Larry") { text in
          phone.composing = nil
          Task { await phone.startChat(text) }
        }
      case .reply(let thread):
        ReplySheet { text in
          phone.composing = nil
          Task { await phone.reply(text, to: thread) }
        }
      }
    }
    // Opening the app refreshes even when the session never activates (no paired phone), so the screen says why
    // it's empty instead of looking like there are no chats (story 1721).
    .task {
      await phone.refresh()
      await phone.loadAsks()
    }
    // A tapped complication: Decisions, or the new-chat input, with no screen between (stories 1755, 1756).
    .onOpenURL { url in
      if let link = WatchLink(url) {
        phone.open(link)
      } else if let id = WatchAskLink.askID(from: url) {
        phone.linkedAsk = id  // the Smart Stack card's decision (story 2010), as a tapped alert lands
      }
    }
    // A tapped alert's ask, straight on top of the chats with no screen between (story 1722).
    .onChange(of: phone.linkedAsk, initial: true) { _, id in
      guard let id else { return }
      phone.land(on: [.ask(id)])
      phone.linkedAsk = nil
      Task { await phone.openAsk(id) }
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
