import XCTest

@testable import ContextCore

/// Stories 1797, 2021, 2022 (bead context-grabber-0gon): the kept words' file on disk.
final class ChatDraftFileTests: XCTestCase {
  private var folder = URL(fileURLWithPath: "/")
  private var url: URL { folder.appendingPathComponent("chat-drafts.json") }
  private var aside: URL { folder.appendingPathComponent("chat-drafts-unreadable.json") }

  override func setUpWithError() throws {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws { try FileManager.default.removeItem(at: folder) }

  private func words(_ text: String) -> ChatDrafts {
    var drafts = ChatDrafts()
    drafts.set(text, at: .thread("a"))
    return drafts
  }

  private func keptText() -> String {
    var file = ChatDraftFile(url: url)
    var drafts = ChatDrafts()
    guard case .read = file.read(into: &drafts) else { return "not read" }
    return drafts.text(at: .thread("a"))
  }

  #if canImport(Darwin)
    private func inBackups(_ url: URL) throws -> Bool {
      try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup != true
    }
  #endif

  func testWordsComeBackAndStayOutOfBackups() throws {
    var file = ChatDraftFile(url: url)
    var drafts = ChatDrafts()
    guard case .read = file.read(into: &drafts) else { return XCTFail("no file yet is no problem") }
    try file.write(words("kept"))
    XCTAssertEqual(keptText(), "kept")
    #if canImport(Darwin)
      XCTAssertFalse(try inBackups(url))
    #endif
  }

  func testADamagedFileIsSetAsideNeverWrittenOver() throws {
    for text in ["damaged", "damaged again"] {
      try Data(text.utf8).write(to: url)
      var file = ChatDraftFile(url: url)
      var drafts = ChatDrafts()
      guard case .setAside = file.read(into: &drafts) else { return XCTFail("a damaged file is set aside") }
      XCTAssertEqual(drafts, ChatDrafts())
      try file.write(words("new"))
      XCTAssertEqual(keptText(), "new")
    }
    XCTAssertEqual(try String(contentsOf: aside, encoding: .utf8), "damaged")
    let second = folder.appendingPathComponent("chat-drafts-unreadable-2.json")
    XCTAssertEqual(try String(contentsOf: second, encoding: .utf8), "damaged again")
    #if canImport(Darwin)
      XCTAssertFalse(try inBackups(aside))
      XCTAssertFalse(try inBackups(second))
    #endif
  }

  func testNothingIsWrittenUntilAReadWorks() throws {
    // A folder where the file should be: there, and not readable as a file.
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    var file = ChatDraftFile(url: url)
    var drafts = ChatDrafts()
    guard case .failed = file.read(into: &drafts) else { return XCTFail("it can't be read") }
    try FileManager.default.removeItem(at: url)
    var before = ChatDraftFile(url: url)
    var none = ChatDrafts()
    _ = before.read(into: &none)
    try before.write(words("kept"))

    drafts = words("typed since")
    try file.write(drafts)
    XCTAssertEqual(keptText(), "kept")
    guard case .read = file.read(into: &drafts) else { return XCTFail("it can be read now") }
    XCTAssertEqual(drafts.text(at: .thread("a")), "kept\ntyped since")
    try file.write(drafts)
    XCTAssertEqual(keptText(), "kept\ntyped since")
  }
}
