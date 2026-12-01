//  A board on paper: the first finger tap on a kept text selects it, ready to drag; the second opens its words (story
//  1197, context-grabber-awz). It goes on as a group's tap does (PaperBoard+GroupTap.swift).

import ContextCore
import PaperKit
import UIKit

extension PaperBoardController {
  func tappedText(_ glyphs: TextGlyphs, in markup: PaperMarkup, strokes: [BoardOps.Stroke]) -> TappedGroup? {
    let elements = markup.subelements.strokes
    guard elements.count == strokes.count else { return nil }
    let picked = elements.indices.filter { glyphs.keys.contains(Self.key(elements[$0].elementID)) }
    let names = Set(picked.flatMap { strokes[$0].ids })
    guard !names.isEmpty else { return nil }
    return TappedGroup(name: "text", names: names, ids: groupElements(names, in: markup, strokes: strokes))
  }
}
