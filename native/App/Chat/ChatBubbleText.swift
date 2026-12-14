//  A message's words: links, tables, a blog-review batch, and the chips flowing in its lines.

import ContextCore
import SwiftUI

/// Links in a message's words are tappable; a table is the only Markdown a bubble reads (story 747).
enum ChatText {
  static func linked(_ text: String) -> AttributedString {
    var out = AttributedString(text)
    guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return out }
    let ns = text as NSString
    for match in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
      guard let url = match.url, ChatLinks.tappableInWords(url), let range = Range(match.range, in: text),
        let lower = AttributedString.Index(range.lowerBound, within: out),
        let upper = AttributedString.Index(range.upperBound, within: out)
      else { continue }
      out[lower..<upper].link = url
    }
    return out
  }
}

/// A message as its words and tables (story 747, `ChatTables`): a table is a grid, the rest `BubbleWords`. The board's
/// conversation bubbles use it too (#1384, story 1277).
struct BubbleText: View {
  let text: String
  let chat: ChatModel
  let thread: String

  var body: some View {
    if let batch = ChatReviewBatch.parse(text) {
      ReviewBatchCard(batch: batch, chat: chat, thread: thread)
    } else {
      VStack(alignment: .leading, spacing: 4) {
        ForEach(Array(ChatTables.blocks(in: text).enumerated()), id: \.offset) { _, block in
          switch block {
          case .text(let words): BubbleWords(text: words, chat: chat, thread: thread)
          case .table(let table): BubbleTable(table: table, chat: chat, thread: thread)
          }
        }
      }
    }
  }
}

/// A pasted blog-review batch (story 748, `ChatReviewBatch`): the page's chip and its count, a chip per note that
/// opens to the quote in its context and the whole comment.
private struct ReviewBatchCard: View {
  let batch: ChatReviewBatch
  let chat: ChatModel
  let thread: String
  @State private var open: Set<Int> = []
  /// GRABBER_CHAT_REVIEW=open: the card's first note opens by itself, for the simulator.
  @State private var openHook = LaunchHooks.current.chat.reviewOpen
  @Environment(\.openURL) private var openURL
  @Environment(\.bubbleLinkOpened) private var linkOpened

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        if let url = batch.page {
          let link = ChatLink(url: url, kind: .web, label: batch.title, id: url.absoluteString)
          LinkChip(link: link) {
            if let linkOpened { linkOpened(link) } else { chat.logLinkOpened(link, thread: thread, from: "review") }
            openURL(url)
          }
        } else {
          Text(batch.title).font(.caption.weight(.medium))
        }
        Text(batch.count).font(.caption).foregroundStyle(.secondary)
      }
      ForEach(Array(batch.notes.enumerated()), id: \.offset) { index, note in
        VStack(alignment: .leading, spacing: 4) {
          Button {
            toggle(index, from: "tap")
          } label: {
            HStack(spacing: 4) {
              Image(systemName: open.contains(index) ? "chevron.down" : "chevron.right")
              Text(note.label).lineLimit(1)
            }
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Color(.tertiarySystemFill), in: Capsule())
          }
          .buttonStyle(.borderless)
          .accessibilityIdentifier("chat-review-note")
          if open.contains(index) {
            context(note).font(.callout)
            if !note.comment.isEmpty { Text(note.comment) }
          }
        }
      }
    }
    .accessibilityIdentifier("chat-review-card")
    .task { runOpenHook() }
  }

  /// The note's place in the batch goes to the log, never its words.
  private func toggle(_ index: Int, from place: String) {
    let opening = !open.contains(index)
    if opening { open.insert(index) } else { open.remove(index) }
    chat.logAction("review_note", ["thread": thread, "note": index, "open": opening, "from": place])
  }

  private func runOpenHook() {
    guard openHook else { return }
    openHook = false
    toggle(0, from: "hook")
  }

  /// "…the words before *the quote* the words after…", the context dimmed.
  private func context(_ note: ChatReviewBatch.Note) -> Text {
    let before = Text(note.before).foregroundStyle(.secondary)
    let after = Text(note.after).foregroundStyle(.secondary)
    return Text("\(before)\(Text(note.quote).italic())\(after)")
  }
}

/// A table in a bubble (story 747): the heading in bold, a line between rows, a long cell wrapping in its column, and
/// sideways scrolling when it is wider than the bubble.
private struct BubbleTable: View {
  let table: ChatTables.Table
  let chat: ChatModel
  let thread: String

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
        GridRow { cells(table.heading).bold() }
        ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
          Divider().gridCellUnsizedAxes(.horizontal)
          GridRow { cells(row) }
        }
      }
      .padding(.vertical, 2)
    }
    // A scroll view's cells are lost in the bubble's combined label, so the table says its rows itself.
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(table.spoken)
  }

  private func cells(_ texts: [String]) -> some View {
    ForEach(Array(texts.enumerated()), id: \.offset) { column, text in
      let (grid, frame, words) = align(column)
      BubbleWords(text: text, chat: chat, thread: thread)
        .frame(maxWidth: 180, alignment: frame)
        .multilineTextAlignment(words)
        .gridColumnAlignment(grid)
    }
  }

  private func align(_ column: Int) -> (HorizontalAlignment, Alignment, TextAlignment) {
    switch column < table.alignments.count ? table.alignments[column] : .leading {
    case .leading: (.leading, .leading, .leading)
    case .center: (.center, .center, .center)
    case .trailing: (.trailing, .trailing, .trailing)
    }
  }
}

/// Words with their links as the strip's chips (story 743, `ChatBubbleLinks`): a line with no chip is one text as
/// before; a line with one flows word by word, so the chip sits where the link was written.
private struct BubbleWords: View {
  let text: String
  let chat: ChatModel
  let thread: String
  @Environment(\.openURL) private var openURL
  @Environment(\.bubbleLinkOpened) private var linkOpened

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(Array(ChatBubbleLinks.paragraphs(in: text).enumerated()), id: \.offset) { _, paragraph in
        switch paragraph {
        case .plain(let words):
          Text(ChatText.linked(words.isEmpty ? " " : words))
        case .flow(let tokens):
          WordFlow {
            ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
              switch token {
              case .word(let word):
                Text(ChatText.linked(word))
              case .chip(let link, let leading, let trailing):
                HStack(spacing: 1) {
                  if !leading.isEmpty { Text(leading) }
                  LinkChip(link: chat.withStates([link]).first ?? link) { open(link) }
                  if !trailing.isEmpty { Text(trailing) }
                }
              }
            }
          }
        }
      }
    }
  }

  private func open(_ link: ChatLink) {
    if let linkOpened { linkOpened(link) } else { chat.logLinkOpened(link, thread: thread, from: "bubble") }
    openURL(link.url)
  }
}

/// Words and chips left to right, wrapping as text does (story 743).
/// ponytail: a single word wider than the bubble is not broken, it is squeezed to the bubble's width.
struct WordFlow: Layout {
  var spacing: CGFloat = 4
  var lineSpacing: CGFloat = 4

  private struct Row {
    var items: [Int] = []
    var width: CGFloat = 0
    var height: CGFloat = 0
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let laidOut = rows(width: proposal.width ?? .infinity, subviews)
    let height = laidOut.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, laidOut.count - 1))
    return CGSize(width: laidOut.map(\.width).max() ?? 0, height: height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var y = bounds.minY
    for row in rows(width: bounds.width, subviews) {
      var x = bounds.minX
      for index in row.items {
        var size = subviews[index].sizeThatFits(.unspecified)
        size.width = min(size.width, bounds.width)
        subviews[index].place(
          at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
        x += size.width + spacing
      }
      y += row.height + lineSpacing
    }
  }

  private func rows(width: CGFloat, _ subviews: Subviews) -> [Row] {
    var rows: [Row] = []
    var row = Row()
    for index in subviews.indices {
      var size = subviews[index].sizeThatFits(.unspecified)
      size.width = min(size.width, width)
      if !row.items.isEmpty, row.width + spacing + size.width > width {
        rows.append(row)
        row = Row()
      }
      row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
      row.height = max(row.height, size.height)
      row.items.append(index)
    }
    if !row.items.isEmpty { rows.append(row) }
    return rows
  }
}
