//  A tap on a reply's notification, or a decision's, and which notifications show with the app open.

import ContextCore
import Foundation
import UserNotifications

/// A tap on a reply's notification opens its thread; one arriving while the app is open shows unless that thread
/// is already on screen.
final class ChatNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
  var open: (@MainActor (String) -> Void)?
  /// #582, story 829: a held call's notification opens the call screen.
  var openCall: (@MainActor () -> Void)?
  var onScreen: (@MainActor () -> String?)?
  /// Story 1714: a "New decision" alert's tap opens that ask's card; one arriving shows unless that card is on screen.
  var openAsk: (@MainActor (String) -> Void)?
  var askOnScreen: (@MainActor () -> String?)?
  var askArrived: (@MainActor () -> Void)?

  // The completion-handler forms, not the async ones: returning from an async one calls UIKit's completion off the main
  // thread, which raises "Call must be made on main thread" and kills the app on a tapped notification (#610).
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completion: @escaping () -> Void
  ) {
    let thread = response.notification.request.content.userInfo["thread"] as? String
    let call = response.notification.request.content.userInfo["call"] != nil
    let ask = AskPush.askID(from: response.notification.request.content.userInfo)
    Task { @MainActor in
      if let ask { openAsk?(ask) }
      if let thread { open?(thread) }
      if call { openCall?() }
      completion()
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let thread = notification.request.content.userInfo["thread"] as? String
    // A held call's notice with the app in front: the mic is already starting, so it never shows.
    let call = notification.request.content.userInfo["call"] != nil
    let ask = AskPush.askID(from: notification.request.content.userInfo)
    Task { @MainActor in
      if ask != nil { askArrived?() }
      let askShown = ask != nil && ask == askOnScreen?()
      completion(call || askShown || (thread != nil && thread == onScreen?()) ? [] : [.banner, .list, .sound])
    }
  }
}
