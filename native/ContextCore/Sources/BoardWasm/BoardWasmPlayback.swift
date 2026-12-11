//  Playing a board back, for the Cockpit's web board (spec 2026-11-22-board-rules-on-the-web-design.md, Interface 24;
//  story 1373): the app's own `BoardPlayback` timeline, loaded once from the page's playback strokes and then asked
//  for a frame with a plain number. The page keeps the playhead and turns its board into strokes; the timeline, the
//  frame and the tap are the app's. Only the exports are WASI's; the answers build everywhere.

import BoardCore

#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

#if canImport(CoreGraphics)
  import CoreGraphics
#endif

enum WebPlayback {
  private static func number(_ value: Any?) -> Double? {
    guard !JSONNumber.isBool(value) else { return nil }
    return JSONNumber(value)?.doubleValue
  }

  /// `{"strokes": [{"began", "offsets"}]}` read as the app's playback, or why it can't be: a stroke with no `began`, or
  /// a time that is not a number, is never guessed.
  static func load(_ data: Data) -> (playback: BoardPlayback?, answer: [String: Any]) {
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let list = json["strokes"] as? [Any]
    else { return (nil, ["error": "no strokes"]) }
    var strokes: [BoardPlayback.Stroke] = []
    strokes.reserveCapacity(list.count)
    for (n, item) in list.enumerated() {
      guard let stroke = item as? [String: Any], let began = number(stroke["began"]) else {
        return (nil, ["error": "stroke \(n) has no began"])
      }
      var offsets: [TimeInterval] = []
      if let raw = stroke["offsets"] {
        guard let items = raw as? [Any] else {
          return (nil, ["error": "stroke \(n) has an offset that is not a number"])
        }
        offsets.reserveCapacity(items.count)
        for item in items {
          guard let offset = number(item) else {
            return (nil, ["error": "stroke \(n) has an offset that is not a number"])
          }
          offsets.append(offset)
        }
      }
      strokes.append(BoardPlayback.Stroke(began: began, offsets: offsets))
    }
    let playback = BoardPlayback(strokes)
    return (playback, summary(playback))
  }

  /// The load's answer: the timeline's numbers for the bar and the log, and the rule's own constants.
  private static func summary(_ playback: BoardPlayback) -> [String: Any] {
    [
      "count": playback.count, "length": playback.length, "timed": playback.timed, "shared": playback.shared,
      "real_span": playback.realSpan, "long_pause": BoardPlayback.longPause, "pause_plays": BoardPlayback.pausePlays,
      "together": BoardPlayback.together, "skip": BoardPlayback.skip, "speeds": BoardPlayback.speeds,
    ]
  }

  /// What shows at `t`: the strokes begun, the one still being drawn, and the latest.
  static func frame(_ playback: BoardPlayback, at t: Double) -> [String: Any] {
    let frame = playback.frame(at: t)
    let partial: Any = frame.partial.map { ["index": $0.index, "points": $0.points] as [String: Any] } ?? NSNull()
    let latest: Any = playback.latest(at: t).map { $0 as Any } ?? NSNull()
    return ["shown": frame.shown, "partial": partial, "latest": latest]
  }

  /// The stroke a tap means, among the strokes sent: `{"index": n | null}`, or `{"error"}`.
  static func nearest(_ data: Data) -> [String: Any] {
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let x = number(json["x"]), let y = number(json["y"])
    else { return ["error": "no x and y"] }
    guard let reach = number(json["reach"]) else { return ["error": "no reach"] }
    guard let candidates = json["strokes"] as? [Any] else { return ["error": "no strokes"] }
    var strokes: [(index: Int, points: [CGPoint])] = []
    strokes.reserveCapacity(candidates.count)
    for (n, item) in candidates.enumerated() {
      guard let stroke = item as? [String: Any], !JSONNumber.isBool(stroke["index"]),
        let index = JSONNumber.int(stroke["index"])
      else { return ["error": "stroke \(n) has no index"] }
      guard let rawPoints = stroke["points"] as? [Any] else { return ["error": "stroke \(n) has no points"] }
      var points: [CGPoint] = []
      points.reserveCapacity(rawPoints.count)
      for point in rawPoints {
        guard let pair = point as? [Any], pair.count == 2, let px = number(pair[0]), let py = number(pair[1]) else {
          return ["error": "stroke \(n) has an invalid point"]
        }
        points.append(CGPoint(x: CGFloat(px), y: CGFloat(py)))
      }
      strokes.append((index, points))
    }
    let index = BoardPlayback.nearest(CGPoint(x: CGFloat(x), y: CGFloat(y)), among: strokes, within: CGFloat(reach))
    return ["index": index.map { $0 as Any } ?? NSNull()]
  }
}

#if os(WASI)
  /// The loaded playback, apart from the board and the outline.
  var playback: BoardPlayback?

  /// `{"strokes": [{"began", "offsets"}]}`: replaces the loaded playback. A reply with its numbers, or `{"error"}` with
  /// nothing loaded.
  @_expose(wasm, "bw_playback_load")
  @_cdecl("bw_playback_load")
  public func bwPlaybackLoad(_ pointer: UnsafeRawPointer?, _ length: Int32) -> UnsafeMutableRawPointer {
    let loaded = WebPlayback.load(input(pointer, length))
    playback = loaded.playback
    return reply(json: loaded.answer)
  }

  /// What shows at `t` seconds into playback, as a reply; `{"error"}` with no playback loaded.
  @_expose(wasm, "bw_playback_frame")
  @_cdecl("bw_playback_frame")
  public func bwPlaybackFrame(_ t: Double) -> UnsafeMutableRawPointer {
    guard let loaded = playback else { return reply(json: ["error": "no playback is loaded"]) }
    return reply(json: WebPlayback.frame(loaded, at: t))
  }

  /// When the stroke at `index` in the drawing starts, seconds into playback; NaN with none loaded or no such stroke.
  @_expose(wasm, "bw_playback_start")
  @_cdecl("bw_playback_start")
  public func bwPlaybackStart(_ index: Int32) -> Double {
    playback?.start(of: Int(index)) ?? .nan
  }

  /// `{"x", "y", "reach", "strokes": [{"index", "points"}]}`: the stroke a tap means, as a reply. Keeps nothing.
  @_expose(wasm, "bw_playback_nearest")
  @_cdecl("bw_playback_nearest")
  public func bwPlaybackNearest(_ pointer: UnsafeRawPointer?, _ length: Int32) -> UnsafeMutableRawPointer {
    reply(json: WebPlayback.nearest(input(pointer, length)))
  }
#endif
