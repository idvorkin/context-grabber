@MainActor
public final class CockpitBoardSession {
  public enum KeepError: Error {
    case createFailed(Int)
    case savesWaiting
    case replacementWriteFailed(Error)
    /// The source's copy couldn't be written: before the Cockpit was asked (nothing made), or with its ink cleared.
    case sourceWriteFailed(Error)
  }

  public private(set) var cache: BoardStoreCache?
  private var syncing = false
  private var again = false
  private var passWaiter: CheckedContinuation<Void, Never>?
  /// *Keep my ink* is underway: the one owner of the rule that only one runs and that both recovery buttons wait for it
  /// (bead 70y5). `keepingChanged` hears each change, so a view can show it.
  public private(set) var keeping = false {
    didSet { if keeping != oldValue { keepingChanged?(keeping) } }
  }
  public var keepingChanged: ((Bool) -> Void)?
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

  /// *Keep my ink as a new board*. The new board's id is kept on the source copy, written before the Cockpit is asked,
  /// so a retry after any stop finishes that board instead of making another (beads qbv7, hzgg); `newID` is used only
  /// when no handoff is underway. The new board's copy is written before the source's ink is cleared, and the source's
  /// cleared copy before the session takes the new board: a failed write leaves the source as it was. Gives the
  /// cleared source, already written.
  public func keepInk(
    newID: String, device: String, syncSource: @MainActor () async -> Void,
    save: (BoardStoreCache) throws -> Void, load: (String) -> BoardStoreCache?,
    createBoard: @MainActor (BoardStoreJSON) async throws -> Int
  ) async throws -> BoardStoreCache? {
    guard !keeping, let board = cache?.boardID else { return nil }
    let id = cache?.keptInto ?? newID
    guard var create = cache?.keptInkBoard(newID: id) else { return nil }
    keeping = true
    defer { keeping = false }

    if cache?.keptInto == nil { edit { $0.keptInto = id } }
    if let cache {
      do { try save(cache) } catch { throw KeepError.sourceWriteFailed(error) }
    }
    if cache?.queue.isEmpty == false {
      if !syncing { await syncSource() }
      guard try await settledSource(board: board) != nil else { return nil }
    }
    create["device"] = .string(device)
    let status = try await createBoard(create)
    guard status == 200 else { throw KeepError.createFailed(status) }
    guard var source = try await settledSource(board: board) else { return nil }

    var replacement =
      load(id) ?? CockpitBoardEdit.emptyBoard(id: id, name: create["name"]?.string ?? "Board (kept ink)")
    for ops in CockpitBoardMirror.saves(replacement.missing(source.takeSetAside())) {
      replacement.enqueue(ops)
    }
    do { try save(replacement) } catch { throw KeepError.replacementWriteFailed(error) }
    do { try save(source) } catch { throw KeepError.sourceWriteFailed(error) }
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
