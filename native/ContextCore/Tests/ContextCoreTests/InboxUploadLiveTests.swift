// Mac only: it starts the stand-in server with Process, which iOS doesn't have, and the Linux rung cross-builds these
// tests for iOS and the simulator too.
#if os(macOS)
  import Darwin
  import Foundation
  import XCTest

  @testable import ContextCore

  #if canImport(FoundationNetworking)
    import FoundationNetworking
  #endif

  final class InboxUploadLiveTests: XCTestCase {
    func testFileAndWhiteboardPictureUploadsStopAtTheRedirect() async throws {
      let server = try UploadServer()
      let redirectingCockpit = server.base.appendingPathComponent("redirect").absoluteString
      let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: file) }
      let bytes = Data("private file".utf8)
      try bytes.write(to: file)
      let request = try UploadServer.bounded(ChatSend.uploadRequest(fileNamed: "a.bin", cockpit: redirectingCockpit))
      let (_, fileResponse) = try await InboxSender.urlSessionUpload(request, .file(file))
      let fileHTTP = try XCTUnwrap(fileResponse as? HTTPURLResponse)
      XCTAssertEqual(fileHTTP.statusCode, 307)
      XCTAssertEqual(
        fileHTTP.value(forHTTPHeaderField: "Location"), server.base.appendingPathComponent("landed").absoluteString)
      // context-grabber-dpzj: the whiteboard's hand-off as the board's model sends it, through the app's upload.
      let picture = TestImages.png
      let handOff = try await BoardHandOffSend.deliver(
        picture, cockpit: redirectingCockpit,
        upload: { try await UploadServer.boundedUpload($0, $1) },
        message: { _ in
          XCTFail("no message follows an upload pointed elsewhere")
          throw URLError(.cancelled)
        })
      XCTAssertEqual(handOff.status, 307)
      XCTAssertTrue(handOff.atUpload)
      guard case .retry(let reason) = handOff.outcome else { return XCTFail("\(handOff.outcome)") }
      XCTAssertTrue(reason.contains("pointed the upload elsewhere"), reason)
      let posts = try await server.posts()
      XCTAssertEqual(posts.map(\.path), ["/redirect/attachments", "/redirect/attachments"])
      XCTAssertEqual(posts.map(\.bytes), [bytes.count, picture.count])
    }

    func testAMissingFileThrowsBeforeAnythingIsSent() async throws {
      let server = try UploadServer()
      let request = try UploadServer.bounded(
        ChatSend.uploadRequest(fileNamed: "gone.bin", cockpit: server.base.absoluteString))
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
        store: store, cockpit: server.base.absoluteString,
        upload: { try await InboxSender.urlSessionUpload(UploadServer.bounded($0), $1) },
        transport: { try await URLSession.shared.data(for: UploadServer.bounded($0)) })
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

    /// No request to the fixture may wait longer than this, so a stuck fixture fails a test instead of the suite.
    static let requestTimeout: TimeInterval = 10

    static func bounded(_ request: URLRequest) -> URLRequest {
      var request = request
      request.timeoutInterval = requestTimeout
      return request
    }

    /// The app's upload, under the tests' short timeout.
    static func boundedUpload(_ request: URLRequest, _ body: InboxSender.UploadBody) async throws -> (Data, URLResponse)
    {
      try await InboxSender.urlSessionUpload(bounded(request), body)
    }

    let base: URL
    private let process: Process

    init() throws {
      let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Fixtures/inbox-upload-server.py")
      let process = Process()
      let output = Pipe()
      process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
      process.arguments = ["python3", fixture.path]
      process.standardOutput = output
      // Never the test run's own output: a fixture left alive would hold it open and keep the run from ending.
      process.standardError = FileHandle.nullDevice
      try process.run()
      // The handshake is read off the test's thread with a deadline: a fixture that never answers fails the test.
      let ready = DispatchSemaphore(value: 0)
      let line = LockedLine()
      DispatchQueue.global().async {
        line.value = String(decoding: output.fileHandleForReading.availableData, as: UTF8.self)
        ready.signal()
      }
      guard ready.wait(timeout: .now() + 10) == .success,
        let port = Int(line.value.trimmingCharacters(in: .whitespacesAndNewlines)),
        let base = URL(string: "http://127.0.0.1:\(port)")
      else {
        Self.stop(process)
        throw FixtureError(description: "the upload fixture (python3) did not publish its port within 10 s")
      }
      self.process = process
      self.base = base
    }

    deinit { Self.stop(process) }

    private static func stop(_ process: Process) {
      guard process.isRunning else { return }
      process.terminate()
      // Never `waitUntilExit()`: from a deinit on a concurrency thread it spins a run loop that never hears the exit,
      // and the suite hung there. Poll with a deadline, then kill.
      let deadline = Date().addingTimeInterval(5)
      while process.isRunning, Date() < deadline { usleep(10_000) }
      if process.isRunning { kill(process.processIdentifier, SIGKILL) }
    }

    func posts() async throws -> [Post] {
      let observed = Self.bounded(URLRequest(url: base.appendingPathComponent("observed")))
      let (data, _) = try await URLSession.shared.data(for: observed)
      return try JSONDecoder().decode([Post].self, from: data)
    }
  }

  private struct FixtureError: Error, CustomStringConvertible {
    let description: String
  }

  private final class LockedLine: @unchecked Sendable {
    private let lock = NSLock()
    private var line = ""
    var value: String {
      get { lock.withLock { line } }
      set { lock.withLock { line = newValue } }
    }
  }
#endif
