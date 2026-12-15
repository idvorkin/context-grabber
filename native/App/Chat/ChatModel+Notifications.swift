//  ChatModel: Hearing back: the background check and Larry's replies as notifications.

import BackgroundTasks
import ContextCore
import Foundation
import UserNotifications

extension ChatModel {
  // MARK: Hearing back

  var notified: [String: String] {
    get {
      database.setting(Self.notifiedKey).flatMap {
        try? JSONDecoder().decode([String: String].self, from: Data($0.utf8))
      }
        ?? [:]
    }
    set {
      if let data = try? JSONEncoder().encode(newValue) {
        database.setSetting(Self.notifiedKey, String(decoding: data, as: UTF8.self))
      }
    }
  }

  func recordShown(_ rows: [ChatSummary]) {
    notified = ChatNotify.record(rows, into: notified)
  }

  /// Before the launch finishes, or iOS refuses the handler.
  func registerBackgroundTask() {
    let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.backgroundTask, using: nil) {
      [weak self] task in
      Task { @MainActor in self?.handle(task) }
    }
    if !registered { log.event("error", ["where": "chat_register", "task": Self.backgroundTask]) }
  }

  func scheduleBackgroundCheck() {
    #if targetEnvironment(simulator) || targetEnvironment(macCatalyst)
      log.event("chat", ["action": "schedule_skipped", "reason": ChatCockpit.isMac ? "mac" : "simulator"])
    #else
      let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTask)
      request.earliestBeginDate = Date().addingTimeInterval(Self.backgroundInterval)
      do {
        try BGTaskScheduler.shared.submit(request)
      } catch {
        log.event("error", ["where": "chat_schedule", "message": "\(error)"])
      }
    #endif
  }

  private func handle(_ task: BGTask) {
    scheduleBackgroundCheck()
    let check = Task { [weak self] in
      let ok = await self?.backgroundCheck() ?? false
      // The Larry widget's decisions too, whatever the chat list said, and after its notifications (story 1781).
      await self?.decisions.refresh(reason: "background")
      return ok
    }
    task.expirationHandler = { check.cancel() }
    Task {
      task.setTaskCompleted(success: await check.value)
    }
  }

  /// Reads the list and raises one notification per thread with a reply not yet shown or notified.
  @discardableResult
  func backgroundCheck() async -> Bool {
    let ticket = listOrder.start()
    do {
      let read = try await readList()
      guard let rows = read.rows else {
        // No list shows this failure: it moves nothing, so an older read may still land (story 2001).
        log.event("chat", ["action": "background_check", "ok": false])
        return false
      }
      // A newer list already shown stays (exg6), and what is due comes from the newest list read (zzri).
      if listOrder.mayShow(ticket) {
        listOrder.landed(ticket)
        threads = shown(rows)
        listReadLanded()
      }
      let newest = read.newest ?? rows
      let due = ChatNotify.due(newest, notified: notified)
      var raised = 0
      for summary in due {
        // Story 2038: a thread a Mac has posted in stays quiet, Larry's replies too; the rows say whether one has.
        let verdict = ChatNotify.verdict(summary, rows: await notifyRows(summary.key))
        log.event("chat", ChatNotify.logFields(summary, verdict))
        guard verdict.notifies else { continue }
        await notify(summary)
        raised += 1
      }
      // A quiet reply counts as handled too: it never notifies on a later check.
      notified = ChatNotify.record(newest, into: notified)
      log.event(
        "chat",
        ["action": "background_check", "ok": true, "threads": rows.count, "notified": raised, "due": due.count])
      return true
    } catch {
      // No list shows this failure: it moves nothing, so an older read may still land (story 2001).
      log.event("chat", ["action": "background_check", "ok": false, "reason": error.localizedDescription])
      return false
    }
  }

  /// A due thread's rows, for story 2038's rule; nil when the read fails (the reply then still notifies).
  private func notifyRows(_ key: String) async -> [ChatMessage]? {
    do {
      let (data, response) = try await CockpitHTTP.data(for: try ChatWire.threadRequest(key, cockpit: cockpit))
      guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
      return ChatWire.messages(data)
    } catch {
      return nil
    }
  }

  private func notify(_ summary: ChatSummary) async {
    let content = UNMutableNotificationContent()
    content.title = summary.lastSpeaker
    content.subtitle = summary.title
    content.body = summary.lastText
    content.sound = .default
    content.threadIdentifier = summary.key
    content.userInfo = ["thread": summary.key]
    let request = UNNotificationRequest(
      identifier: "chat-\(summary.key)-\(summary.lastTs)", content: content, trigger: nil)
    do {
      try await UNUserNotificationCenter.current().add(request)
    } catch {
      log.event("error", ["where": "chat_notify", "thread": summary.key, "message": "\(error)"])
    }
  }
}
