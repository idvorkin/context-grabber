import Foundation

/// Story 1370 (#1386): what a finger tap landing here will pick, so the board can outline it before the lift. The order
/// is the tap's own (the paper board's `fingerTapped`): the margin, then — with no marks showing, off his controls and
/// no words open — his selection keeping the tap, a group or one thing of Larry's, a kept text; anything else is
/// PaperKit's own pick after the lift, which the board can't know beforehand. It never changes what a tap selects.
public enum WhiteboardTapPick: Equatable, Sendable {
  /// Nothing to outline: blank paper, the margin, a mark or a control showing under it, words open, or the Pencil.
  case nothing
  /// Inside his selection, the tap keeps the selection (story 1196).
  case selection
  /// A group of Larry's, whole (story 947).
  case group
  /// One thing of Larry's outside a group (story 1140).
  case theirs
  /// A kept text (story 1197; a second tap on it opens its words, story 940).
  case text
  /// His own plain writing or blank paper: PaperKit picks after the lift, so no outline.
  case paperKit

  /// What is under the finger as it lands, from the board's own hit tests.
  public struct Under: Equatable, Sendable {
    public var finger = true
    public var inMargin = false
    public var marksShowing = false
    public var onControl = false
    public var wordsOpen = false
    public var selectionKeeps = false
    public var group = false
    public var theirs = false
    public var text = false

    public init(
      finger: Bool = true, inMargin: Bool = false, marksShowing: Bool = false, onControl: Bool = false,
      wordsOpen: Bool = false, selectionKeeps: Bool = false, group: Bool = false, theirs: Bool = false,
      text: Bool = false
    ) {
      self.finger = finger
      self.inMargin = inMargin
      self.marksShowing = marksShowing
      self.onControl = onControl
      self.wordsOpen = wordsOpen
      self.selectionKeeps = selectionKeeps
      self.group = group
      self.theirs = theirs
      self.text = text
    }
  }

  /// The pick, in the tap's own order.
  public static func choose(_ under: Under) -> WhiteboardTapPick {
    guard under.finger, !under.inMargin else { return .nothing }
    guard !under.marksShowing, !under.onControl, !under.wordsOpen else { return .nothing }
    if under.selectionKeeps { return .selection }
    if under.group { return .group }
    if under.theirs { return .theirs }
    if under.text { return .text }
    return .paperKit
  }

  /// Whether the board outlines it: only what the board itself picks; PaperKit's own pick isn't known before the lift.
  public var outlined: Bool {
    switch self {
    case .selection, .group, .theirs, .text: return true
    case .nothing, .paperKit: return false
    }
  }
}
