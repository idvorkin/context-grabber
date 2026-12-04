//  Stories 1772, 1773 (context-grabber-vdhu) against a real HTTP server and URLSession: what sending a 100 MB file
//  costs in memory, a redirect not followed, a missing file. Skipped unless GRABBER_UPLOAD_SERVER names a local
//  stand-in for the Cockpit that answers POST /attachments, POST /chat, and 307 to any POST under /redirect/. By hand:
//  GRABBER_UPLOAD_SERVER=http://127.0.0.1:8799 ../../scripts/native/host-lane.sh run swift test --filter InboxUploadLive

#if canImport(Darwin)
  import Darwin
  import Foundation
  import XCTest

  @testable import ContextCore

  final class InboxUploadLiveTests: XCTestCase {
    private func server() throws -> String {
      guard let server = ProcessInfo.processInfo.environment["GRABBER_UPLOAD_SERVER"], !server.isEmpty else {
        throw XCTSkip("GRABBER_UPLOAD_SERVER names no server")
      }
      return server
    }

    func testARedirectedUploadIsAnsweredAsItselfAndNotFollowed() async throws {
      let server = try server()
      let base = try XCTUnwrap(URL(string: server))
      let request = try ChatSend.uploadRequest(
        fileNamed: "a.bin", cockpit: base.appendingPathComponent("redirect").absoluteString)
      let (_, response) = try await InboxSender.urlSessionUpload(request, .bytes(Data("abc".utf8)))
      XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 307)
    }

    func testAMissingFileThrowsBeforeAnythingIsSent() async throws {
      let request = try ChatSend.uploadRequest(fileNamed: "gone.bin", cockpit: try server())
      let gone = FileManager.default.temporaryDirectory.appendingPathComponent("gone-\(UUID().uuidString).bin")
      do {
        _ = try await InboxSender.urlSessionUpload(request, .file(gone))
        XCTFail("an upload from no file should throw")
      } catch {}
    }

    func testSendingA100MBFile() async throws {
      let server = try server()
      let dir = FileManager.default.temporaryDirectory.appendingPathComponent("upload-memory-\(UUID().uuidString)")
      defer { try? FileManager.default.removeItem(at: dir) }
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      let source = dir.appendingPathComponent("big.bin")
      FileManager.default.createFile(atPath: source.path, contents: nil)
      let handle = try FileHandle(forWritingTo: source)
      let chunk = Data(repeating: 7, count: 1 << 20)
      for _ in 0..<100 { handle.write(chunk) }
      try handle.close()
      let store = InboxStore(directory: dir.appendingPathComponent("Inbox"))
      try store.add(InboxItem(kind: .file, sharedAt: 1, fileName: "big.bin"), copying: source)

      let sender = InboxSender(store: store, cockpit: server, upload: InboxSender.urlSessionUpload) {
        try await URLSession.shared.data(for: $0)
      }
      let peak = Peak()
      let before = Peak.footprint()
      let sampler = Task.detached {
        while !Task.isCancelled { peak.see(); try? await Task.sleep(for: .milliseconds(2)) }
      }
      let report = await sender.sendWaiting { _, _ in }
      sampler.cancel()
      XCTAssertEqual(report.sent.count, 1, "the server took the file and the message")
      let grew = (peak.max - before) / (1 << 20)
      let line =
        "UPLOAD-MEMORY: footprint before \(before / (1 << 20)) MB, peak \(peak.max / (1 << 20)) MB, grew \(grew) MB\n"
      FileHandle.standardError.write(Data(line.utf8))
    }
  }

  private final class Peak: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var max: Int = 0

    func see() {
      let now = Self.footprint()
      lock.lock()
      if now > max { max = now }
      lock.unlock()
    }

    static func footprint() -> Int {
      var info = task_vm_info_data_t()
      var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
      let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
          task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
      }
      return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
    }
  }
#endif
