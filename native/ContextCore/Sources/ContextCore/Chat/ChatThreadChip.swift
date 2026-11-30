//  A thread's chip and link, as the Cockpit sends them on each thread (#1564, stories 1705 and 1706; spec
//  2026-10-25-native-chat-design.md, "A thread's chip and link"). Server-driven: the app shows whatever chip it is given
//  and has no rule of its own for which threads get one. Both are optional; a malformed one is dropped, never an error.

#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

/// `"chip": {"label": "Page", "icon": "doc.richtext", "tint": "blue"}`; only the label is required.
public struct ChatThreadChip: Decodable, Equatable, Sendable {
  /// The five colours the Cockpit may name; anything else is gray.
  public enum Tint: String, Sendable {
    case blue, green, orange, purple, gray
  }

  public let label: String
  /// An SF Symbol name. The app checks the phone knows it, and shows the label alone when it doesn't.
  public let icon: String?
  public let tint: Tint

  enum CodingKeys: String, CodingKey { case label, icon, tint }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let label = try c.decode(String.self, forKey: .label).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !label.isEmpty else {
      throw DecodingError.dataCorruptedError(forKey: .label, in: c, debugDescription: "a chip needs a label")
    }
    self.label = label
    icon = try c.decodeIfPresent(String.self, forKey: .icon)
    tint = try c.decodeIfPresent(String.self, forKey: .tint).flatMap(Tint.init(rawValue:)) ?? .gray
  }
}

/// `"link": {"url": "https://…", "label": "blog-editing-workflow"}`; a web address only.
public struct ChatThreadLink: Decodable, Equatable, Sendable {
  public let url: URL
  /// What *Open …* says: the Cockpit's label, else the public address's host and path.
  public let label: String

  enum CodingKeys: String, CodingKey { case url, label }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let text = try c.decode(String.self, forKey: .url)
    guard let parsed = URL(string: text, encodingInvalidCharacters: false),
      let scheme = parsed.scheme?.lowercased(), scheme == "http" || scheme == "https",
      let host = parsed.host(percentEncoded: false), !host.isEmpty
    else {
      throw DecodingError.dataCorruptedError(forKey: .url, in: c, debugDescription: "a link needs an http(s) url")
    }
    url = parsed
    if let given = try c.decodeIfPresent(String.self, forKey: .label) {
      label = given.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !label.isEmpty else {
        throw DecodingError.dataCorruptedError(forKey: .label, in: c, debugDescription: "a link label cannot be empty")
      }
    } else {
      let canonicalHost = host.lowercased()
      guard canonicalHost != CockpitPage.host, canonicalHost != CockpitPage.host + "." else {
        throw DecodingError.dataCorruptedError(forKey: .label, in: c, debugDescription: "a Cockpit link needs a label")
      }
      label = host + parsed.path(percentEncoded: false)
    }
  }
}

/// Server-driven pieces, slice 1 (#1564 option A, story 1708): an action the Cockpit offers on a thread's long press,
/// `{"id": "archive", "label": "Archive", "kind": "post"}`. A kind this build doesn't know is dropped, never an error.
public struct ChatThreadAction: Decodable, Equatable, Sendable, Identifiable {
  public enum Kind: String, Sendable {
    /// Opens `url` in the browser.
    case open
    /// Copies `url`.
    case copy
    /// `POST /chat/<key>/action {"id": …}`: waits on the phone while the Cockpit can't be reached.
    case post
  }

  /// The Cockpit's name for the action, unique on its thread; what a `post` sends.
  public let id: String
  public let label: String
  public let kind: Kind
  /// A web address; required by `open` and `copy`.
  public let url: URL?
  /// An SF Symbol name; the app shows none when the phone doesn't know it.
  public let icon: String?
  public let destructive: Bool

  enum CodingKeys: String, CodingKey { case id, label, kind, url, icon, destructive }

  public init(id: String, label: String, kind: Kind, url: URL? = nil, icon: String? = nil, destructive: Bool = false) {
    self.id = id
    self.label = label
    self.kind = kind
    self.url = url
    self.icon = icon
    self.destructive = destructive
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let id = try c.decode(String.self, forKey: .id).trimmingCharacters(in: .whitespacesAndNewlines)
    let label = try c.decode(String.self, forKey: .label).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !id.isEmpty, !label.isEmpty else {
      throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "an action needs an id and a label")
    }
    guard let kind = Kind(rawValue: try c.decode(String.self, forKey: .kind)) else {
      throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "an action kind this build lacks")
    }
    var url: URL?
    if let text = try c.decodeIfPresent(String.self, forKey: .url) {
      guard let parsed = URL(string: text, encodingInvalidCharacters: false),
        let scheme = parsed.scheme?.lowercased(), scheme == "http" || scheme == "https",
        parsed.host(percentEncoded: false)?.isEmpty == false
      else {
        throw DecodingError.dataCorruptedError(forKey: .url, in: c, debugDescription: "an action url must be http(s)")
      }
      url = parsed
    }
    if kind != .post, url == nil {
      throw DecodingError.dataCorruptedError(forKey: .url, in: c, debugDescription: "open and copy need a url")
    }
    self.id = id
    self.label = label
    self.kind = kind
    self.url = url
    icon = try c.decodeIfPresent(String.self, forKey: .icon)
    destructive = (try? c.decodeIfPresent(Bool.self, forKey: .destructive)) ?? false
  }
}

/// A list the Cockpit sends where one bad entry is left out and the rest kept.
struct ChatLossyList<Element: Decodable>: Decodable {
  let elements: [Element]

  /// Takes any one value, whatever its shape, so the list moves past an entry it can't read.
  private struct Skip: Decodable {
    init(from decoder: Decoder) throws {}
  }

  init(from decoder: Decoder) throws {
    var c = try decoder.unkeyedContainer()
    var kept: [Element] = []
    while !c.isAtEnd {
      if let element = try? c.decode(Element.self) {
        kept.append(element)
      } else if (try? c.decode(Skip.self)) == nil {
        break
      }
    }
    elements = kept
  }
}

extension ChatThreadChip {
  /// How many chips a row draws (story 1707): more would crowd the title.
  public static let rowLimit = 3
}
