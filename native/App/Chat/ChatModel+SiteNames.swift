//  ChatModel: Site names from the Cockpit (story 1135), and the titles and badge the list reads.

import ContextCore
import Foundation

extension ChatModel {
  // MARK: Site names from the Cockpit (story 1135)

  private static let siteNamesKey = "chat_site_names"
  /// A Cockpit without the list (or down) is logged once a launch, not on every chat opened.
  private static var siteNamesFailed = false

  /// The last list the Cockpit gave, kept across launches; the shipped names until there is one.
  func restoreSiteNames() {
    guard let saved = database.setting(Self.siteNamesKey), let names = ChatSiteNames.parse(Data(saved.utf8)) else {
      return
    }
    ChatSiteNames.current = names
  }

  /// Asks the Cockpit for its site names when a chat opens. A new list redraws the chips and is kept; a failure or an
  /// unreadable answer keeps what the chips read now, and only the log hears of it.
  func readSiteNames() async {
    guard !inbox.offline, cockpit != ChatCockpit.nowhere else { return }
    do {
      let (data, response) = try await CockpitHTTP.data(for: try ChatSiteNames.request(cockpit: cockpit))
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard status == 200, let names = ChatSiteNames.parse(data) else {
        siteNamesFailed(status == 200 ? "unreadable" : "HTTP \(status)")
        return
      }
      guard names != ChatSiteNames.current else { return }
      ChatSiteNames.current = names
      changeLinks { $0.relabel() }
      database.setSetting(Self.siteNamesKey, String(decoding: names.saved, as: UTF8.self))
      siteNamesRevision += 1
      log.event("chat", ["action": "site_names_read", "sites": names.names.count])
    } catch is CancellationError {
    } catch let error as URLError where error.code == .cancelled {
    } catch {
      siteNamesFailed(error.localizedDescription)
    }
  }

  private func siteNamesFailed(_ why: String) {
    guard !Self.siteNamesFailed else { return }
    Self.siteNamesFailed = true
    log.event("chat", ["action": "site_names_failed", "reason": why])
  }

  func title(of key: String) -> String {
    threads.first { $0.key == key }?.title ?? movedTitles[key] ?? "Chat"
  }

  /// Who a message on this thread goes to: a skill's name on its thread (#632), otherwise Larry.
  func answeredBy(_ key: String?) -> String { threads.first { $0.key == key }?.answeredBy ?? "Larry" }

  /// Live threads with a reply Igor has not read, plus what has not left the phone: the tile's number.
  var badgeCount: Int { threads.filter { !$0.done && $0.unread > 0 }.count + inbox.waitingCount }
}
