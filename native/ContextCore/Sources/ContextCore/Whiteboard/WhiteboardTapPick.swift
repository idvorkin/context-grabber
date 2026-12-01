public enum WhiteboardTapPick<Target, Text> {
  public enum InkKind: String {
    case group, theirs, text
  }

  public enum Outline {
    case selection
    case ink(Target)
  }

  public struct InkHit {
    public let kind: InkKind
    public let target: Target
    public let selected: Bool

    public init(kind: InkKind, target: Target, selected: Bool) {
      self.kind = kind
      self.target = target
      self.selected = selected
    }
  }

  public struct TextHit {
    public let glyphs: Text
    public let selected: Bool

    public init(glyphs: Text, selected: Bool) {
      self.glyphs = glyphs
      self.selected = selected
    }
  }

  case menu
  case margin
  case keepSelection(InkKind)
  case select(InkHit)
  case openText(Text)
  case finishText
  case overlays(onMark: Bool, onSelection: Bool, outlineSelection: Bool)
  case paperKit

  public static func choose(
    onMenu: Bool, inMargin: Bool, marksShowing: Bool, controlsShowing: Bool, onControl: Bool,
    editing: Bool, insideSelection: Bool,
    ink: () -> InkHit?, text: () -> TextHit?, selectText: (Text) -> Target?, reachesMark: () -> Bool
  ) -> Self {
    if onMenu { return .menu }
    if inMargin { return .margin }
    if !marksShowing {
      if editing { return .finishText }
      if !onControl {
        if let hit = ink() {
          if insideSelection, !hit.selected { return .keepSelection(hit.kind) }
          if hit.selected, let words = text() { return .openText(words.glyphs) }
          return .select(hit)
        }
        if let words = text() {
          if insideSelection, !words.selected { return .keepSelection(.text) }
          if !words.selected, let target = selectText(words.glyphs) {
            return .select(InkHit(kind: .text, target: target, selected: false))
          }
          return .openText(words.glyphs)
        }
      }
    }
    guard marksShowing || controlsShowing else { return .paperKit }
    let onMark = reachesMark()
    let onSelection = insideSelection && !onMark
    return .overlays(onMark: onMark, onSelection: onSelection, outlineSelection: onSelection && !onControl && !editing)
  }

  public var outline: Outline? {
    switch self {
    case .keepSelection, .overlays(_, _, true): return .selection
    case .select(let hit): return .ink(hit.target)
    default: return nil
    }
  }

  public var name: String {
    switch self {
    case .menu: return "menu"
    case .margin: return "margin"
    case .keepSelection, .overlays(_, _, true): return "selection"
    case .select(let hit): return hit.kind.rawValue
    case .openText: return "openText"
    case .finishText: return "finishText"
    case .overlays: return "overlays"
    case .paperKit: return "paperKit"
    }
  }
}
