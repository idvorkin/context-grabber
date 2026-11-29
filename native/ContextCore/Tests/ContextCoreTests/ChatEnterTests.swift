import XCTest

@testable import ContextCore

/// Story 749: one Return at the end of a chat message sends it, the trailing new line taken off.
final class ChatEnterTests: XCTestCase {
  /// Feeds each text in turn, as the bar's field would, and returns what the last change asked for and every send.
  private func type(_ steps: [String], from start: String = "") -> (ChatEnter.Send?, [ChatEnter.Send]) {
    var rule = ChatEnter()
    var old = start
    var sends: [ChatEnter.Send] = []
    var last: ChatEnter.Send?
    for text in steps {
      last = rule.change(from: old, to: text)
      if let last { sends.append(last) }
      old = text
    }
    return (last, sends)
  }

  func testOneReturnAtTheEndSendsTheWordsTrimmed() {
    let (send, sends) = type(["see you at noon", "see you at noon\n"])
    XCTAssertEqual(send, .init(text: "see you at noon", alone: true))
    XCTAssertEqual(sends.count, 1)
  }

  func testDictationsWordsAndNewLineInOneChangeSend() {
    XCTAssertEqual(type(["see you at noon\n"]).0, .init(text: "see you at noon", alone: false))
    XCTAssertEqual(
      type(["see you", "see you at noon\n"]).0, .init(text: "see you at noon", alone: false),
      "words and the new line in one go")
    XCTAssertEqual(type(["ok\r\n"]).0?.text, "ok", "a carriage-return line end counts as a new line")
    XCTAssertEqual(type(["ok\n\n"]).0?.text, "ok", "two new lines at once still send, both taken off")
  }

  func testDictatedWordsAndNewLineAfterABarEndingInANewLineSend() {
    XCTAssertEqual(
      type(["one\ntwo\n"], from: "one\n").0, .init(text: "one\ntwo", alone: false),
      "after a modified Return's new line, dictation writes its words and new line")
    let quote = "> Larry's words\n\n"
    XCTAssertEqual(
      type([quote + "ok\n"], from: quote).0, .init(text: "> Larry's words\n\nok", alone: false),
      "after a quote's two new lines, dictation writes its words and one new line")
    XCTAssertTrue(type(["xone\n"], from: "one\n").1.isEmpty, "an edit earlier in the text is not a Return")
    XCTAssertTrue(type(["one\n "], from: "one\n").1.isEmpty, "a space after the new line is not a Return")
  }

  func testAPasteWithNewLinesInsideButNotAtTheEndDoesNotSend() {
    XCTAssertTrue(type(["one\ntwo\nthree"]).1.isEmpty)
    XCTAssertTrue(type(["say ", "say one\n\ntwo"]).1.isEmpty)
  }

  func testAReturnThatCommitsAnAutocorrectionSends() {
    XCTAssertEqual(type(["teh", "the\n"]).0, .init(text: "the", alone: false))
  }

  func testTrailingSpacesAreTakenOffWithTheNewLine() {
    XCTAssertEqual(type(["ok  ", "ok  \n"]).0?.text, "ok")
  }

  func testLeadingAndInnerLinesAreKept() {
    XCTAssertEqual(type(["  first\n\nsecond", "  first\n\nsecond\n"]).0?.text, "  first\n\nsecond")
  }

  func testAReturnInTheMiddleIsAnOrdinaryNewLine() {
    let (send, sends) = type(["ab", "a\nb", "a\n\nb"])
    XCTAssertNil(send)
    XCTAssertTrue(sends.isEmpty)
  }

  func testAnEmptyOrBlankBarNeverSends() {
    XCTAssertTrue(type(["\n", "\n\n"]).1.isEmpty)
    XCTAssertTrue(type(["   ", "   \n"]).1.isEmpty)
  }

  func testDeletingIsNeverAReturn() {
    XCTAssertTrue(type(["para one\n\npara two", "para one\n\n"]).1.isEmpty, "the last paragraph cut in one go")
    XCTAssertTrue(type(["hi\n\nt", "hi\n\n"]).1.isEmpty, "a backspace on the last line's one letter")
    XCTAssertTrue(type(["hi\nx", "hi\n"]).1.isEmpty, "a backspace that leaves a new line at the end")
  }

  func testAWriteTheBarMadeItselfIsNotTyping() {
    var rule = ChatEnter()
    let quote = "> Larry's words\n\n"
    rule.willWrite(quote)
    XCTAssertNil(rule.change(from: "", to: quote), "Quote in reply sends nothing")
    XCTAssertNil(rule.change(from: quote, to: quote + "ok"))
    XCTAssertEqual(
      rule.change(from: quote + "ok", to: quote + "ok\n"), .init(text: "> Larry's words\n\nok", alone: true))
  }

  func testAWriteThatDidNotChangeTheTextDoesNotSwallowTheNextChange() {
    var rule = ChatEnter()
    rule.willWrite("hi")
    XCTAssertEqual(rule.change(from: "hi", to: "hi\n"), .init(text: "hi", alone: true))
  }

  /// Story 1704: a hardware keyboard's Shift-, Option- or Command-Return: the bar writes the new line itself, so nothing sends, and
  /// the next plain Return at the end does.
  func testAModifiedReturnsNewLineIsTheBarsOwnWrite() {
    var rule = ChatEnter()
    let (text, cursor) = ChatEnter.newLine(in: "one", from: 3, to: 3)
    XCTAssertEqual(text, "one\n")
    XCTAssertEqual(cursor, 4)
    rule.willWrite(text)
    XCTAssertNil(rule.change(from: "one", to: text))
    XCTAssertNil(rule.change(from: text, to: "one\ntwo"))
    XCTAssertEqual(rule.change(from: "one\ntwo", to: "one\ntwo\n"), .init(text: "one\ntwo", alone: true))
  }

  func testNewLineGoesAtTheCursorAndReplacesTheSelection() {
    XCTAssertEqual(ChatEnter.newLine(in: "onetwo", from: 3, to: 3).text, "one\ntwo")
    let replaced = ChatEnter.newLine(in: "one XX two", from: 4, to: 6)
    XCTAssertEqual(replaced.text, "one \n two")
    XCTAssertEqual(replaced.cursor, 5)
    XCTAssertEqual(ChatEnter.newLine(in: "hi", from: 9, to: 12).text, "hi\n", "a stale cursor past the end clamps")
    XCTAssertEqual(ChatEnter.newLine(in: "hi", from: 2, to: 0).text, "\n", "a reversed range is read in order")
    XCTAssertEqual(ChatEnter.newLine(in: "", from: 0, to: 0).text, "\n")
  }
}
