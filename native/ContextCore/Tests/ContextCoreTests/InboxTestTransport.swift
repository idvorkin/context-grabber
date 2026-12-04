import Foundation

@testable import ContextCore

extension InboxSender {
  init(
    store: InboxStore, cockpit: String, threads: WhiteboardThreads = WhiteboardThreads(),
    readyImage: @escaping ReadyImage = { InboxSend.sendable($0) }, transport: @escaping Transport
  ) {
    self.init(
      store: store, cockpit: cockpit, threads: threads, readyImage: readyImage,
      upload: captureUpload(with: transport), transport: transport)
  }
}

extension InboxOutbox {
  convenience init(
    store: InboxStore?, cockpit: String, now: @escaping () -> Double, schedule: @escaping Schedule,
    log: @escaping Log, transport: @escaping InboxSender.Transport
  ) {
    self.init(
      store: store, cockpit: cockpit, now: now, schedule: schedule, log: log,
      upload: captureUpload(with: transport), transport: transport)
  }
}

private func captureUpload(with transport: @escaping InboxSender.Transport) -> InboxSender.Upload {
  { request, body in
    var request = request
    switch body {
    case .bytes(let data): request.httpBody = data
    case .file(let url): request.httpBody = try Data(contentsOf: url)
    }
    return try await transport(request)
  }
}
