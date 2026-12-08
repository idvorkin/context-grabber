//  #305, story 038: Grabber Native in any app's share sheet. A small card previews what is shared (a link, text,
//  one image, or one file of any type since #1605, stories 1745–1748), takes an optional message (#673), and *Start a chat* (chat, spec 2026-10-25) writes it to the Inbox in the App Group and closes at once.
//  The app sends it to Larry later (story 039). The one question asked of the network here is which recent chats to
//  offer beside *New chat* (#587, stories 495–499), and nothing waits for its answer. A link that started a chat in the
//  last eight hours has that chat recommended, first in the list (#794, story 559): the app wrote which chat beside the
//  Inbox. The message is spoken with the keyboard's dictation key: iOS refused this extension the microphone on every
//  tap of the mic button it had (#793, #1135, story 546).

import BugKit
import ContextCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
  private let shared = Shared()
  private let recent = RecentChats()
  private let opened = Date()
  /// Stories 155 and 157 (#876): the card's own session log and problem reports, in the App Group, where the app takes
  /// the reports into its own and sends them to the Mac. Nil without the group.
  private let reports = ShareReports.folder().map { folder in
    let log = SessionLog(prefix: "share", documents: folder, fields: ["build": .string(ShareCard.buildLine)])
    BugStore(documents: folder).pruneLogs(logger: log.logger)
    return (folder: folder, log: log)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    if let reports {
      // An error the card shows as a BugProblemView files itself here, once per context per 10 minutes. The report is
      // the app's once it takes it, so it carries the app's name and bundle; the card's bundle stays in its context.
      let log = reports.log
      let writer = BugReportWriter(
        store: BugStore(documents: reports.folder), info: .fromMainBundle(device: BugAppInfo.hardwareModel()),
        logger: log.logger)
      BugProblemFiler.current = .auto(
        BugAutoReporter(writer: writer), screen: { "share" }, sessionLog: { log.position }, flushLog: { log.flush() })
    }
    let card = UIHostingController(
      rootView: ShareCard(
        shared: shared,
        recent: recent,
        retry: { [weak self] in self?.readChats(again: true) },
        add: { [weak self] note, thread in
          guard let self else { return nil }
          return self.add(note: note, thread: thread)
        },
        cancel: { [weak self] in self?.close(cancelled: true) }, logger: reports?.log.logger))
    addChild(card)
    card.view.frame = view.bounds
    card.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(card.view)
    card.didMove(toParent: self)
    let reading = Task { await shared.load(extensionContext?.inputItems as? [NSExtensionItem] ?? []) }
    self.reading = reading
    readChats(again: false)
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(keyboardCameUp), name: UIResponder.keyboardDidShowNotification, object: nil)
  }

  private var reading: Task<Void, Never>?
  /// #1620: how long the keyboard took, for the log; a hardware keyboard shows none.
  private var keyboardMs: Int?
  private func sinceOpened() -> Int { Int(Date().timeIntervalSince(opened) * 1000) }

  @objc private func keyboardCameUp() {
    guard keyboardMs == nil else { return }
    let ms = sinceOpened()
    keyboardMs = ms
    reports?.log.event("share_card", ["action": "keyboard_up", "ms": .int(ms)])
  }

  /// The focus waits for the card to be on screen: a field focused before that gets no keyboard.
  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    recent.onScreen = true
  }

  /// The list of chats, read beside the card: nothing on the card waits for it (#1620).
  private func readChats(again: Bool) {
    guard let reading else { return }
    Task { await recent.load(shared: shared, read: reading, again: again, log: reports?.log) }
  }

  /// The host taking the card away, however it does: SwiftUI's onDisappear is not proven to fire then.
  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    shared.discardFile()
    reports?.log.flush()
  }

  /// Nil when kept; otherwise why not, for the card to show.
  private func add(note: String, thread: String?) -> String? {
    guard let store = InboxStore.shared(cockpit: ChatCockpit.address(override: nil)) else {
      return "This build has no App Group, so the Inbox is unreachable."
    }
    guard var item = shared.item(note: note) else { return shared.problem ?? "Nothing to add yet." }
    item.thread = thread
    item.offered = recent.card.offered(keyboardMs: keyboardMs)
    do {
      if let staged = shared.file {
        try store.add(item, copying: staged.url)
      } else {
        try store.add(item, image: shared.image, imageExtension: shared.imageExtension)
      }
    } catch {
      return "The Inbox could not be written: \(error.localizedDescription)"
    }
    close(cancelled: false)
    return nil
  }

  private func close(cancelled: Bool) {
    shared.discardFile()
    if cancelled {
      extensionContext?.cancelRequest(withError: NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError))
    } else {
      extensionContext?.completeRequest(returningItems: nil)
    }
  }
}

/// What the share sheet handed over, read once: a web link first, then an image, then text, then any file (#1605). A
/// text file, one offered with its file URL, is a file; a picture file is a picture.
@MainActor
final class Shared: ObservableObject {
  @Published private(set) var url: URL?
  @Published private(set) var text: String?
  @Published private(set) var image: Data?
  /// The image's preview, decoded once.
  @Published private(set) var preview: CGImage?
  @Published private(set) var problem: String?
  /// A file of any type (#1605, story 1745), copied into the card's own temporary folder as it was read, so it is never
  /// held in memory; the Inbox copies it from there.
  @Published private(set) var file: StagedFile?
  typealias StagedFile = (url: URL, name: String, bytes: Int)
  /// What the share offered and what failed, carried by a copied problem (Codex on #387).
  private(set) var problemState = ""
  private(set) var problemExpected = false
  @Published private(set) var loaded = false
  private var discarded = false
  private(set) var imageExtension = "jpg"
  /// The types the other app offered, for the log (#673): it settles what a share really hands over.
  private var offeredTypes = ""

  func load(_ items: [NSExtensionItem]) async {
    defer { loaded = true }
    let providers = items.flatMap { $0.attachments ?? [] }
    let offered = providers.flatMap(\.registeredTypeIdentifiers).joined(separator: ", ")
    offeredTypes = offered
    if let found = await ShareLink.find(in: providers, markedUp: { await Self.text($0).0 }) {
      url = found
      text = items.first?.attributedContentText?.string.nilIfEmpty
      return
    }
    if let p = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) {
      let type =
        p.registeredTypeIdentifiers.compactMap(UTType.init).first { $0.conforms(to: .image) } ?? .jpeg
      let (data, error) = await Self.data(p, type: type)
      if let data {
        image = data
        preview = InboxSend.thumbnail(data)
        imageExtension = type.preferredFilenameExtension ?? "jpg"
      } else {
        fail("The picture could not be read.", state: "type: \(type.identifier); error: \(error ?? "none")", offered)
      }
      return
    }
    // Any text, as the share sheet's rule offers it: plain, or marked up (RTF, HTML) and turned plain (Codex on #387).
    if let p = providers.first(where: { $0.holds(.text) && !$0.holds(.fileURL) }) {
      let (found, state) = await Self.text(p)
      guard let found, !found.isEmpty else { return fail("The shared text could not be read.", state: state, offered) }
      text = found
      return
    }
    // Any file (#1605): what is left once no link, image or text was offered.
    if let p = providers.first(where: { Self.fileType($0) != nil || $0.holds(.fileURL) }) {
      let type = Self.fileType(p)
      switch await Self.stage(p, type: type) {
      case .success(let staged):
        file = staged
        if discarded { discardFile() }
      case .failure(let problem):
        let state = "type: \((type ?? .fileURL).identifier); \(Self.describe(problem))"
        fail(problem.localizedDescription, state: state, offered)
      }
      return
    }
    fail(
      "Grabber Native takes a link, some text, one image or one file.", state: "nothing it reads", offered,
      expected: true)
  }

  /// The card's own copy of a shared file goes when the card does: the Inbox has its own by then, or it was cancelled.
  func discardFile() {
    discarded = true
    guard let file else { return }
    try? FileManager.default.removeItem(at: file.url.deletingLastPathComponent())
    self.file = nil
  }

  private func fail(_ message: String, state: String, _ offered: String, expected: Bool = false) {
    problemExpected = expected
    problem = message
    problemState = "\(state); offered: \(offered.isEmpty ? "nothing" : offered)"
  }

  func item(note: String) -> InboxItem? {
    let now = Int64(Date().timeIntervalSince1970 * 1000)
    let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
    var item: InboxItem
    if let url {
      item = InboxItem(kind: .link, sharedAt: now, url: url.absoluteString, text: text, note: note)
    } else if image != nil {
      item = InboxItem(kind: .image, sharedAt: now, note: note)
    } else if let file {
      item = InboxItem(kind: .file, sharedAt: now, note: note, fileName: file.name)
    } else if let text {
      item = InboxItem(kind: .text, sharedAt: now, text: text, note: note)
    } else {
      return nil
    }
    item.shareTypes = offeredTypes
    return item
  }

  private static func data(_ provider: NSItemProvider, type: UTType) async -> (Data?, String?) {
    await withCheckedContinuation { done in
      _ = provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, error in
        done.resume(returning: (data, error.map { "\($0)" }))
      }
    }
  }

  /// A shared file copied, not read, into this card's temporary folder: the provider's file lives only inside its
  /// handler. Without a type of its own, the file its file URL points to.
  private static func stage(_ provider: NSItemProvider, type: UTType?) async -> Result<StagedFile, ChatFile.Problem> {
    await withCheckedContinuation { done in
      let finish: @Sendable (URL?, Error?) -> Void = { url, error in
        done.resume(returning: copy(url, named: provider.suggestedName, error: error))
      }
      if let type {
        _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier, completionHandler: finish)
      } else {
        _ = provider.loadObject(ofClass: URL.self, completionHandler: finish)
      }
    }
  }

  /// The size is judged first, so a file over the Cockpit's cap is never copied.
  private nonisolated static func copy(
    _ url: URL?, named suggested: String?, error: Error?
  ) -> Result<StagedFile, ChatFile.Problem> {
    guard let url, url.isFileURL else {
      let reason = error?.localizedDescription ?? "no file was handed over"
      return .failure(.unreadable(name: suggested ?? "the file", reason: reason))
    }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let name = url.lastPathComponent
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
      let bytes = try ChatFile.checkSize(url)
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let staged = folder.appendingPathComponent(name)
      try FileManager.default.copyItem(at: url, to: staged)
      return .success((staged, name, bytes))
    } catch let problem as ChatFile.Problem {
      return .failure(problem)
    } catch {
      try? FileManager.default.removeItem(at: folder)
      return .failure(.unreadable(name: name, reason: error.localizedDescription))
    }
  }

  /// The file's own type: the first offered that is data and not an address (public.url and public.file-url are data too).
  private static func fileType(_ provider: NSItemProvider) -> UTType? {
    provider.registeredTypeIdentifiers.compactMap { UTType($0) }
      .first { $0.conforms(to: .data) && !$0.conforms(to: .url) }
  }

  /// The copyable state of a file problem: its case and sizes, from the log's fields.
  private static func describe(_ problem: ChatFile.Problem) -> String {
    problem.logFields.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: "; ")
  }

  /// Plain text as it is; RTF and HTML through NSAttributedString; any other text type as UTF-8. The state says
  /// which type was read and what failed, for a copied problem.
  private static func text(_ provider: NSItemProvider) async -> (String?, String) {
    if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
      let plain = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String
    {
      return (plain, "type: public.plain-text")
    }
    let type =
      provider.registeredTypeIdentifiers.compactMap(UTType.init).first { $0.conforms(to: .text) } ?? .plainText
    let (data, error) = await data(provider, type: type)
    guard let data else { return (nil, "type: \(type.identifier); error: \(error ?? "none")") }
    let kind: NSAttributedString.DocumentType? =
      type.conforms(to: .rtf) ? .rtf : type.conforms(to: .html) ? .html : nil
    if let kind {
      let read = try? NSAttributedString(data: data, options: [.documentType: kind], documentAttributes: nil)
      return (read?.string, "type: \(type.identifier)")
    }
    return (String(data: data, encoding: .utf8), "type: \(type.identifier)")
  }
}

/// The card's words, tick and list. The chats are asked of the Cockpit as it opens, and again on Retry.
@MainActor
final class RecentChats: ObservableObject {
  @Published var card = ShareCardState()
  @Published var onScreen = false

  func load(shared: Shared, read reading: Task<Void, Never>, again: Bool, log: SessionLog?) async {
    if again, !card.retry() { return }
    let now = Date()
    let cockpit = Self.cockpit
    let (answer, ms) = await Self.timedRead(cockpit: cockpit)
    let firstFailure = card.recordRead(answer, ms: ms)
    guard case .threads(let live) = answer else {
      if firstFailure {
        log?.event(
          "error",
          [
            "where": "share_card_chats_read", "message": .string(ShareThreads.offered(answer)),
            "ms": .int(ms), "again": .bool(again),
          ])
      }
      return
    }
    log?.event(
      "share_card",
      [
        "action": "chats_read", "ms": .int(ms), "again": .bool(again),
        "outcome": .string(ShareThreads.offered(answer)),
      ])
    await reading.value
    var recommended: String?
    if let url = shared.url {
      // The app recorded which chat each shared link started, beside the Inbox in the App Group.
      let starts = InboxStore.shared(cockpit: cockpit)?.linkStarts(now: now) ?? []
      recommended = ShareSameLink.recommended(url: url.absoluteString, starts: starts, live: live, now: now)
    }
    card.showChats(live, recommended: recommended)
  }

  @concurrent
  private nonisolated static func timedRead(cockpit: String) async -> (ShareThreads.Read, Int) {
    let started = ContinuousClock.now
    let answer = await ShareThreads.read(cockpit: cockpit) { try await CockpitFetch.data(for: $0) }
    return (answer, Int((ContinuousClock.now - started) / .milliseconds(1)))
  }

  /// An extension gets no launch hooks, so a simulator's card reads from the address the app's last launch left in the
  /// App Group (GRABBER_CHAT_URL), and from nowhere without one (#525).
  private static var cockpit: String {
    #if targetEnvironment(simulator)
      let left = UserDefaults(suiteName: InboxStore.appGroup)?.string(forKey: ShareCardHook.cockpitKey)
      return ChatCockpit.address(override: left)
    #else
      return ChatCockpit.address(override: nil)
    #endif
  }
}

struct ShareCard: View {
  @ObservedObject var shared: Shared
  @ObservedObject var recent: RecentChats
  let retry: () -> Void
  let add: (String, String?) -> String?
  let cancel: () -> Void
  @FocusState private var writing: Bool
  @State private var failure: String?
  /// Where the failed add was going, for its problem's state.
  @State private var failedTo = ""
  @State private var added = false
  /// The card's own session log, so a problem's Copy and filing are logged; nil without the App Group.
  var logger: BugLogger?

  var body: some View {
    NavigationStack {
      Form {
        // First, so a preview that arrives late never moves the field he is typing in (#1620).
        Section("Message") {
          // Spoken with the keyboard's dictation key: iOS gives this extension no microphone (#1135, story 546).
          // `card.message` is what he writes: it lands as a chat message (#673), kept as the item's note.
          TextField("Optional", text: $recent.card.message, axis: .vertical).lineLimit(1...4)
            .focused($writing).accessibilityLabel("Message")
        }
        Section { preview }
        destinations
        // Story 157 (bead context-grabber-0d7g): both errors are Copy error problems, so each files itself.
        if let problem = shared.problem {
          Section {
            BugProblemView(
              problem: Self.problem(
                problem, context: "share card: reading what was shared", state: shared.problemState,
                autoFile: !shared.problemExpected),
              logger: logger)
          }
        }
        if let failure {
          Section {
            BugProblemView(
              problem: Self.problem(failure, context: "share card: adding to the Inbox", state: failedTo),
              logger: logger)
          }
        }
      }
      .navigationTitle("Grabber Native")
      .navigationBarTitleDisplayMode(.inline)
      .onChange(of: recent.onScreen, initial: true) { _, shown in if shown { writing = true } }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: cancel) }
        ToolbarItem(placement: .confirmationAction) {
          Button(recent.card.button) {
            failure = add(recent.card.message, recent.card.thread)
            failedTo = "to: \(recent.card.thread.map { "chat \($0)" } ?? "a new chat")"
            added = failure == nil
          }
          .disabled(!recent.card.canSend(loaded: shared.loaded, problem: shared.problem != nil, added: added))
        }
      }
    }
  }

  /// A Copy error problem on the card (story 157): its context names the operation, its state what explains it.
  static func problem(_ message: String, context: String, state: String, autoFile: Bool = true) -> BugProblem {
    BugProblem(
      message: message, context: context, build: buildLine, extra: ["state": .string(state)], autoFile: autoFile)
  }

  /// BugAppInfo.buildLine's shape, "1.2 (34) abc1234"; GitSha is the app's key, in this extension's Info.plist too.
  static var buildLine: String {
    let info = { Bundle.main.object(forInfoDictionaryKey: $0) as? String ?? "unknown" }
    return "\(info("CFBundleShortVersionString")) (\(info("CFBundleVersion"))) \(info("GitSha"))"
  }

  private var destinations: some View {
    Section("Send to") {
      destination("New chat", age: nil, key: nil)
      switch recent.card.read {
      case nil:
        ProgressView().accessibilityLabel("Reading your recent chats")
      case .threads(let live):
        ForEach(ShareThreads.rows(live, recommended: recent.card.recommended)) {
          destination($0.title, age: $0.lastAt, key: $0.key, sameLink: $0.key == recent.card.recommended)
        }
      case .problem(let why):
        // The card's copyable idiom, as below; the list being out of reach is normal, so it stays small.
        VStack(alignment: .leading, spacing: 4) {
          Text(why).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
          HStack(spacing: 20) {
            Button("Copy") { UIPasteboard.general.string = "ShareCard.recentChats: \(why)" }
            Button("Retry", action: retry)
          }.font(.caption).buttonStyle(.borderless)
        }
      }
    }
  }

  /// `sameLink`: the chat this link started lately, recommended and never ticked for him (story 559).
  private func destination(_ title: String, age: Date?, key: String?, sameLink: Bool = false) -> some View {
    Button {
      recent.card.pick(key)
    } label: {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(title).lineLimit(1).foregroundStyle(.primary)
          if sameLink { Text("Same link").font(.caption).foregroundStyle(.tint) }
        }
        Spacer()
        if let age {
          Text(age, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
            .font(.caption).foregroundStyle(.secondary)
        }
        if recent.card.thread == key { Image(systemName: "checkmark").foregroundStyle(.tint) }
      }
    }
    .accessibilityAddTraits(recent.card.thread == key ? .isSelected : [])
    .accessibilityIdentifier("share-chat-\(key ?? "")", isEnabled: key != nil)
  }

  @ViewBuilder private var preview: some View {
    if !shared.loaded {
      ProgressView()
    } else if let url = shared.url {
      VStack(alignment: .leading, spacing: 4) {
        if let title = shared.text { Text(title).font(.headline).lineLimit(2) }
        Text(url.host ?? url.absoluteString).font(.subheadline)
        Text(url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(2)
      }
    } else if let picture = shared.preview {
      Image(decorative: picture, scale: 1).resizable().scaledToFit().frame(maxHeight: 220)
    } else if let text = shared.text {
      Text(text).lineLimit(4)
    } else if let file = shared.file {
      Label {
        VStack(alignment: .leading, spacing: 2) {
          Text(file.name).lineLimit(2)
          Text(ChatFile.size(file.bytes)).font(.caption).foregroundStyle(.secondary)
        }
      } icon: {
        Image(systemName: "doc")
      }
    } else if shared.problem == nil {
      Text("Nothing to share.").foregroundStyle(.secondary)
    }
  }
}

extension String {
  fileprivate var nilIfEmpty: String? { isEmpty ? nil : self }
}
