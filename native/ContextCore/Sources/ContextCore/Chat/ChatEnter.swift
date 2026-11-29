//  Story 749: one Return at the end of a chat message sends it, the new line taken off (Igor, 2026-11-29: "Let's have a
//  single Enter send data on the chat, so I don't think we need to do double Enter here"). The bar feeds every change of
//  its text here; whatever wrote the change (the on-screen keyboard, a hardware one, a dictation tool) looks the same,
//  so the rule reads only the text. A hardware keyboard's Shift-, Option- and Command-Return (story 1704) write their
//  new line through `newLine`, and the bar marks that write as its own.

import Foundation

public struct ChatEnter: Sendable {
  /// A send the Return asked for: the words with their trailing new lines and spaces taken off.
  public struct Send: Equatable, Sendable {
    public let text: String
    /// True when the change was the Return alone; false when words came with it in one go (a dictation tool, a paste).
    public let alone: Bool
  }

  /// Text the bar wrote itself (a quote, the chat mic's words, a modified Return's new line), so its change is not
  /// read as a Return.
  private var written: String?

  public init() {}

  /// The bar is about to set its text to `text` itself: that change is not typing.
  public mutating func willWrite(_ text: String) {
    written = text
  }

  /// The text changed from `old` to `new`. A send when this change brought a new line at the end of words; nil for
  /// anything else, an ordinary edit.
  public mutating func change(from old: String, to new: String) -> Send? {
    if let written {
      self.written = nil
      if written == new { return nil }
    }
    let (words, newlines) = Self.split(new)
    // A change that shortens the text is a deletion, never a Return: cutting the last line of words can leave the
    // blank lines above it at the end, and that must not send the paragraph before it.
    guard !words.isEmpty, new.count >= old.count else { return nil }
    let (oldWords, oldNewlines) = Self.split(old)
    // Words and their new line written in one go after the end of a bar that already ended in a new line (a modified
    // Return's, a quote's) add no trailing new line, yet they are a Return at the end all the same.
    let wordsAddedAtTheEnd = newlines > 0 && words != oldWords && new.hasPrefix(old)
    guard newlines > oldNewlines || wordsAddedAtTheEnd else { return nil }
    return Send(text: words, alone: words == oldWords)
  }

  /// `text` with a new line in place of the characters from `start` to `end` (offsets in characters, clamped to the
  /// text), and the offset just after it, where the cursor goes.
  public static func newLine(in text: String, from start: Int, to end: Int) -> (text: String, cursor: Int) {
    let lower = min(max(0, min(start, end)), text.count)
    let upper = min(max(lower, max(start, end)), text.count)
    var result = text
    let from = result.index(result.startIndex, offsetBy: lower)
    let to = result.index(result.startIndex, offsetBy: upper)
    result.replaceSubrange(from..<to, with: "\n")
    return (result, lower + 1)
  }

  /// The text without its trailing whitespace, and how many new lines that trailing whitespace held.
  static func split(_ text: String) -> (words: String, newlines: Int) {
    var end = text.endIndex
    var newlines = 0
    while end > text.startIndex {
      let before = text.index(before: end)
      let character = text[before]
      guard character.isWhitespace else { break }
      if character.isNewline { newlines += 1 }
      end = before
    }
    return (String(text[..<end]), newlines)
  }
}
