import XCTest

@testable import ContextCore

final class ScreenOwnerTests: XCTestCase {
  func testAReplacedScreenLeavingLateLeavesItsReplacementUp() {
    var owner = ScreenOwner()
    owner.appeared("a")
    owner.appeared("b")
    XCTAssertFalse(owner.left("a"))
    XCTAssertTrue(owner.isUp)
    XCTAssertTrue(owner.left("b"))
    XCTAssertFalse(owner.isUp)
  }

  func testLeavingBeforeTheReplacementAppears() {
    var owner = ScreenOwner()
    owner.appeared("a")
    XCTAssertTrue(owner.left("a"))
    XCTAssertFalse(owner.isUp)
    owner.appeared("b")
    XCTAssertTrue(owner.isUp)
    XCTAssertFalse(owner.left("a"))
    XCTAssertTrue(owner.isUp)
  }
}
