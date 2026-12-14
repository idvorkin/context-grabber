//  One message in a thread, and one still waiting in this phone's outbox.

import BugKit
import ContextCore
import SwiftUI

struct MessageBubble: View {
  let message: ChatMessage
  let thread: String
  /// A failure is all that followed it (#632): its receipt doesn't say done.
  let answerFailed: Bool
  /// Story 1614: more than one speaker besides Igor, so every reply says who wrote it.
  let group: Bool
  let chat: ChatModel
  let logger: BugLogger
  let react: (ChatReaction) -> Void
  let quote: () -> Void
  let copy: () -> Void
  let sendToNewChat: () -> Void
  /// A *Moved to a new chat* line's tap: that chat.
  let openMoved: (String) -> Void

  var body: some View {
    if let line = ChatMove.line(message) {
      systemLine(line)
    } else if message.isError {
      failure
    } else {
      bubble
    }
  }

  /// The Cockpit's own line (Send to new chat): quiet and centred, a link when it names the new chat.
  private func systemLine(_ line: ChatMove.Line) -> some View {
    HStack {
      Spacer(minLength: 0)
      if let moved = line.opens {
        Button {
          openMoved(moved)
        } label: {
          Label(line.words, systemImage: "arrowshape.turn.up.right")
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("chat-moved")
      } else {
        Text(line.words).foregroundStyle(.secondary).accessibilityIdentifier("chat-system")
      }
      Spacer(minLength: 0)
    }
    .font(.caption)
    .padding(.vertical, 2)
  }

  /// The speaker's name and letter over what they wrote: always for a skill (#632) and for Tony, and for every
  /// reply in a group chat (story 1614), Larry's in his purple. A two-party thread with Larry shows none.
  @ViewBuilder private var byline: some View {
    let speaker = ChatSpeaker.of(message)
    if !message.fromIgor, speaker.tone != .agent || group {
      HStack(spacing: 6) {
        Text(speaker.initial).font(.caption.weight(.semibold)).foregroundStyle(.white)
          .frame(width: 22, height: 22)
          .background(Color.speaker(speaker.tone), in: Circle())
          .accessibilityHidden(true)
        Text(speaker.label).font(.caption.weight(.semibold))
          .foregroundStyle(speaker.tone == .agent ? Color.larry : Color.secondary)
      }
      .accessibilityIdentifier("chat-byline-\(speaker.tone.rawValue)")
    }
  }

  /// Why the skill could not answer, copyable; the Cockpit's own words.
  private var failure: some View {
    VStack(alignment: .leading, spacing: 4) {
      byline
      BugProblemView(
        problem: .grabber(
          message.text, context: "ChatThreadView.skillReply",
          extra: [
            "thread": .string(thread), "message": .string(message.id),
            "skill": .string(ChatSpeaker.skillAuthor(message) ?? ""), "ts": .string(message.ts),
          ]), logger: logger)
    }
  }

  private var bubble: some View {
    HStack {
      if message.fromIgor { Spacer(minLength: 48) }
      VStack(alignment: message.fromIgor ? .trailing : .leading, spacing: 4) {
        byline
        ForEach(message.attachments, id: \.self) { ref in
          if let url = ChatWire.attachmentURL(ref, cockpit: chat.cockpit) {
            switch ChatWire.attachment(ref) {
            case .document(let ext, let label):
              let name = ChatWire.documentName(ref, text: message.text)
              ChatDocument(
                url: url, ref: ref, name: name, localName: ChatWire.localName(ref, name: name), ext: ext,
                label: label, message: message.id, logger: logger)
            case .file(let ext, let label):
              // Story 1762 (#1605): a download, named and sized by the Cockpit, never drawn as a picture.
              ChatDocument(
                url: url, ref: ref, name: ChatWire.fileName(ref, files: message.attachmentFiles),
                localName: ChatWire.localName(ref, name: message.attachmentFiles[ref]?.name), ext: ext,
                label: ChatWire.fileDetail(label, bytes: message.attachmentFiles[ref]?.bytes), message: message.id,
                logger: logger)
            case .image, nil:
              ChatImage(url: url, message: message.id, board: message.board, chat: chat, logger: logger)
            }
          }
        }
        if !message.text.isEmpty {
          BubbleText(text: message.text, chat: chat, thread: thread)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(
              message.fromIgor ? Color.accentColor : Color(.secondarySystemBackground),
              in: RoundedRectangle(cornerRadius: 16)
            )
            .foregroundStyle(message.fromIgor ? Color.white : Color.primary)
            .tint(message.fromIgor ? .white : .accentColor)
        }
        if message.fromIgor { receipt }
      }
      // #629: on the bubble, not the row, so holding the empty side opens nothing. It replaces selecting the text,
      // whose long press would take the same gesture; Copy keeps what that was for.
      .contextMenu { menu }
      if !message.fromIgor { Spacer(minLength: 48) }
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(
      message.fromIgor ? "chat-mine" : ChatSpeaker.skillAuthor(message) == nil ? "chat-larry" : "chat-skill")
  }

  /// `ChatHold.choices`: answering himself means nothing, and a picture alone has no words to quote or copy (518).
  @ViewBuilder private var menu: some View {
    ForEach(ChatHold.choices(for: message), id: \.self) { choice in
      Button(choice.label, systemImage: choice.systemImage) {
        switch choice {
        case .react(let reaction): react(reaction)
        case .quote: quote()
        case .copy: copy()
        case .sendToNewChat: sendToNewChat()
        }
      }
    }
  }

  @ViewBuilder private var receipt: some View {
    if answerFailed {
      Text(ChatMessage.Receipt.received.glyph ?? "").font(.caption)
    } else if let glyph = message.receipt.glyph {
      if message.receipt == .done {
        Text(glyph + (message.doneNote.map { " \($0)" } ?? "")).font(.caption).foregroundStyle(.secondary)
      } else {
        Text(glyph).font(.caption)
      }
    } else {
      Text("sent").font(.caption2).foregroundStyle(.secondary)
    }
  }
}

struct PendingBubble: View {
  let item: InboxItem
  let inbox: InboxModel
  let thumbnail: CGImage?
  /// #565: the last send found the Cockpit not answering.
  let away: Bool
  /// Who the thread's messages go to: Larry, or its skill (#632).
  let answeredBy: String
  let logger: BugLogger

  var body: some View {
    HStack {
      Spacer(minLength: 48)
      VStack(alignment: .trailing, spacing: 4) {
        if let thumbnail {
          Image(decorative: thumbnail, scale: 1).resizable().scaledToFit().frame(maxWidth: 200, maxHeight: 200)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        let text = ChatSend.text(for: item)
        if !text.isEmpty {
          Text(ChatText.linked(text))
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Color.accentColor.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
            .foregroundStyle(.white)
        }
        if item.status == .refused {
          BugProblemView(
            problem: .grabber(
              ChatSend.refusal(of: item, answeredBy: answeredBy), context: "ChatThreadView.send",
              extra: refusalExtra(item)),
            logger: logger)
          SendAgainButton(item: item, inbox: inbox)
        } else {
          Text(away ? "Not sent yet · the Cockpit isn't answering" : "Not sent yet").font(.caption2)
            .foregroundStyle(.orange)
        }
      }
    }
    .accessibilityIdentifier("chat-pending")
  }
}

#if DEBUG
  #Preview("Message bubbles") {
    ScrollView {
      VStack(spacing: 8) {
        ForEach(PreviewFixtures.messages) { message in
          MessageBubble(
            message: message, thread: "igor2-88g.1801", answerFailed: false, group: false, chat: PreviewFixtures.chat,
            logger: PreviewFixtures.logger, react: { _ in }, quote: {}, copy: {}, sendToNewChat: {}, openMoved: { _ in }
          )
        }
      }
      .padding()
    }
  }
#endif
