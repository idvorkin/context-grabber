//  Story 1781 (spec 2026-12-03-larry-widget-design.md): writes what Chat and Decisions read for the Larry widget. The
//  same readings the watch face's counts come from: none before a first read, offline or with no address (story 1786).

import Combine
import ContextCore
import Foundation

@MainActor
final class LarryWidgetFeed {
  private var snapshot = LarryWidgetStore.read()
  private var watches: Set<AnyCancellable> = []
  private let log: SessionLog

  init(chat: ChatModel, log: SessionLog) {
    self.log = log
    chat.decisions.$asks
      .compactMap { [weak chat] asks in chat?.decisions.countedAt.map { .init(asks: asks, readAt: $0) } }
      .sink { [weak self] (read: LarryWidgetSnapshot.Decisions) in
        guard let self else { return }
        self.keep(self.snapshot.take(read))
      }
      .store(in: &watches)
    chat.threadsPublisher
      .compactMap { [weak chat] rows in chat?.listCountedAt.map { .init(threads: rows, readAt: $0) } }
      .sink { [weak self] (read: LarryWidgetSnapshot.Chats) in
        guard let self else { return }
        self.keep(self.snapshot.take(read))
      }
      .store(in: &watches)
  }

  private func keep(_ changed: Bool) {
    guard changed else { return }
    let ok = LarryWidgetStore.write(snapshot)
    log.event(
      "ui",
      [
        "action": "larry_widget", "decisions": snapshot.decisions?.count ?? -1,
        "chats": snapshot.chats?.rows.count ?? -1, "ok": ok,
      ])
  }
}
