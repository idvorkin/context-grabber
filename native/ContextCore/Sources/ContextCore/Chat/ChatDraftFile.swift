//  Stories 1797, 2021, 2022 (bead context-grabber-0gon): the file `ChatDrafts` is kept in. A file that can't be read is
//  never written over.

import Foundation

public struct ChatDraftFile: Sendable {
  public enum Read {
    case read
    /// Not what this app writes: moved to a file of its own beside it, and the drafts start empty.
    case setAside(Error)
    /// Not readable now: nothing is written until a later read works.
    case failed(Error)
  }

  let url: URL
  public private(set) var isRead = false

  public init(url: URL) { self.url = url }

  /// The kept words, with those written since an earlier read failed after them.
  public mutating func read(into drafts: inout ChatDrafts) -> Read {
    let data: Data
    do {
      data = try Data(contentsOf: url)
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      isRead = true
      return .read
    } catch {
      return .failed(error)
    }
    do {
      drafts.merge(after: try JSONDecoder().decode(ChatDrafts.self, from: data))
      isRead = true
      return .read
    } catch let undecodable {
      do {
        try setAside()
        isRead = true
        return .setAside(undecodable)
      } catch {
        return .failed(error)
      }
    }
  }

  public func write(_ drafts: ChatDrafts) throws {
    guard isRead else { return }
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    var options: Data.WritingOptions = [.atomic]
    #if canImport(Darwin)
      options.insert(.completeFileProtectionUntilFirstUserAuthentication)
    #endif
    try JSONEncoder().encode(drafts).write(to: url, options: options)
    try Self.leaveOutOfBackups(url)
  }

  private func setAside() throws {
    try Self.leaveOutOfBackups(url)
    let base = url.deletingPathExtension().lastPathComponent + "-unreadable"
    let folder = url.deletingLastPathComponent()
    var aside = folder.appendingPathComponent("\(base).json")
    var number = 2
    while FileManager.default.fileExists(atPath: aside.path) {
      aside = folder.appendingPathComponent("\(base)-\(number).json")
      number += 1
    }
    try FileManager.default.moveItem(at: url, to: aside)
  }

  private static func leaveOutOfBackups(_ url: URL) throws {
    #if canImport(Darwin)
      var url = url
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try url.setResourceValues(values)
    #endif
  }
}
