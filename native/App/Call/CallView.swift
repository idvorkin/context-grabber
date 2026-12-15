//  The call screen (stories 080–095): Call Larry, the calling ring, one compact call line, the live line, the
//  captions, the Diagnostics fold, and at the bottom one row of mute (the voice level), restart and hang-up (story
//  082). Closing it leaves a live call running; the home screen's Call row brings it back.

import ContextCore
import SwiftUI
import UIKit

private let hangUpRed = Color(red: 0.902, green: 0.224, blue: 0.275)

struct CallView: View {
  @ObservedObject var call: CallModel
  let onDone: () -> Void
  /// Story 1078: opens the call's own chat thread.
  let onOpenThread: (String) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var diagnosticsOpen = false
  @State private var copied = false
  @State private var expanded: Set<Int> = []
  @State private var problemDiagnostics = ""

  var body: some View {
    VStack(spacing: 0) {
      callLine
      // Stories 1088-1089: why live heart rate didn't start or end; the call carries on.
      LiveHeartRateNote(live: call.liveHeartRate).padding(.horizontal)
      threadLink
      if call.snapshot.isActive || call.snapshot.state == .ended { Divider() }
      content
      // Story 082 (2026-12-14): in thumb reach, under the captions, which scroll above it.
      if call.snapshot.isActive { controls }
    }
    .onAppear { keepAwake() }
    .onDisappear { setAwake(false) }
    .onChange(of: call.snapshot.isActive) { _, _ in keepAwake() }
    .onChange(of: call.snapshot.problem, initial: true) { _, _ in refreshProblemDiagnostics() }
    .onChange(of: call.snapshot.state == .ended) { _, _ in refreshProblemDiagnostics() }
  }

  private func refreshProblemDiagnostics() {
    guard call.snapshot.problem != nil || call.snapshot.state == .ended else { return }
    problemDiagnostics = call.diagnosticsText()
  }

  /// While this screen is in front during a call the screen stays lit; the call no longer depends on it.
  private func keepAwake() { setAwake(call.snapshot.isActive) }

  private func setAwake(_ on: Bool) {
    guard UIApplication.shared.isIdleTimerDisabled != on else { return }
    UIApplication.shared.isIdleTimerDisabled = on
  }

  // MARK: - the call line

  private var callLine: some View {
    HStack(spacing: 4) {
      Button("Done", action: onDone).padding(.trailing, 4)
      TimelineView(.periodic(from: .now, by: 1)) { context in
        Text(call.status(now: context.date))
          .font(.subheadline.monospacedDigit())
          .foregroundStyle(call.snapshot.endedBadly ? .red : .secondary)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .accessibilityIdentifier("call-status")
      }
      Spacer(minLength: 4)
    }
    .padding(.horizontal, 12)
    .frame(minHeight: 44)
  }

  /// Story 1078: the call's own chat thread, once the Cockpit says it exists; the Cockpit's Talk tab's words.
  @ViewBuilder private var threadLink: some View {
    if let key = call.snapshot.thread, call.snapshot.isActive || call.snapshot.state == .ended {
      Button {
        onOpenThread(key)
      } label: {
        Text("This call's chat \u{2192}").font(.subheadline)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 16)
      .padding(.bottom, 6)
      .accessibilityIdentifier("call-thread-link")
    }
  }

  // MARK: - the controls row (story 082)

  /// Mute at the left end, Restart in the middle, the red hang-up at the right end: the phone's width keeps mute and
  /// hang-up apart.
  private var controls: some View {
    HStack(alignment: .top) {
      voiceControl
      Spacer(minLength: 24)
      controlButton(word: "Restart", label: "Restart call", id: "call-restart", action: call.restart) {
        Image(systemName: "arrow.clockwise").font(.system(size: 24, weight: .semibold)).foregroundStyle(.primary)
          .frame(width: controlSize, height: controlSize)
          .background(Circle().fill(Color(.secondarySystemFill)))
      }
      Spacer(minLength: 24)
      controlButton(word: "End", label: "Hang up", id: "call-hang-up", action: { call.hangUp(from: "call_line") }) {
        Image(systemName: "phone.down.fill").font(.system(size: 26, weight: .semibold)).foregroundStyle(.white)
          .frame(width: controlSize, height: controlSize)
          .background(Circle().fill(hangUpRed))
      }
    }
    .padding(.horizontal, 28)
    .padding(.top, 10)
    .padding(.bottom, 6)
  }

  private let controlSize: CGFloat = 60

  /// The voice control is the mute: a disc that swells with Igor's voice; muted, it dims, freezes and is slashed.
  private var voiceControl: some View {
    let muted = call.snapshot.muted
    return controlButton(
      word: muted ? "Muted" : "Mute", label: muted ? "Unmute" : "Mute", id: "call-mute", action: call.toggleMute
    ) {
      ZStack {
        Circle().fill(Color(.secondarySystemFill))
        Circle().fill(Color.accentColor.opacity(0.3))
          .scaleEffect(muted ? 0.6 : 0.5 + 0.5 * call.level)
          .animation(.linear(duration: 0.1), value: call.level)
        Image(systemName: muted ? "mic.slash.fill" : "mic.fill")
          .font(.system(size: 24, weight: .semibold))
          .foregroundStyle(muted ? .red : .primary)
      }
      .frame(width: controlSize, height: controlSize)
      .opacity(muted ? 0.5 : 1)
    }
  }

  /// A round control with its word under it; the whole column answers the tap.
  private func controlButton<Face: View>(
    word: String, label: String, id: String, action: @escaping () -> Void, @ViewBuilder face: () -> Face
  ) -> some View {
    Button(action: action) {
      VStack(spacing: 6) {
        face()
        Text(word).font(.caption.weight(.medium)).foregroundStyle(.secondary)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
    .accessibilityIdentifier(id)
  }

  // MARK: - the body

  @ViewBuilder private var content: some View {
    switch call.snapshot.state {
    case .connecting:
      calling
    case .live:
      liveLine
      devicesMenu
      heldBanner
      problemBanner
      captions
    case .idle, .ended:
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if call.snapshot.state == .ended { ending }
          picker
          Button {
            call.start(from: "call_screen")
          } label: {
            Label("Call Larry", systemImage: "phone.fill")
              .font(.title2.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 14)
          }
          .buttonStyle(.borderedProminent)
          .tint(.green)
          .accessibilityIdentifier("call-larry")
          if !call.snapshot.captions.isEmpty {
            VStack(alignment: .leading, spacing: 8) { ForEach(call.snapshot.captions) { captionRow($0) } }
          }
          diagnostics
        }
        .padding()
      }
    }
  }

  /// The way the Phone app calls: a ring pulsing around a handset; still under Reduce Motion.
  private var calling: some View {
    VStack(spacing: 18) {
      Spacer()
      PulseRing(still: reduceMotion)
      Text("Calling Larry…").font(.title2.weight(.semibold))
      Text(call.snapshot.backend?.label ?? "").foregroundStyle(.secondary)
      Spacer()
      diagnostics.padding(.horizontal)
    }
    .frame(maxWidth: .infinity)
  }

  /// What the recognizer hears Igor saying right now, big, before the agent has it (story 084); marked sent once he
  /// has finished the sentence and it has left the phone (#897, story 332); *not heard yet* once that has gone on for
  /// 8 seconds without the agent having it (story 1837).
  private var liveLine: some View {
    let pending = call.snapshot.captions.last { $0.who == .igor && $0.pending }
    let muted = call.snapshot.muted
    let text = muted ? "muted" : (pending?.text ?? "")
    let sent = !muted && !text.isEmpty && pending?.sent == true
    // Story 1837: sent 8 s ago and the agent still doesn't have it.
    let unheard = sent && pending?.unheard == true
    return ScrollViewReader { proxy in
      ScrollView {
        Text(text.isEmpty ? "listening…" : text)
          .font(.title2)
          .foregroundStyle(text.isEmpty ? .tertiary : .primary)
          .frame(maxWidth: .infinity, alignment: .leading)
          // Story 1837: the mark sits below the words, never over the last of them.
          .padding(.bottom, sent ? 18 : 0)
          .id("live")
      }
      .frame(height: 76)
      .padding(.horizontal, 12)
      .background(Color(.secondarySystemBackground))
      .overlay(alignment: .bottomTrailing) {
        if unheard {
          Text("not heard yet").font(.caption2.weight(.semibold)).foregroundStyle(.orange).padding(6)
            .accessibilityIdentifier("call-live-unheard")
        } else if sent {
          Text("sent").font(.caption2).foregroundStyle(.tertiary).padding(6)
            .accessibilityIdentifier("call-live-sent")
        }
      }
      .onChange(of: text) { _, _ in proxy.scrollTo("live", anchor: .bottom) }
    }
  }

  /// Story 086, #293: the devices line, a menu during the call: the microphone and the output by name.
  private var devicesMenu: some View {
    Menu {
      if let route = call.devices {
        Section("Microphone") {
          ForEach(CallDevices.microphones(route, chosen: call.chosenInput), id: \.name) { item in
            Button {
              call.chooseInput(item.id)
            } label: {
              deviceLabel(item)
            }
          }
        }
        Section("Output") {
          ForEach(CallDevices.outputs(route, chosen: call.chosenOutput), id: \.name) { item in
            Button {
              call.chooseOutput(item.id ?? AudioRouting.auto)
            } label: {
              deviceLabel(item)
            }
          }
        }
      }
    } label: {
      HStack(spacing: 6) {
        Image(systemName: "mic")
        Text(call.route).lineLimit(1).truncationMode(.middle)
        Spacer(minLength: 4)
        Image(systemName: "chevron.up.chevron.down")
      }
      .font(.footnote)
      .foregroundStyle(.secondary)
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .contentShape(Rectangle())
    }
    .simultaneousGesture(TapGesture().onEnded { call.refreshDevices() })
    .accessibilityLabel("Microphone and output: \(call.route)")
    .accessibilityIdentifier("call-devices-menu")
  }

  @ViewBuilder private func deviceLabel(_ item: CallDevices.Item) -> some View {
    if item.checked { Label(item.name, systemImage: "checkmark") } else { Text(item.name) }
  }

  /// #582, story 829: the call waits for the app before its mic can start.
  @ViewBuilder private var heldBanner: some View {
    if call.snapshot.held {
      VStack(alignment: .leading, spacing: 2) {
        Label(CallHold.waiting, systemImage: "mic.slash").font(.callout)
        if call.holdNoticeRefused {
          Text("Notifications are off for Grabber, so no notification was sent.").font(.caption)
        }
      }
      .foregroundStyle(.secondary)
      .padding(.horizontal, 12).padding(.vertical, 6)
      .accessibilityIdentifier("call-held")
    }
  }

  /// Story 1834: the one copyable card, its diagnostics behind Copy error.
  @ViewBuilder private var problemBanner: some View {
    if let problem = call.snapshot.problem {
      CallProblemCard(
        problem: CallProblems.trouble(problem, diagnostics: problemDiagnostics), logger: call.bugLogger,
        id: "call-trouble"
      )
      .padding(.horizontal, 12).padding(.vertical, 6)
    }
  }

  private var captions: some View {
    let rows = call.snapshot.captions.filter { !($0.who == .igor && $0.pending) }
    return ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 8) {
          if rows.isEmpty { Text("Say hello.").foregroundStyle(.secondary) }
          ForEach(rows) { captionRow($0).id($0.id) }
          diagnostics.padding(.top, 12)
        }
        .padding(12)
      }
      .onChange(of: call.snapshot.captions) { _, _ in
        if let last = rows.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
      }
    }
  }

  private func captionRow(_ row: CaptionRow) -> some View {
    let isTool = row.who == .tool
    return HStack(alignment: .firstTextBaseline, spacing: 8) {
      // Story 1077: what is Larry's own is in his purple, as on the Cockpit (its story 322).
      Text(label(row.who)).font(.caption.weight(.semibold))
        .foregroundStyle(row.who.isLarrysOwn(on: call.snapshot.backend ?? call.backend) ? Color.larry : Color.secondary)
        .frame(width: 40, alignment: .leading)
      Text(row.text)
        .foregroundStyle(row.who == .note || isTool ? .secondary : .primary)
        .lineLimit(isTool && !expanded.contains(row.id) ? 2 : nil)
        .onTapGesture {
          guard isTool else { return }
          if expanded.contains(row.id) { expanded.remove(row.id) } else { expanded.insert(row.id) }
        }
      // #467, #897, story 216: the agent has it, no answer yet. Small and quiet; it goes when he answers.
      if row.heard {
        Text("heard").font(.caption2).foregroundStyle(.tertiary).accessibilityIdentifier("call-caption-heard")
      }
    }
  }

  /// Never wider than five characters: Igor, Tony — the voice (Larry on Direct, #436) — and Larry for what Larry put
  /// in himself.
  private func label(_ who: CaptionWho) -> String {
    switch who {
    case .igor: return "Igor"
    case .larry: return (call.snapshot.backend ?? call.backend).speaker
    case .tool, .note: return "Larry"
    }
  }

  @ViewBuilder private var ending: some View {
    // #582: a held call's five-minute ending is a hang-up's, yet its reason is copyable like a failure's.
    if call.snapshot.endedBadly || call.snapshot.endedReason == CallHold.timedOut {
      // Story 1833: the one copyable card; the call files its own report, so the card files none.
      CallProblemCard(
        problem: CallProblems.ending(call.snapshot.endedReason, diagnostics: problemDiagnostics),
        logger: call.bugLogger, id: "call-error")
    }
  }

  private var picker: some View {
    VStack(alignment: .leading, spacing: 10) {
      Picker("Backend", selection: $call.backend) {
        ForEach(CallBackend.allCases, id: \.self) { Text($0.shortLabel).tag($0) }
      }
      .pickerStyle(.segmented)
      if CallVoice.hasPick(call.backend) {
        Picker("Voice", selection: $call.voice) {
          ForEach(CallVoice.allCases, id: \.self) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
      }
      if CallSTT.hasPick(call.backend) {
        Picker("Speech to text", selection: $call.stt) {
          ForEach(CallSTT.allCases, id: \.self) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("call-stt")
      }
      Text(CallVoice.hasPick(call.backend) ? "\(call.route) · \(call.voice.label)" : call.route)
        .font(.footnote).foregroundStyle(.secondary)
        .accessibilityIdentifier("call-devices")
    }
  }

  // MARK: - diagnostics

  private var diagnostics: some View {
    DisclosureGroup("Diagnostics", isExpanded: $diagnosticsOpen) {
      VStack(alignment: .leading, spacing: 8) {
        Text("route: \(call.route)").font(.caption.monospaced())
        HStack {
          Button(copied ? "Copied" : "Copy diagnostics") {
            call.copyDiagnostics()
            copied = true
            Task {
              try? await Task.sleep(for: .seconds(1.5))
              copied = false
            }
          }
        }
        .buttonStyle(.bordered)
        if diagnosticsOpen {
          let _ = call.logVersion
          Text(call.events.lines.suffix(400).joined(separator: "\n"))
            .font(.system(size: 10, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
    .accessibilityIdentifier("call-diagnostics")
  }
}

private struct PulseRing: View {
  let still: Bool
  @State private var on = false

  var body: some View {
    ZStack {
      Circle().stroke(Color.green.opacity(0.5), lineWidth: 3)
        .frame(width: 120, height: 120)
        .scaleEffect(still ? 1 : (on ? 1.5 : 1))
        .opacity(still ? 1 : (on ? 0 : 1))
      Circle().fill(Color.green).frame(width: 96, height: 96)
      Image(systemName: "phone.fill").font(.system(size: 40)).foregroundStyle(.white)
    }
    .frame(width: 180, height: 180)
    .onAppear {
      guard !still else { return }
      withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) { on = true }
    }
  }
}
