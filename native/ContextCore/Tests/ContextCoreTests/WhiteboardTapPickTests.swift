import XCTest

@testable import ContextCore

/// Story 1370 (#1386): what a landing finger's tap will pick, in the tap's own order (the paper board's
/// `fingerTapped`, the oracle: stories 1196, 947, 1140, 1197 and 855), and which picks are outlined.
final class WhiteboardTapPickTests: XCTestCase {
  typealias Under = WhiteboardTapPick.Under

  func testNothingUnderTheFingerIsPaperKitsAndNotOutlined() {
    let pick = WhiteboardTapPick.choose(Under())
    XCTAssertEqual(pick, .paperKit)
    XCTAssertFalse(pick.outlined, "PaperKit picks after the lift: the board can't outline it beforehand")
  }

  func testTheMarginAndThePencilPickNothing() {
    XCTAssertEqual(WhiteboardTapPick.choose(Under(inMargin: true, group: true)), .nothing)
    XCTAssertEqual(WhiteboardTapPick.choose(Under(finger: false, group: true)), .nothing)
  }

  func testMarksControlsOrOpenWordsPickNothing() {
    for under in [
      Under(marksShowing: true, group: true), Under(onControl: true, text: true),
      Under(wordsOpen: true, selectionKeeps: true),
    ] {
      XCTAssertEqual(WhiteboardTapPick.choose(under), .nothing, "\(under)")
    }
  }

  func testInsideTheSelectionTheSelectionWinsOverWhatIsUnderIt() {
    XCTAssertEqual(WhiteboardTapPick.choose(Under(selectionKeeps: true, group: true, text: true)), .selection)
  }

  func testAGroupComesBeforeOneThingOfLarrysAndBeforeAText() {
    XCTAssertEqual(WhiteboardTapPick.choose(Under(group: true, theirs: true, text: true)), .group)
    XCTAssertEqual(WhiteboardTapPick.choose(Under(theirs: true, text: true)), .theirs)
    XCTAssertEqual(WhiteboardTapPick.choose(Under(text: true)), .text)
  }

  func testWhatTheBoardPicksIsOutlined() {
    for pick in [WhiteboardTapPick.selection, .group, .theirs, .text] {
      XCTAssertTrue(pick.outlined, "\(pick)")
    }
    XCTAssertFalse(WhiteboardTapPick.nothing.outlined)
  }
}
