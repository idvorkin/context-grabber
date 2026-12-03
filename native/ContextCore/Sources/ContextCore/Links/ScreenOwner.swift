import Foundation

/// Which copy of a screen is up. A replaced copy can say it left after its replacement appeared, so a copy leaving
/// clears only what it set itself.
public struct ScreenOwner: Equatable, Sendable {
  private var id: String?

  public init() {}

  public var isUp: Bool { id != nil }

  public mutating func appeared(_ screen: String) { id = screen }

  /// True when it was the one up.
  @discardableResult
  public mutating func left(_ screen: String) -> Bool {
    guard id == screen else { return false }
    id = nil
    return true
  }
}
