//  Story 1924 (bead context-grabber-qnpz): XCTest's wait for the app's animations to finish, skipped for the launches
//  that have UIKit's animations off (story 754). Liquid Glass keeps layer animations running that never end
//  (`_UILiquidLensView`, `UISDFElementView`, duration infinite, in quiet runs too), and on a busy Mac XCTest's
//  "animations idle" notice sometimes never comes: each such step waits 60 s and logs "App animations complete
//  notification not received". XCTest still waits for the app's event loop to idle; only the wait for animations goes.
//  A test that checks where an animation ends waits for that element itself, never on idle.
//
//  ponytail: private XCTest API. XCUIApplicationProcess answers `_supportsAnimationsIdleNotifications`, and XCTest waits
//  for the animations-idle notice only when it says YES. If an Xcode update removes it, the install logs that it found
//  nothing and XCTest waits as before, so an upgrade that breaks this shows as that line, not as a new stall.

import ObjectiveC
import XCTest

enum AnimationIdleWait {
  /// Whether the app launched next skips the wait: `XCUIApplication.forTests()` sets it, off for an animated launch.
  nonisolated(unsafe) static var skip = false
  private nonisolated(unsafe) static var installed = false
  /// Whether XCTest has asked yet: the first answer is logged, so a run shows the skip is in use.
  private nonisolated(unsafe) static var asked = false

  private static let className = "XCUIApplicationProcess"
  private static let selectorName = "_supportsAnimationsIdleNotifications"

  /// Once per test run: `XCUIApplicationProcess._supportsAnimationsIdleNotifications` answers NO while `skip` is on.
  static func install() {
    guard !installed else { return }
    installed = true
    // The control for a comparison run, or a way back if the skip ever misleads: `TEST_RUNNER_ANIMATION_IDLE_WAIT=keep`.
    if ProcessInfo.processInfo.environment["ANIMATION_IDLE_WAIT"] == "keep" {
      print("story 1924: ANIMATION_IDLE_WAIT=keep; XCTest waits for animations as before")
      return
    }
    let selector = NSSelectorFromString(selectorName)
    guard let cls = NSClassFromString(className), let method = class_getInstanceMethod(cls, selector) else {
      print("story 1924: \(className).\(selectorName) not found; XCTest waits for animations as before")
      return
    }
    typealias Getter = @convention(c) (AnyObject, Selector) -> Bool
    let original = unsafeBitCast(method_getImplementation(method), to: Getter.self)
    let replacement: @convention(block) (AnyObject) -> Bool = { process in
      if !asked {
        asked = true
        let answer = skip ? "NO (no wait for animations)" : "as XCTest would"
        print("story 1924: XCTest asked \(selectorName); answering \(answer)")
      }
      return skip ? false : original(process, selector)
    }
    method_setImplementation(method, imp_implementationWithBlock(replacement))
    print("story 1924: swizzled \(className).\(selectorName): no wait for animations on launches without them")
  }
}
