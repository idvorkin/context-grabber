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
  public enum Tint: String, Sendable, CaseIterable {
    case blue, green, orange, purple, gray
  }

  public let label: String
  /// An SF Symbol name. The app checks the phone knows it, and shows the label alone when it doesn't.
  public let icon: String?
  public let tint: Tint

  public init(label: String, icon: String? = nil, tint: Tint = .gray) {
    self.label = label
    self.icon = icon
    self.tint = tint
  }

  enum CodingKeys: String, CodingKey { case label, icon, tint }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let label = ((try? c.decode(String.self, forKey: .label)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard !label.isEmpty else {
      throw DecodingError.dataCorruptedError(forKey: .label, in: c, debugDescription: "a chip needs a label")
    }
    self.label = label
    icon = (try? c.decode(String.self, forKey: .icon)).flatMap { $0.isEmpty ? nil : $0 }
    tint = (try? c.decode(String.self, forKey: .tint)).flatMap(Tint.init(rawValue:)) ?? .gray
  }
}

/// `"link": {"url": "https://…", "label": "blog-editing-workflow"}`; a web address only.
public struct ChatThreadLink: Decodable, Equatable, Sendable {
  public let url: URL
  /// What *Open …* says: the Cockpit's label, else the address's host and path.
  public let label: String

  public init?(url: String, label: String? = nil) {
    guard let parsed = ChatThreadLink.web(url) else { return nil }
    self.url = parsed
    self.label = ChatThreadLink.name(label, parsed)
  }

  enum CodingKeys: String, CodingKey { case url, label }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    guard let parsed = ChatThreadLink.web((try? c.decode(String.self, forKey: .url)) ?? "") else {
      throw DecodingError.dataCorruptedError(forKey: .url, in: c, debugDescription: "a link needs an http(s) url")
    }
    url = parsed
    label = ChatThreadLink.name(try? c.decode(String.self, forKey: .label), parsed)
  }

  static func web(_ text: String) -> URL? {
    guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
      let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
      let host = url.host, !host.isEmpty
    else { return nil }
    return url
  }

  static func name(_ label: String?, _ url: URL) -> String {
    let given = (label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if !given.isEmpty { return given }
    let path = url.path == "/" ? "" : url.path
    return (url.host ?? "") + path
  }
}

/// Decodes an optional chip or link leniently: absent or malformed is nil, never a failed thread list.
struct Lenient<T: Decodable>: Decodable {
  let value: T?
  init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}
