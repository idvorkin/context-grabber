import XCTest

@testable import ContextCore

final class WhiteboardTapPickTests: XCTestCase {
  private typealias Pick = WhiteboardTapPick<String, String>

  private func pick(
    onMenu: Bool = false, inMargin: Bool = false, marksShowing: Bool = false, onControl: Bool = false,
    editing: Bool = false, insideSelection: Bool = false, onMark: Bool = false, ink: Pick.InkHit? = nil,
    text: Pick.TextHit? = nil
  ) -> Pick {
    Pick.choose(
      onMenu: onMenu, inMargin: inMargin, marksShowing: marksShowing, controlsShowing: onControl,
      onControl: onControl, editing: editing, insideSelection: insideSelection,
      ink: { ink }, text: { text }, selectText: { $0 }, reachesMark: { onMark })
  }

  func testPlainInkAndBlankPaperLeaveThePickToPaperKit() {
    let result = pick()
    guard case .paperKit = result else { return XCTFail("PaperKit handles plain ink and blank paper") }
    XCTAssertNil(result.outline)
  }

  func testMenuAndMarginTakePriorityOverInkAndEditing() {
    let group = Pick.InkHit(kind: .group, target: "circles", selected: false)
    let menu = pick(onMenu: true, inMargin: true, editing: true, ink: group)
    let margin = pick(inMargin: true, editing: true, ink: group)
    guard case .menu = menu, case .margin = margin else { return XCTFail("The menu and the margin take the tap") }
    XCTAssertNil(menu.outline)
    XCTAssertNil(margin.outline)
  }

  func testTappingOnAControlShowsNoOutlineAndDoesNotOpenWords() {
    let result = pick(onControl: true, insideSelection: true, text: .init(glyphs: "words", selected: true))
    guard case .overlays(false, true, false) = result else { return XCTFail("The control takes the tap") }
    XCTAssertNil(result.outline)
  }

  func testWithWordsOpenATapFinishesEditingEvenOnAControl() {
    let result = pick(onControl: true, editing: true, insideSelection: true)
    guard case .finishText = result else { return XCTFail("The tap closes the editor") }
    XCTAssertNil(result.outline)
  }

  func testAnotherKeptThingInsideTheSelectionLeavesItSelected() {
    for kind in [Pick.InkKind.group, .theirs] {
      let hit = Pick.InkHit(kind: kind, target: "other ink", selected: false)
      let result = pick(insideSelection: true, ink: hit, text: .init(glyphs: "words", selected: false))
      guard case .keepSelection(let landedOn) = result else { return XCTFail("The selection keeps the tap") }
      XCTAssertEqual(landedOn, kind)
      guard case .selection? = result.outline else { return XCTFail("The existing selection gets the outline") }
    }
    let text = pick(insideSelection: true, text: .init(glyphs: "words", selected: false))
    guard case .keepSelection(.text) = text, case .selection? = text.outline else {
      return XCTFail("A different kept text leaves the selection intact")
    }
  }

  func testAGroupOrOneThingOfLarrysWinsOverKeptText() {
    for kind in [Pick.InkKind.group, .theirs] {
      let hit = Pick.InkHit(kind: kind, target: "ink target", selected: false)
      let result = pick(ink: hit, text: .init(glyphs: "words", selected: false))
      guard case .select(let picked) = result, case .ink("ink target")? = result.outline else {
        return XCTFail("The outline surrounds the selected ink")
      }
      XCTAssertEqual(picked.kind, kind)
    }
  }

  func testFirstTapSelectsKeptTextAndSecondTapOpensItWithoutAnOutline() {
    let first = pick(text: .init(glyphs: "words", selected: false))
    guard case .select(let hit) = first, case .ink("words")? = first.outline else {
      return XCTFail("The first tap shows and selects the text")
    }
    XCTAssertEqual(hit.kind, .text)

    let second = pick(insideSelection: true, text: .init(glyphs: "words", selected: true))
    guard case .openText("words") = second else { return XCTFail("The second tap opens the editor") }
    XCTAssertNil(second.outline)
  }

  func testSelectedGroupOrLarryItemRewordsWhenTheTapHitsItsText() {
    for kind in [Pick.InkKind.group, .theirs] {
      let ink = Pick.InkHit(kind: kind, target: "selected ink", selected: true)
      let result = pick(insideSelection: true, ink: ink, text: .init(glyphs: "words", selected: false))
      guard case .openText("words") = result else { return XCTFail("A tap on the words opens the editor") }
      XCTAssertNil(result.outline)

      let offWords = pick(insideSelection: true, ink: ink)
      guard case .select = offWords, case .ink("selected ink")? = offWords.outline else {
        return XCTFail("A tap on the rest of the selected ink still picks it")
      }
    }
  }

  func testWithMarksElsewhereTheSelectionKeepsTheTapUnlessAMarkIsReached() {
    let offMark = pick(marksShowing: true, insideSelection: true)
    guard case .overlays(false, true, true) = offMark, case .selection? = offMark.outline else {
      return XCTFail("The tap keeps and outlines the selection with marks elsewhere")
    }

    let onMark = pick(marksShowing: true, insideSelection: true, onMark: true)
    guard case .overlays(true, false, false) = onMark else { return XCTFail("The mark takes the tap") }
    XCTAssertNil(onMark.outline)
  }
}
