//  The bar's microphone and its picker.

import BugKit
import ContextCore
import SwiftUI

/// Tap to record, tap to stop (#448): red with the seconds while recording, a spinner while it starts and while the
/// last words settle, dimmed during a call, when a tap says why instead. Every field with a Send has it beside Send
/// (#625): a chat's bar, and a question card's own answer on a board (story 889).
struct MicButton: View {
  @ObservedObject var voice: ChatVoiceModel
  let thread: String
  let draft: String
  var identifier = "chat-mic"
  /// The words the tap starts from, when they are not just `draft`.
  var willTap: (() -> String)?

  var body: some View {
    Button {
      voice.tap(thread: thread, draft: willTap?() ?? draft)
    } label: {
      Group {
        switch voice.phase {
        case .idle:
          Image(systemName: "mic").font(.title3)
            .foregroundStyle(voice.callLive ? Color.secondary : Color.accentColor)
        case .recording(let since):
          HStack(spacing: 3) {
            Image(systemName: "stop.circle.fill").font(.title3)
            TimelineView(.periodic(from: since, by: 1)) { context in
              Text(ChatVoice.elapsed(context.date.timeIntervalSince(since))).font(.caption.monospacedDigit())
            }
          }
          .foregroundStyle(.red)
        case .starting, .finishing:
          ProgressView()
        }
      }
      .frame(minWidth: 44, minHeight: 44)
      .contentShape(Rectangle())
    }
    .disabled(voice.phase == .starting || voice.phase == .finishing)
    .accessibilityLabel(label)
    .accessibilityIdentifier(identifier)
  }

  private var label: String {
    switch voice.phase {
    case .idle: return "Speak a message"
    case .recording: return "Stop recording"
    case .starting: return "Starting to listen"
    case .finishing: return "Transcribing"
    }
  }
}

/// Which microphone the next recording uses (#448, Igor 2026-10-26): Automatic or one of the phone's inputs, the
/// problem report's saved pick. Locked while recording and during a call. A full-width row a finger tall (#544), laid
/// out as BugKit's report microphone row. #531: BugKit's live input level under it, as the report shows. This menu
/// stays the app's own rather than BugKit's picker: the finger-tall row (#544), the call lock and the chat_voice lines.
struct MicPicker: View {
  @ObservedObject var voice: ChatVoiceModel

  var body: some View {
    Menu {
      Button {
        voice.selectMicrophone(nil)
      } label: {
        if voice.selectedMicrophoneID == nil { Label("Automatic", systemImage: "checkmark") } else { Text("Automatic") }
      }
      ForEach(voice.microphones) { mic in
        Button {
          voice.selectMicrophone(mic.id)
        } label: {
          if voice.selectedMicrophoneID == mic.id {
            Label(mic.name, systemImage: "checkmark")
          } else {
            Text(mic.name)
          }
        }
      }
      Divider()
      Button("Find microphones", systemImage: "arrow.clockwise") { voice.findMicrophones() }
        .accessibilityIdentifier("chat-mic-find")
    } label: {
      HStack(spacing: 6) {
        Text("Microphone").lineLimit(1).layoutPriority(1)
        Spacer(minLength: 8)
        Text(voice.microphoneName).foregroundStyle(.secondary).lineLimit(1)
        Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
      }
      .font(.subheadline)
      .frame(maxWidth: .infinity, minHeight: 44)
      .contentShape(Rectangle())
    }
    .disabled(!voice.canPickMicrophone)
    // After a relaunch the saved pick is an id until the inputs are listed: list them once so it reads by name.
    .onAppear { voice.pickerAppeared() }
    .accessibilityLabel("Microphone: \(voice.microphoneName)")
    .accessibilityIdentifier("chat-mic-picker")
  }
}
