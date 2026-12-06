//  Story 1924 (bead context-grabber-qnpz): XCTest's wait for the app's animations to finish, skipped for the launches
//  that have UIKit's animations off (story 754). Liquid Glass keeps layer animations running that never end
//  (`_UILiquidLensView`, `UISDFElementView`, duration infinite, in quiet runs too), and on a busy Mac XCTest's
//  "animations idle" notice sometimes never comes: each such step waits 60 s and logs "App animations complete
//  notification not received". XCTest still waits for the app's event loop to idle; only the wait for animations goes.
//  A test that checks where an animation ends waits for that element itself, never on idle. Only Grabber's own
//  processes skip it (bead context-grabber-fg4h): the home screen, Safari and the rest keep the wait, since their
//  animations end, and a step there (the widget gallery's search field) needs them done.
//
//  ponytail: private XCTest API. XCUIApplicationProcess answers `_supportsAnimationsIdleNotifications`, and XCTest waits
//  for the animations-idle notice only when it says YES. If an Xcode update removes it, the install logs that it found
//  nothing and XCTest waits as before, so an upgrade that breaks this shows as that line, not as a new stall.

import ObjectiveC
import XCTest

enum AnimationIdleWait {
  /// Whether the app launched next skips the wait: `XCUIApplication.forTests()` sets it, off for an animated launch.
  nonisolated(unsafe) static var skip = false
  private nonisolated(unsafe) static var installed: Bool?
  /// The processes XCTest has asked about: the first answer for each is logged, so a run shows the skip is in use and
  /// where.
  private nonisolated(unsafe) static var asked: Set<String> = []
  /// Grabber's processes, the app and the Board Lab: theirs are the never-ending animations.
  private static let ownPrefix = "com.idvorkin.grabbernative"
  /// Bead context-grabber-azis: the home screen skips it too while this is set, around its edit menu only.
  private nonisolated(unsafe) static var springboardSkip = false
  private static let springboard = "com.apple.springboard"

  /// Bead context-grabber-azis: the home screen's long press and its *Edit Home Screen* waited 60 s each for an
  /// animations-idle notice that never came (2 of 6 gallery runs), and the two alone spent a test's 2-minute allowance.
  /// `steps` run with the home screen skipping that wait; the wait is back once they end, so the gallery's sheet, its
  /// search field and the typing wait for their animations (the fg4h failure). A step after `steps` waits for its own
  /// element (exists and hittable) rather than on idle.
  static func skippingSpringboard(in test: XCTestCase, _ steps: () -> Void) {
    guard installed == true else {
      steps()
      return
    }
    test.addTeardownBlock { restoreSpringboardWait() }
    skippingSpringboardNow(steps)
  }

  /// Bead context-grabber-y5sv: the same skip from inside a teardown block, where XCTest refuses another teardown
  /// block; `steps` restore the wait when they end, as above.
  static func skippingSpringboardInTeardown(_ steps: () -> Void) {
    guard installed == true else {
      steps()
      return
    }
    skippingSpringboardNow(steps)
  }

  private static func skippingSpringboardNow(_ steps: () -> Void) {
    springboardSkip = true
    defer { restoreSpringboardWait() }
    print("story 1924: springboard skips the wait for the home screen's edit menu")
    steps()
  }

  static func restoreSpringboardWait() {
    guard springboardSkip else { return }
    springboardSkip = false
    print("story 1924: springboard waits for animations again")
  }

  private static let className = "XCUIApplicationProcess"
  private static let selectorName = "_supportsAnimationsIdleNotifications"
  private static let bundleSelector = NSSelectorFromString("bundleID")

  /// Once per test run: `XCUIApplicationProcess._supportsAnimationsIdleNotifications` answers NO while `skip` is on.
  static func install() {
    guard installed == nil else { return }
    installed = false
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
    guard class_getInstanceMethod(cls, bundleSelector) != nil else {
      print("story 1924: \(className).bundleID not found; XCTest waits for animations as before")
      return
    }
    typealias Getter = @convention(c) (AnyObject, Selector) -> Bool
    let original = unsafeBitCast(method_getImplementation(method), to: Getter.self)
    let replacement: @convention(block) (AnyObject) -> Bool = { process in
      guard let object = process as? NSObject, object.responds(to: bundleSelector),
        let bundle = object.perform(bundleSelector)?.takeUnretainedValue() as? String
      else { return original(process, selector) }
      let skips = (skip && bundle.hasPrefix(ownPrefix)) || (springboardSkip && bundle == springboard)
      if !asked.contains(bundle) {
        asked.insert(bundle)
        let answer = skips ? "NO (no wait for animations)" : "as XCTest would"
        print("story 1924: XCTest asked \(selectorName) for \(bundle); answering \(answer)")
      }
      return skips ? false : original(process, selector)
    }
    method_setImplementation(method, imp_implementationWithBlock(replacement))
    installed = true
    print("story 1924: swizzled \(className).\(selectorName): Grabber's launches without animations skip the wait")
  }
}
