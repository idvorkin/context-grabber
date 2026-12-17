//  Adding one of Grabber's widgets through SpringBoard's own gallery, for the widget UI tests (LarryWidgetUITests,
//  LarryTodayWidgetUITests).

import XCTest

extension XCTestCase {
  /// Long press, Edit, Add Widget, search, swipe to the size, Add Widget. The gallery: usage small, usage medium,
  /// Today's hand, Larry medium, Larry large, then Larry today small, medium, large and
  /// full screen on iPhone (extra large on iPad).
  func addGrabberWidget(swipes: Int, springboard: XCUIApplication, shot: (String) -> Void) {
    let hittable = NSPredicate(format: "hittable == true")
    // On a home screen that already holds a widget there, the press opens that widget's menu: its Edit Home Screen.
    let rearrange = springboard.buttons["com.apple.springboardhome.application-shortcut-item.rearrange-icons"]
    let editMenuTimeout: TimeInterval = 5
    var editMenuTimedOut = false
    let edit = springboard.buttons["Edit"]
    var editTimedOut = false
    AnimationIdleWait.skippingSpringboard(in: self) {
      springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).press(forDuration: 1.5)
      if rearrange.appears(within: 2) {
        guard pollUntil(hittable, rearrange, timeout: editMenuTimeout) else {
          editMenuTimedOut = true
          return
        }
        rearrange.tap()
      }
      // Bead context-grabber-zecx: the home screen's Edit tap waited 919 s for the same animations-idle notice, one
      // step after azis's two; it skips that wait too and waits for the button itself.
      guard edit.appears(within: 5) else { return }
      guard pollUntil(hittable, edit, timeout: 5) else {
        editTimedOut = true
        return
      }
      edit.tap()
    }
    if editMenuTimedOut {
      failWaitUntil(hittable, rearrange, timeout: editMenuTimeout, diagnosticApp: springboard)
      return
    }
    if editTimedOut {
      failWaitUntil(hittable, edit, timeout: 5, diagnosticApp: springboard)
      return
    }
    let addWidget = springboard.buttons["Add Widget"]
    XCTAssertTrue(addWidget.appears(within: 5), springboard.debugDescription)
    addWidget.tap()
    let search = springboard.searchFields.firstMatch
    XCTAssertTrue(search.appears(within: 5), springboard.debugDescription)
    search.tap()
    search.typeText("Grabber")
    let result = springboard.cells.containing(.staticText, identifier: "Grabber Native").firstMatch
    XCTAssertTrue(result.appears(within: 5), springboard.debugDescription)
    result.tap()
    let add = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
    XCTAssertTrue(add.appears(within: 5), springboard.debugDescription)
    for _ in 0..<swipes {
      springboard.swipeLeft()
      sleep(1)
    }
    shot("larry-gallery-\(swipes)")
    add.tap()
    sleep(2)
    let done = springboard.buttons["Done"]
    if done.appears(within: 3) { done.tap() }
    sleep(2)
  }
}
