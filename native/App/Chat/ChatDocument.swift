//  A document or a download in a thread, opened in Quick Look.

import BugKit
import ContextCore
import QuickLook
import SwiftUI

/// Documents and opaque downloads share Quick Look and a copyable fetch error (#633, #1605).
struct ChatDocument: View {
  let url: URL
  let ref: String
  let name: String
  let localName: String
  let ext: String
  let label: String
  let message: String
  let logger: BugLogger
  @State private var loading = false
  @State private var preview: URL?
  @State private var problem: BugProblem?

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Button(action: open) {
        HStack(spacing: 10) {
          Image(systemName: Self.symbol(ext)).font(.title2).foregroundStyle(.secondary)
          VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.callout).lineLimit(2).multilineTextAlignment(.leading)
            Text(label).font(.caption).foregroundStyle(.secondary)
          }
          if loading { ProgressView() }
        }
        .padding(10)
        .frame(maxWidth: 260, alignment: .leading)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.separator)))
      }
      .buttonStyle(.plain)
      .disabled(loading)
      .accessibilityLabel("\(name), \(label)")
      .accessibilityIdentifier("chat-file")
      if let problem { BugProblemView(problem: problem, logger: logger) }
    }
    .quickLookPreview($preview)
  }

  /// A document's own symbol; a download (story 1762) a plain file.
  static func symbol(_ ext: String) -> String {
    switch ext {
    case "pdf": return "doc.richtext"
    case "txt", "docx", "xlsx", "pptx": return "doc.text"
    default: return "doc"
    }
  }

  private func open() {
    loading = true
    problem = nil
    Task {
      var status: Int?
      var data = Data()
      var failure: String?
      do {
        let (body, response) = try await CockpitHTTP.data(from: url)
        status = (response as? HTTPURLResponse)?.statusCode
        data = body
      } catch {
        failure = error.localizedDescription
      }
      var reason = ChatWire.documentProblem(name: name, status: status, bytes: data.count, error: failure)
      var local: URL?
      if reason == nil {
        // Keep distinct attachments with the same display name from replacing one another.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("chat-files", isDirectory: true)
          .appendingPathComponent(ref, isDirectory: true)
        let file = folder.appendingPathComponent(localName)
        do {
          try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
          try data.write(to: file, options: .atomic)
          local = file
        } catch {
          reason = "\(name) could not be kept on this device to open: \(error.localizedDescription)"
        }
      }
      loading = false
      var fields: [String: JSONValue] = [
        "action": "open_chat_file", "message": .string(message), "file_type": .string(ext),
        "bytes": .int(data.count), "ok": .bool(local != nil),
      ]
      if let status { fields["status"] = .int(status) }
      logger("ui", fields)
      if let local {
        preview = local
      } else {
        problem = .grabber(
          reason ?? "\(name) could not be opened.", context: "ChatThreadView.file",
          extra: [
            "url": .string(url.absoluteString), "message": .string(message),
            "status": .string(status.map(String.init) ?? "none"),
          ])
      }
    }
  }
}
