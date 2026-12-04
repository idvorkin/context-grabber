#if canImport(Darwin)
  import Darwin
  import Foundation
  import XCTest

  @testable import ContextCore

  final class InboxUploadLiveTests: XCTestCase {
    func testFileAndWhiteboardPictureUploadsStopAtTheRedirect() async throws {
      let server = try UploadServer()
      let redirectingCockpit = server.base.appendingPathComponent("redirect").absoluteString
      let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: file) }
      let bytes = Data("private file".utf8)
      try bytes.write(to: file)
      let request = try ChatSend.uploadRequest(fileNamed: "a.bin", cockpit: redirectingCockpit)
      let (_, fileResponse) = try await InboxSender.urlSessionUpload(request, .file(file))
      let picture = TestImages.png
      let (_, pictureResponse) = try await InboxSender.urlSessionUploadImage(picture, cockpit: redirectingCockpit)
      for response in [fileResponse, pictureResponse] {
        let http = try XCTUnwrap(response as? HTTPURLResponse)
        XCTAssertEqual(http.statusCode, 307)
        XCTAssertEqual(
          http.value(forHTTPHeaderField: "Location"), server.base.appendingPathComponent("landed").absoluteString)
      }
      let posts = try await server.posts()
      XCTAssertEqual(posts.map(\.path), ["/redirect/attachments", "/redirect/attachments"])
      XCTAssertEqual(posts.map(\.bytes), [bytes.count, picture.count])
    }

    func testAMissingFileThrowsBeforeAnythingIsSent() async throws {
      let server = try UploadServer()
      let request = try ChatSend.uploadRequest(fileNamed: "gone.bin", cockpit: server.base.absoluteString)
      let gone = FileManager.default.temporaryDirectory.appendingPathComponent("gone-\(UUID().uuidString).bin")
      do {
        _ = try await InboxSender.urlSessionUpload(request, .file(gone))
        XCTFail("an upload from no file should throw")
      } catch let error as CocoaError {
        XCTAssertEqual(error.code, .fileReadNoSuchFile)
      }
      let posts = try await server.posts()
      XCTAssertTrue(posts.isEmpty)
    }

    func testSendingA100MBFile() async throws {
      let server = try UploadServer()
      let dir = FileManager.default.temporaryDirectory.appendingPathComponent("upload-memory-\(UUID().uuidString)")
      defer { try? FileManager.default.removeItem(at: dir) }
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      let source = dir.appendingPathComponent("big.bin")
      try Data().write(to: source)
      let handle = try FileHandle(forWritingTo: source)
      let chunk = Data(repeating: 7, count: 1 << 20)
      for _ in 0..<100 { try handle.write(contentsOf: chunk) }
      try handle.close()
      let store = InboxStore(directory: dir.appendingPathComponent("Inbox"))
      let item = try store.add(InboxItem(kind: .file, sharedAt: 1, fileName: "big file.bin"), copying: source)

      let sender = InboxSender(
        store: store, cockpit: server.base.absoluteString, upload: InboxSender.urlSessionUpload,
        transport: { try await URLSession.shared.data(for: $0) })
      let baseline = try XCTUnwrap(Self.footprint())
      let sampler = Task.detached {
        var peak: Int?
        while !Task.isCancelled {
          if let sample = Self.footprint() { peak = max(peak ?? sample, sample) }
          try? await Task.sleep(for: .milliseconds(2))
        }
        return peak
      }
      let report = await sender.sendWaiting { _, _ in }
      sampler.cancel()
      let peak = await sampler.value
      let growth = try XCTUnwrap(peak) - baseline
      XCTAssertEqual(report.sent, [item.id])
      XCTAssertLessThan(growth, 32 * (1 << 20), "100 MB upload grew footprint by \(growth / (1 << 20)) MB")

      let posts = try await server.posts()
      XCTAssertEqual(posts.map(\.path), ["/attachments", "/chat"])
      let upload = try XCTUnwrap(posts.first)
      XCTAssertEqual(upload.bytes, 100 * (1 << 20))
      XCTAssertEqual(upload.contentLength, 100 * (1 << 20))
      XCTAssertEqual(upload.name, "big%20file.bin")
      XCTAssertEqual(upload.sha256, "5c48ae9185093e004dd7f59b80c7b0fad977e7a52169d44e535402b390805645")
      XCTAssertEqual(posts.last?.attachments, ["2026-12-03/0123456789abcdef.bin"])
    }

    private static func footprint() -> Int? {
      var info = task_vm_info_data_t()
      var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
      let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
          task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
      }
      return result == KERN_SUCCESS ? Int(info.phys_footprint) : nil
    }
  }

  private final class UploadServer {
    struct Post: Decodable {
      let path: String
      let bytes: Int
      let contentLength: Int
      let name: String?
      let sha256: String
      let attachments: [String]?
    }

    let base: URL
    private let process = Process()

    init() throws {
      let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Fixtures/inbox-upload-server.py")
      let output = Pipe()
      process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
      process.arguments = ["python3", fixture.path]
      process.standardOutput = output
      try process.run()
      let ready = String(decoding: output.fileHandleForReading.availableData, as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
      let port = try XCTUnwrap(Int(ready), "the upload fixture did not publish its port")
      base = try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)"))
    }

    deinit {
      if process.isRunning { process.terminate() }
      process.waitUntilExit()
    }

    func posts() async throws -> [Post] {
      let (data, _) = try await URLSession.shared.data(from: base.appendingPathComponent("observed"))
      return try JSONDecoder().decode([Post].self, from: data)
    }
  }
#endif
