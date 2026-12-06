//  #1599, stories 1720, 1722 and 1729–1736, 1741: the Inbox's open asks on the wrist (spec *Decisions*,
//  *Notifications*). One button per option, the recommended one first; one tap answers; an answer never waits.

import ChatWireKit
import Foundation

/// One option as its button shows it.
public struct WatchOption: Codable, Equatable, Hashable, Sendable, Identifiable {
  public let key: String
  public let label: String
  /// "Recommended" or "Default"; nil on the others.
  public let mark: String?
  public var id: String { key }

  static let recommendedMark = "Recommended"

  public init(key: String, label: String, mark: String?) {
    self.key = key
    self.label = label
    self.mark = mark
  }
}

/// An open ask as the wrist shows it.
public struct WatchAsk: Codable, Equatable, Hashable, Sendable, Identifiable {
  public let id: String
  public let title: String
  /// Shortened: the rest is on the iPhone.
  public let context: String
  public let options: [WatchOption]
  /// Whether Larry offered an answer in Igor's own words, which the wrist leaves to the iPhone.
  public let hasOwnAnswer: Bool
  /// The version the watch showed, sent with an answer so a newer ask comes back as changed (story 1732).
  public let updatedAt: String

  public static let contextLimit = 280

  public init(
    id: String, title: String, context: String, options: [WatchOption], hasOwnAnswer: Bool = false,
    updatedAt: String = ""
  ) {
    self.id = id
    self.title = title
    self.context = context
    self.options = options
    self.hasOwnAnswer = hasOwnAnswer
    self.updatedAt = updatedAt
  }

  /// The recommended option first, marked; a different default marked in its own place; the rest in Larry's order
  /// (story 1729). Both marks, which `ChatAsk.marked` (one mark) can't give.
  public init(_ ask: ChatAsk) {
    let answerable = ask.options.filter { !ChatDecisions.isOther($0) }
    let recommended = answerable.first { $0.key == ask.recommendationKey }
    let rest = answerable.filter { $0.key != recommended?.key }
    let marked = (recommended.map { [$0] } ?? []) + rest
    self.init(
      id: ask.id, title: ask.title, context: WatchRelay.clip(ask.context, to: Self.contextLimit),
      options: marked.map { option in
        let mark =
          option.key == recommended?.key ? WatchOption.recommendedMark : option.key == ask.defaultKey ? "Default" : nil
        return WatchOption(key: option.key, label: option.label, mark: mark)
      },
      hasOwnAnswer: answerable.count < ask.options.count, updatedAt: ask.updatedAt)
  }
}

/// One ask read by id (a tapped alert, story 1722): still open, or finished, with its recorded answer when the
/// Cockpit has one (story 1733).
public enum WatchAskState: Codable, Equatable, Sendable {
  case open(WatchAsk)
  case finished(recorded: String?)
}

/// What an answer came to (spec *Decisions*).
public enum WatchAnswer: Codable, Equatable, Sendable {
  case done
  /// Answered or closed elsewhere first: the ask leaves the list (story 1731).
  case alreadyAnswered
  /// Edited since it loaded; the ask as it now is, for a fresh tap (story 1732).
  case changed(WatchAsk?)
  /// It couldn't go, or the Cockpit said no: why, and the ask stays (story 1730).
  case refused(String)
  /// Sent, but nothing certain came back: the ask is read again, never resent (story 1741).
  case unconfirmed
  /// Snoozed: the phone's line for when it wakes (story 2041).
  case snoozed(String)

  public static let alreadyAnsweredLine = "Already answered elsewhere"
  public static let changedLine = "This decision changed since it loaded — look again"
  public static let unconfirmedLine = "Couldn't confirm your answer"
  static let wrongLine = "The iPhone answered the wrong question"
}

/// A "New decision" alert's ask, as the phone's alert names it (`AskPush` in ContextCore, which the watch doesn't
/// link): its `ask_id`, bd's id shape, at most 128 characters.
public enum WatchAskLink {
  public static let askKey = "ask_id"

  public static func askID(from userInfo: [AnyHashable: Any]) -> String? {
    (userInfo[askKey] as? String).flatMap(checked)
  }

  /// The Smart Stack card's link to its decision (story 2010); nil for an id that isn't one.
  public static func url(_ id: String) -> URL? {
    checked(id).flatMap { URL(string: "\(WatchLink.scheme)://ask/\($0)") }
  }

  public static func askID(from url: URL) -> String? {
    guard url.scheme == WatchLink.scheme, url.host() == "ask", url.pathComponents.count == 2 else { return nil }
    return checked(url.lastPathComponent)
  }

  private static func checked(_ raw: String) -> String? {
    let id = raw.trimmingCharacters(in: .whitespaces)
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-_"))
    guard !id.isEmpty, id.count <= 128, id.unicodeScalars.allSatisfy(allowed.contains) else { return nil }
    return id
  }
}
