//  Writing: the bar under a thread.

import BugKit
import ContextCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ComposeBar: View {
  @ObservedObject var chat: ChatModel
  @ObservedObject var voice: ChatVoiceModel
  let thread: String
  /// Where a Send goes (#536): a thread, a new chat's first message, or nowhere yet.
  let target: ChatNewThread.Target
  /// Who the field says it writes to (#632).
  let answeredBy: String
  let logger: BugLogger
  /// A new chat's first message on the phone, for the bar's line when it was refused (story 491).
  let first: InboxItem?
  /// A message to quote into the bar (#629): taken as soon as it is set.
  @Binding var quoting: ChatMessage?
  let hideMicPicker: Bool
  /// Whose unsent words these are (story 1794), and the thread's messages one of which may have started it.
  let place: ChatDrafts.Place
  var firstMessages: Set<String> = []
  @FocusState.Binding var focused: Bool
  /// What a Send does (`ChatNewThread.send`): into a thread, a new chat's fresh first message, or nothing yet.
  var sendAt: () -> ChatNewThread.Send = { .hold }
  @State private var draft = InboxDraft()
  @State private var preview: CGImage?
  @State private var hasImage = UIPasteboard.general.hasImages
  @State private var failure: String?
  @State private var picking = false
  /// Why the last pick didn't take, with what was picked (stories 493, 494).
  @State private var pickProblem: BugProblem?
  /// A new field after each send (#449): clearing the text alone could leave the old words in a field still editing.
  @State private var field = 0
  /// One Return at the end of the words sends (story 749).
  @State private var enters = ChatEnter()
  /// Where the cursor stands, so a modified Return's new line goes there (story 1704).
  @State private var selection: TextSelection?
  /// GRABBER_CHAT_ENTER=<words>: the words and a new line land in the bar as dictation would, for the simulator.
  @State private var enterHook = LaunchHooks.current.chat.enter

  var body: some View {
    VStack(spacing: 6) {
      if let failure {
        BugProblemView(
          problem: .grabber(
            failure, context: "ChatThreadView.send",
            extra: ["thread": .string(thread), "text_bytes": .int(draft.text.utf8.count)]), logger: logger)
      }
      if let pickProblem { BugProblemView(problem: pickProblem, logger: logger) }
      // #448: what the mic could not do, copyable, and its quieter line (a call has the mic, the five-minute stop),
      // each in the thread it came from only; then, in a new chat, where its next message stands (#536). All show.
      if voice.thread == thread, let problem = voice.problem() {
        BugProblemView(problem: problem, logger: logger)
      }
      if voice.thread == thread, let notice = voice.notice {
        Text(notice).font(.footnote).foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityIdentifier("chat-voice-notice")
      }
      if let line = ChatNewThread.barLine(target, first: first) {
        Text(line).font(.footnote).foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityIdentifier(target == .waiting ? "chat-new-waiting" : "chat-new-refused")
      }
      if let preview {
        HStack {
          Image(decorative: preview, scale: 1).resizable().scaledToFit().frame(maxHeight: 90)
            .clipShape(RoundedRectangle(cornerRadius: 8))
          Button("Remove image", role: .destructive) {
            draft.image = nil
            self.preview = nil
          }
          .font(.caption)
          Spacer()
        }
      }
      if let file = draft.file {
        HStack {
          Label(file.name, systemImage: "doc").lineLimit(1).truncationMode(.middle)
            .accessibilityIdentifier("chat-file-draft")
          Text(file.size).font(.caption).foregroundStyle(.secondary)
          Spacer()
          Button("Remove file", role: .destructive) { draft.file = nil }.font(.caption)
        }
      }
      // #1595: in an ask's thread, typing (keyboard up, nothing recording), the microphone row steps aside.
      if !hideMicPicker || voice.listening {
        MicPicker(voice: voice)
        BugInputLevelMeter(level: voice.inputLevel, accessibilityIdentifier: "chat-mic-level")
          // Idle it is an empty track: VoiceOver skips it rather than read "0 percent" between the row and the bar.
          .accessibilityHidden(!voice.listening)
      }
      HStack(alignment: .bottom, spacing: 8) {
        Button {
          picking = true
        } label: {
          Image(systemName: "paperclip").font(.title3)
        }
        .accessibilityLabel("Attach file")
        .accessibilityIdentifier("chat-attach")
        Button {
          paste(from: "button")
        } label: {
          Image(systemName: "photo.on.rectangle").font(.title3)
        }
        .disabled(!hasImage)
        .accessibilityLabel("Paste image")
        TextField("Message \(answeredBy)", text: $draft.text, selection: $selection, axis: .vertical)
          .lineLimit(1...6)
          .padding(.horizontal, 12).padding(.vertical, 8)
          .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
          .accessibilityIdentifier("chat-compose")
          .focused($focused)
          .onKeyPress(.return, phases: .down) { returnKey($0) }
          .macPastesImage { paste(from: "mac_paste") }
          .id(field)
        MicButton(voice: voice, thread: thread, draft: draft.text, willTap: { takeKept() })
        Button(action: send) {
          Image(systemName: "arrow.up.circle.fill").font(.title)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(!ChatNewThread.canSend(target, draftReady: draft.canAdd))
        .accessibilityLabel("Send")
        .accessibilityIdentifier("chat-send")
      }
    }
    .padding(.horizontal, 12).padding(.vertical, 8)
    .background(Color(.systemGroupedBackground))
    .fileImporter(isPresented: $picking, allowedContentTypes: [.data]) { attach($0) }
    // The words stream into the draft as Igor speaks, after what was typed, for him to read before he sends (#448).
    .onChange(of: voice.words) { _, _ in takeWords() }
    .onChange(of: draft.text) { old, new in sendOnEnter(from: old, to: new) }
    .modifier(
      ChatDraftKeeping(
        text: $draft.text, place: place, firstMessages: firstMessages,
        recording: { recordingHere }, willWrite: { enters.willWrite($0) }, takeSpoken: { takeWords() }, chat: chat)
    )
    .onChange(of: quoting) { _, message in
      if let message { take(quote: message) }
    }
    .onAppear {
      takeWords()
      // The voice button's new chat records as it opens (#637); the bar's own tap, so words and refusals land here.
      if ChatNewThread.takesVoiceOnOpen(target), chat.takeNewChatVoice() {
        voice.startNewChat(thread: thread, draft: takeKept())
      }
      // A new chat opens with the keyboard up (spec "A new chat", story 262), unless he is talking.
      if ChatNewThread.focusesOnOpen(target, recording: voice.recording) { focused = true }
      if let words = enterHook {
        enterHook = nil
        draft.text = words + "\n"
      }
    }
    .onDisappear { voice.cancel(thread: thread, why: "left_thread") }
    .onReceive(NotificationCenter.default.publisher(for: UIPasteboard.changedNotification)) { _ in
      hasImage = UIPasteboard.general.hasImages
    }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
      hasImage = UIPasteboard.general.hasImages
    }
  }

  private func takeWords() {
    guard let words = voice.take(thread: thread) else { return }
    enters.willWrite(words)
    draft.text = words
  }

  private var recordingHere: Bool { voice.recording && voice.thread == thread }

  /// The words a recording adds to: the bar's, with any kept for it and not shown yet.
  private func takeKept() -> String {
    guard let words = chat.keptWords(at: place, firstMessages: firstMessages, recording: recordingHere),
      !words.isEmpty
    else { return draft.text }
    if words != draft.text {
      enters.willWrite(words)
      draft.text = words
    }
    return words
  }

  /// A recording writes over the bar from where it began, so it stops first, its words so far kept (story 541).
  private func take(quote message: ChatMessage) {
    takeWords()
    voice.sent(thread: thread, why: "quoted")
    let quoted = ChatQuote.appended(message, to: draft.text)
    enters.willWrite(quoted)
    draft.text = quoted
    focused = true
    quoting = nil
  }

  /// `how`: the Paste image button, or on a Mac the paste key or menu (#730).
  private func paste(from how: String) {
    guard let data = Self.clipboardImage(), let picture = InboxSend.thumbnail(data) else {
      let board = UIPasteboard.general
      chat.logAction(
        "image_pasted",
        ["how": how, "read": false, "has_image": board.hasImages, "types": Array(board.types.prefix(8))])
      failure = "The clipboard image could not be read. Copy the image again and try Paste image."
      return
    }
    chat.logAction("image_pasted", ["how": how, "read": true, "bytes": data.count])
    draft.image = data
    draft.file = nil
    preview = picture
    clearProblems()
  }

  /// Story 482: one attachment to a message, the newer. A problem leaves the draft as it was (stories 493, 494).
  private func attach(_ result: Result<URL, Error>) {
    do {
      let url = try result.get()
      let bytes: Int
      switch try ChatFile.read(url) {
      case .image(let data):
        guard let picture = InboxSend.thumbnail(data) else {
          throw ChatFile.Problem.unreadable(name: url.lastPathComponent, reason: "the picture could not be drawn")
        }
        draft.image = data
        draft.file = nil
        preview = picture
        bytes = data.count
      case .file(let file):
        draft.file = file
        draft.image = nil
        preview = nil
        bytes = file.data.count
      }
      clearProblems()
      chat.logAction("file_picked", ["file_type": ChatFile.type(of: url.lastPathComponent), "bytes": bytes])
    } catch {
      pickProblem = .grabber(
        error.localizedDescription, context: "ChatThreadView.attach", extra: ["thread": .string(thread)])
      chat.logAttachFailure(error)
    }
  }

  private func clearProblems() {
    failure = nil
    pickProblem = nil
  }

  /// Story 749: the words, their new line off, go as Send would send them; what Send would refuse stays as typed.
  private func sendOnEnter(from old: String, to new: String) {
    guard let asked = enters.change(from: old, to: new), ChatNewThread.canSend(target, draftReady: draft.canAdd)
    else { return }
    chat.logAction("enter_sent", ["thread": thread, "how": asked.alone ? "return" : "with_words"])
    enters.willWrite(asked.text)
    draft.text = asked.text
    send()
  }

  /// Story 1704: on a hardware keyboard, Shift-, Option- and Command-Return put a new line at the cursor and never send.
  /// On a Mac a plain Return sends wherever the cursor stands (story 677); elsewhere it goes into the field, and the
  /// rule reads it there as any keyboard's Return.
  private func returnKey(_ press: KeyPress) -> KeyPress.Result {
    if !press.modifiers.isDisjoint(with: [.shift, .option, .command]) {
      newLine(
        key: press.modifiers.contains(.command) ? "command" : press.modifiers.contains(.option) ? "option" : "shift")
      return .handled
    }
    #if targetEnvironment(macCatalyst)
      if ChatNewThread.canSend(target, draftReady: draft.canAdd) { send() }
      return .handled
    #else
      return .ignored
    #endif
  }

  /// A new line where the cursor stands, written by the bar itself so it is not read as a Return; with no cursor known,
  /// at the end. `key`: which modifier asked, for the log.
  private func newLine(key: String) {
    let text = draft.text
    var range = (text.count, text.count)
    if case .selection(let picked) = selection?.indices {
      // Clamped first: an index from before the last edit can point past the text.
      let offset = { (index: String.Index) in text[..<min(index, text.endIndex)].count }
      range = (offset(picked.lowerBound), offset(picked.upperBound))
    }
    let (new, cursor) = ChatEnter.newLine(in: text, from: range.0, to: range.1)
    enters.willWrite(new)
    draft.text = new
    selection = TextSelection(insertionPoint: new.index(new.startIndex, offsetBy: cursor))
    chat.logAction("new_line_key", ["thread": thread, "key": key, "at_end": range.0 == text.count])
  }

  private func send() {
    let sentFrom = place
    do {
      switch sendAt() {
      case .thread(let key): try chat.send(&draft, thread: key)
      case .start(let id): try chat.send(&draft, thread: nil, id: id)
      case .hold: return
      }
      // The message took the words heard so far: a recording still going stops, so none come back (#546).
      voice.sent(thread: thread)
      // From where they were written: a new chat's place has moved on by the next update.
      ChatDraftStore.shared.set("", at: sentFrom)
      ChatDraftStore.shared.write()
      preview = nil
      selection = nil
      clearProblems()
      let wasFocused = focused
      field += 1
      Task { @MainActor in
        if wasFocused { focused = true }
        chat.noteBarAfterSend(thread: thread, leftChars: draft.text.count)
      }
    } catch {
      failure = "The message could not be kept on the phone: \(error.localizedDescription)"
    }
  }

  /// The image's bytes as copied, so a photo keeps its format and its orientation; only an image with no bytes on
  /// the clipboard is drawn upright into a JPEG.
  static func clipboardImage() -> Data? {
    let board = UIPasteboard.general
    let types = board.types.compactMap(UTType.init).filter { $0.conforms(to: .image) }
    if let raw = types.lazy.compactMap({ board.data(forPasteboardType: $0.identifier) }).first(where: {
      InboxSend.thumbnail($0, maxPixels: 1) != nil
    }) {
      return raw
    }
    guard let image = board.image else { return nil }
    let format = UIGraphicsImageRendererFormat.preferred()
    format.scale = image.scale
    return UIGraphicsImageRenderer(size: image.size, format: format).jpegData(withCompressionQuality: 0.9) { _ in
      image.draw(at: .zero)
    }
  }
}
