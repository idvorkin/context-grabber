//  #305 phase 2, story 039: an Inbox item to Larry on the Cockpit — since chat (spec 2026-10-25) as a chat message,
//  `ChatSend`. Reaching the tailnet host is the permission; the Cockpit wants its own https Origin from a native app,
//  since no token is set up. Each item goes once: a resend is recognised by its id. This file keeps the image rules
//  and the sender.

import Foundation

#if canImport(ImageIO)
  import ImageIO
  import UniformTypeIdentifiers
#endif

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum InboxSend {
  /// The Cockpit's cap on a decoded image or attachment: 100 MiB since 2026-11-24 (cockpit 7920f19, #1426).
  public static let maxImageBytes = 100 * 1024 * 1024

  #if canImport(ImageIO)
    /// PNG, JPEG, GIF and WebP go as they are; anything else (HEIC) becomes a JPEG, made smaller until it fits the
    /// Cockpit's 100 MB. Nil when the bytes are not an image ImageIO can read.
    public static func sendable(_ image: Data, maxBytes: Int = maxImageBytes) -> Data? {
      guard let source = CGImageSourceCreateWithData(image as CFData, nil) else { return nil }
      let type = CGImageSourceGetType(source).map { $0 as String }
      let kept: Set<String> = [UTType.png, .jpeg, .gif, .webP].map(\.identifier).reduce(into: []) { $0.insert($1) }
      if let type, kept.contains(type), image.count <= maxBytes { return image }
      let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
      let long = max(
        props?[kCGImagePropertyPixelWidth] as? Int ?? 4096, props?[kCGImagePropertyPixelHeight] as? Int ?? 0)
      // The whole picture first (up to 4096 on its long side), then three quarters each time, down to 512.
      let first = min(long, 4096)
      let sides = sequence(first: first) { $0 * 3 / 4 }.prefix { $0 == first || $0 >= 512 }
      for side in sides {
        let options: [CFString: Any] = [
          kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side,
          kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else {
          return nil
        }
        CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        if out.length <= maxBytes { return out as Data }
      }
      return nil
    }

    /// A small picture for a preview, decoded at most `maxPixels` on its long side: a full-size photo decoded whole
    /// would take hundreds of MB, past the share extension's memory (local review).
    public static func thumbnail(_ image: Data, maxPixels: Int = 600) -> CGImage? {
      guard let source = CGImageSourceCreateWithData(image as CFData, nil) else { return nil }
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true,
      ]
      return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func mime(of image: Data) -> String {
      guard let source = CGImageSourceCreateWithData(image as CFData, nil),
        let type = CGImageSourceGetType(source).flatMap({ UTType($0 as String) })
      else { return "application/octet-stream" }
      return type.preferredMIMEType ?? "application/octet-stream"
    }
  #else
    // Linux (just test-linux) has no ImageIO: no image can be read, so each is refused and goes as bytes of no known
    // type. The image rules are tested on the Mac only.
    public static func sendable(_ image: Data, maxBytes: Int = maxImageBytes) -> Data? { nil }
    static func mime(of image: Data) -> String { "application/octet-stream" }
  #endif

  static func origin(of url: URL) -> String { CockpitPage.origin(of: url) }

  static func iso(_ ms: Int64) -> String {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
  }
}

/// Sends what waits, oldest first, and records each answer. Stops at the first retry: the Cockpit is unreachable, so
/// the rest would fail the same way.
public struct InboxSender: Sendable {
  public typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

  /// What an upload sends: bytes in memory, or a file on disk read a piece at a time (story 1772).
  public enum UploadBody: Sendable, Equatable {
    case bytes(Data)
    case file(URL)
  }

  /// Sends an upload's request with its body. The app's (`urlSessionUpload`) streams a file and follows no redirect
  /// (story 1773).
  public typealias Upload = @Sendable (URLRequest, UploadBody) async throws -> (Data, URLResponse)

  /// An image's bytes made ready to upload, nil when they can't be: `InboxSend.sendable` in the app. A test can hand in
  /// its own, so the sending rules run where there is no ImageIO (`just test-linux`).
  public typealias ReadyImage = @Sendable (Data) -> Data?

  let store: InboxStore
  let cockpit: String
  let transport: Transport
  let threads: WhiteboardThreads
  let readyImage: ReadyImage
  let sendUpload: Upload

  public init(
    store: InboxStore, cockpit: String, threads: WhiteboardThreads = WhiteboardThreads(),
    readyImage: @escaping ReadyImage = { InboxSend.sendable($0) }, upload: @escaping Upload,
    transport: @escaping Transport
  ) {
    self.store = store
    self.cockpit = cockpit
    self.threads = threads
    self.readyImage = readyImage
    self.transport = transport
    self.sendUpload = upload
  }

  public struct Report: Equatable, Sendable {
    public var sent: [String] = []
    public var refused: [String] = []
    public var retry: String?
    /// #565: the retry was the Cockpit not answering (a timeout, no connection), not an error it answered with.
    public var unreachable = false
    /// Boards whose thread with Larry this send started, moved or forgot (context-grabber-e3vb): their iCloud copy
    /// carries the thread, so the app syncs the boards now rather than at the next unrelated sync.
    public var boardThreads: [String] = []
  }

  /// `log` gets one line per item: the event's fields, never the content. Chat (spec 2026-10-25): an item is a
  /// chat message — its image or file uploaded first, then posted to its thread or as a new one.
  public func sendWaiting(now: @Sendable () -> Date = { Date() }, log: (String, [String: Any]) -> Void) async
    -> Report
  {
    var report = Report()
    // #525: no address is nothing to retry. It all waits for a launch that names one, and the log says why.
    guard cockpit != ChatCockpit.nowhere else {
      let waiting = store.waiting().filter { !$0.isFixture }.count
      if waiting > 0 {
        log("inbox", ["action": "no_address", "waiting": waiting, "reason": ChatCockpit.noAddress])
      }
      return report
    }
    // A simulator fixture never reaches Larry, whichever launch finds it.
    for queued in store.waiting() where !queued.isFixture {
      // Read again just before sending: one deleted while an earlier request was out never goes (local review).
      guard var item = store.item(queued.id), item.status == .waiting else { continue }
      // A board's picture goes to the thread the one before it may have just started.
      if item.thread == nil, let board = item.whiteboard?.board { item.thread = threads.thread(board: board) }
      var fields: [String: Any] = ["item": item.id, "kind": item.kind.rawValue, "new_thread": item.thread == nil]
      if let thread = item.thread { fields["thread"] = thread }
      if item.kind == .link { fields["link_in_message"] = ChatSend.carriesLink(item) }
      guard let outcome = await send(item, now: now, fields: &fields) else { continue }
      record(item, outcome, now: now, fields: &fields, report: &report, log: log)
      if case .retry = outcome, fields["status"] as? Int != 408 { break }
    }
    return report
  }

  private func send(_ item: InboxItem, now: () -> Date, fields: inout [String: Any]) async -> ChatSend.Outcome? {
    var attachment: String?
    var took = InboxPostTook()
    if item.kind == .file {
      // Story 1772: never read whole; its size from the disk, its bytes streamed from there.
      guard let url = store.fileURL(of: item), let size = store.imageBytes(of: item), let name = item.fileName else {
        return .refused(status: 0, reason: InboxItem.fileUnreadable)
      }
      // Story 2037: on the phone but holding nothing; the Cockpit would refuse it, and so would every Send again.
      guard size > 0 else { return .refused(status: 0, reason: InboxItem.fileEmpty) }
      // The type, never the name: the log holds no content.
      fields["bytes"] = size
      fields["file_type"] = ChatFile.type(of: name)
      guard
        let answer = await upload(
          { try ChatSend.uploadRequest(fileNamed: name, cockpit: cockpit).keyed(item.uploadKey) },
          body: .file(url), itemID: item.id, fields: &fields)
      else { return nil }
      switch answer {
      case .ref(let ref): attachment = ref
      case .refused(let status, let reason): return .refused(status: status, reason: reason)
      case .retry(let reason): return .retry(reason: "file upload: \(reason)")
      }
    }
    if item.kind == .image {
      guard let raw = store.image(of: item), let ready = readyImage(raw) else {
        return .refused(status: 0, reason: InboxItem.imageUnreadable)
      }
      fields["bytes"] = ready.count
      let uploading = ContinuousClock.now
      guard
        let answer = await upload(
          { try ChatSend.uploadRequest(image: ready, cockpit: cockpit).keyed(item.uploadKey) },
          body: .bytes(ready), itemID: item.id, fields: &fields)
      else { return nil }
      took.upload = uploading.duration(to: .now)
      switch answer {
      case .ref(let ref): attachment = ref
      case .refused(let status, let reason): return .refused(status: status, reason: reason)
      case .retry(let reason): return .retry(reason: "image upload: \(reason)")
      }
      // Story 424: a board's strokes go before its picture, under the picture's id. Whatever the Cockpit says to
      // them, the picture still goes: it is the fallback, and the log line says what became of the strokes.
      if let whiteboard = item.whiteboard, let raw = store.strokes(of: item) {
        let strokesStarted = ContinuousClock.now
        fields.merge(WhiteboardStrokes.logFields(await sendStrokes(raw, picture: whiteboard))) { $1 }
        took.strokes = strokesStarted.duration(to: .now)
      }
    }
    // Deleted while its picture or file went up: the message never goes.
    guard store.item(item.id) != nil else { return nil }
    do {
      // Story 1112 (bead context-grabber-tadl): a board's picture says its own send among its events, this try's.
      let request = try ChatSend.messageRequest(
        item.sending(took, at: Int64(now().timeIntervalSince1970 * 1000)), attachment: attachment, cockpit: cockpit)
      let (data, response) = try await transport(request)
      let status = (response as? HTTPURLResponse)?.statusCode
      fields["status"] = status
      return ChatSend.outcome(status: status, body: data)
    } catch {
      fields["status"] = nil
      if CockpitReach.isAway(error) { fields["unreachable"] = true }
      return ChatSend.outcome(status: nil, body: nil, error: error.localizedDescription)
    }
  }

  private func upload(
    _ request: () throws -> URLRequest, body: UploadBody, itemID: String, fields: inout [String: Any]
  ) async -> ChatSend.Upload? {
    let result: Result<(Data, URLResponse), Error>
    do {
      result = .success(try await sendUpload(try request(), body))
    } catch {
      result = .failure(error)
    }
    guard let current = store.item(itemID), current.status == .waiting else { return nil }
    if case .file(let url) = body, store.fileURL(of: current) != url {
      return .refused(status: 0, reason: InboxItem.fileUnreadable)
    }
    switch result {
    case .success(let (data, response)):
      let http = response as? HTTPURLResponse
      let status = http?.statusCode
      fields["status"] = status
      // Story 2034: the Cockpit's first answer to this upload, given again; the log says so, never the key.
      if http?.value(forHTTPHeaderField: ChatSend.replayHeader)?.lowercased() == "true" { fields["replay"] = true }
      return ChatSend.upload(status: status, body: data)
    case .failure(let error):
      if CockpitReach.isAway(error) { fields["unreachable"] = true }
      return ChatSend.upload(status: nil, body: nil, error: error.localizedDescription)
    }
  }

  private func sendStrokes(_ raw: Data, picture: WhiteboardPicture) async -> WhiteboardStrokes.Answer {
    guard let (strokes, folds) = WhiteboardStrokes.file(raw) else {
      return .away(reason: "the strokes file could not be read")
    }
    do {
      let request = try WhiteboardStrokes.request(picture: picture, strokes: strokes, folds: folds, cockpit: cockpit)
      let (data, response) = try await transport(request)
      return WhiteboardStrokes.answer(status: (response as? HTTPURLResponse)?.statusCode, body: data)
    } catch {
      return WhiteboardStrokes.answer(status: nil, body: nil, error: error.localizedDescription)
    }
  }

  private func record(
    _ item: InboxItem, _ outcome: ChatSend.Outcome, now: () -> Date, fields: inout [String: Any],
    report: inout Report, log: (String, [String: Any]) -> Void
  ) {
    do {
      switch outcome {
      case .sent(let thread, let duplicate):
        let sentAt = Int64(now().timeIntervalSince1970 * 1000)
        guard try store.markSent(item.id, at: sentAt, thread: thread) else { return }
        fields.merge(["action": "sent", "duplicate": duplicate, "thread": thread]) { $1 }
        report.sent.append(item.id)
        if let board = item.whiteboard?.board {
          if threads.thread(board: board) != thread { report.boardThreads.append(board) }
          threads.set(thread, board: board)
        }
        // #794: a link that started this chat; the share card recommends the chat when the link is shared again.
        if item.kind == .link, item.thread == nil, let url = item.url {
          do {
            fields["link_start"] = try store.recordLinkStart(url: url, thread: thread, at: sentAt)
          } catch {
            fields["link_start_error"] = "\(error)"
          }
        }
      case .refused(let status, let reason):
        guard try store.markRefused(item.id, reason: reason) else { return }
        fields.merge(["action": "refused", "status": status, "reason": reason]) { $1 }
        report.refused.append(item.id)
        if status == 404, let board = item.whiteboard?.board, let thread = item.thread,
          threads.forget(thread, board: board)
        {
          fields["thread_forgotten"] = true
          report.boardThreads.append(board)
        }
      case .retry(let reason):
        guard store.item(item.id) != nil else { return }
        fields.merge(["action": "failed", "reason": reason]) { $1 }
        report.retry = reason
        report.unreachable = fields["unreachable"] as? Bool == true
      }
    } catch {
      fields.merge(["action": "failed", "reason": "could not record the answer: \(error)"]) { $1 }
    }
    log("chat", fields)
  }
}

#if canImport(Darwin)
  extension InboxSender {
    /// The app's upload (stories 1772, 1773): a file streamed from disk, so its size never sits in memory, and a
    /// redirect answered as itself, never followed.
    public static let urlSessionUpload: Upload = { request, body in
      var request = request
      request.httpBody = nil
      switch body {
      case .bytes(let data):
        return try await URLSession.shared.upload(for: request, from: data, delegate: CockpitRedirectRefusal())
      case .file(let url):
        // URLSession sends an empty body for a file that isn't there, rather than failing.
        guard FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileReadNoSuchFile) }
        return try await URLSession.shared.upload(for: request, fromFile: url, delegate: CockpitRedirectRefusal())
      }
    }
  }
#endif
