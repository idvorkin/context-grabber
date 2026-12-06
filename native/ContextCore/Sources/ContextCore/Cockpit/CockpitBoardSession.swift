@MainActor
public final class CockpitBoardSession {
  public enum KeepError: Error {
    case createFailed(Int)
    case savesWaiting
    case replacementWriteFailed(Error)
  }

  public private(set) var cache: BoardStoreCache?
  private var syncing = false
  private var again = false
  private var passWaiter: CheckedContinuation<Void, Never>?
  private var keeping = false
  private var madeDuringPass: [(inout BoardStoreCache) -> Void] = []

  public init() {}

  public func open(_ cache: BoardStoreCache) {
    self.cache = cache
  }

  public func enqueue(_ ops: [BoardStoreJSON]) {
    edit { $0.enqueue(ops) }
  }

  public func discardSetAside() -> Bool {
    guard !keeping, let gone = cache?.setAside, !gone.isEmpty else { return false }
    edit { $0.forgetSetAside(gone) }
    return true
  }

  public func sync(
    _ pass: CockpitBoardSync, save: (BoardStoreCache) throws -> Void,
    finished: (CockpitBoardSync.Report, _ replayed: Bool) -> Void
  ) async {
    guard !syncing else {
      again = true
      return
    }
    syncing = true
    defer {
      syncing = false
      let waiter = passWaiter
      passWaiter = nil
      waiter?.resume()
    }
    repeat {
      again = false
      guard var copy = cache else { return }
      let report = await pass.run(&copy, save: save)
      let made = madeDuringPass
      madeDuringPass = []
      guard cache?.boardID == copy.boardID else { return }
      for change in made { change(&copy) }
      cache = copy
      finished(report, !made.isEmpty)
    } while again
  }

  public func keepInk(
    newID: String, device: String, syncSource: @MainActor () async -> Void,
    saveReplacement: (BoardStoreCache) throws -> Void,
    createBoard: @MainActor (BoardStoreJSON) async throws -> Int
  ) async throws -> BoardStoreCache? {
    guard !keeping, let board = cache?.boardID, var create = cache?.keptInkBoard(newID: newID) else { return nil }
    keeping = true
    defer { keeping = false }

    if cache?.queue.isEmpty == false {
      if !syncing { await syncSource() }
      guard try await settledSource(board: board) != nil else { return nil }
    }
    create["device"] = .string(device)
    let status = try await createBoard(create)
    guard status == 200 else { throw KeepError.createFailed(status) }
    guard var source = try await settledSource(board: board) else { return nil }

    var replacement = CockpitBoardEdit.emptyBoard(id: newID, name: create["name"]?.string ?? "Board (kept ink)")
    for save in CockpitBoardMirror.saves(source.takeSetAside()) {
      replacement.enqueue(save)
    }
    do {
      try saveReplacement(replacement)
    } catch {
      throw KeepError.replacementWriteFailed(error)
    }
    cache = replacement
    return source
  }

  private func settledSource(board: String) async throws -> BoardStoreCache? {
    while syncing { await withCheckedContinuation { passWaiter = $0 } }
    guard let cache, cache.boardID == board else { return nil }
    guard cache.queue.isEmpty else { throw KeepError.savesWaiting }
    return cache
  }

  private func edit(_ change: @escaping (inout BoardStoreCache) -> Void) {
    guard var cache else { return }
    change(&cache)
    self.cache = cache
    if syncing { madeDuringPass.append(change) }
  }
}
