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
