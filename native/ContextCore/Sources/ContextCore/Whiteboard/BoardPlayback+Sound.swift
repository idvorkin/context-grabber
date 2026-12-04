//  Playing a board back with its sound (spec 2026-11-01-whiteboard-design.md, *With the sound (option 3)*; stories 959,
//  1372–1374; bead context-grabber-ng33, proposed): the takes recorded while drawing laid on the same timeline as the
//  ink, so the sound and the strokes keep time. Inside a take time runs as it did; a long pause outside every take is
//  still shortened. Platform-free: the app hands in each take's start and length and plays the audio this names.

#if FOUNDATION_ESSENTIALS_ONLY
  import FoundationEssentials
#else
  import Foundation
#endif

extension BoardPlayback {
  /// One recorded take, as the board keeps it.
  public struct Take: Equatable, Sendable {
    /// When it began, seconds since 1970.
    public var began: TimeInterval
    /// How long it is, seconds.
    public var length: TimeInterval

    public init(began: TimeInterval, length: TimeInterval) {
      self.began = began
      self.length = length
    }
  }

  /// One take on the timeline.
  public struct Clip: Equatable, Sendable {
    /// Its place among the takes handed in.
    public let take: Int
    /// When it starts playing, seconds into playback.
    public let start: TimeInterval
    public let length: TimeInterval
    public var end: TimeInterval { start + length }

    public init(take: Int, start: TimeInterval, length: TimeInterval) {
      self.take = take
      self.start = start
      self.length = length
    }
  }

  /// Where the sound is at one moment of playback: which take, and how far into it.
  public struct SoundAt: Equatable, Sendable {
    public var take: Int
    public var offset: TimeInterval

    public init(take: Int, offset: TimeInterval) {
      self.take = take
      self.offset = offset
    }
  }

  /// The strokes and the takes on one timeline. With no usable take, the ink-only timeline, unchanged.
  public init(_ strokes: [Stroke], takes: [Take]) {
    let usable = takes.indices.filter {
      takes[$0].began.isFinite && takes[$0].length.isFinite && takes[$0].length > 0
    }
    guard !usable.isEmpty else {
      self = BoardPlayback(strokes)
      return
    }
    let ink = BoardPlayback(strokes)  // for the strokes' groups, durations and the log's counts

    // The busy spans, as drawn and recorded: each stroke's [began, began + its playing duration], each take's.
    var spans: [(start: TimeInterval, end: TimeInterval)] = []
    for entry in ink.entries {
      let began = Self.wall(strokes[entry.index].began)
      spans.append((began, began + entry.duration))
    }
    for i in usable { spans.append((takes[i].began, takes[i].began + takes[i].length)) }
    spans.sort { ($0.start, $0.end) < ($1.start, $1.end) }
    var merged: [(start: TimeInterval, end: TimeInterval, played: TimeInterval)] = []
    var clock: TimeInterval = 0
    for span in spans {
      if let last = merged.last, span.start <= last.end {
        merged[merged.count - 1].end = max(last.end, span.end)
        continue
      }
      if let last = merged.last {
        clock += last.end - last.start
        let gap = span.start - last.end
        clock += gap > Self.longPause ? Self.pausePlays : gap
      }
      merged.append((span.start, span.end, clock))
    }
    /// A moment as drawn, mapped into playback: real time inside its span.
    func played(_ wall: TimeInterval) -> TimeInterval {
      var (low, high) = (0, merged.count)
      while low < high {
        let mid = (low + high) / 2
        if merged[mid].start <= wall { low = mid + 1 } else { high = mid }
      }
      guard low > 0 else { return 0 }
      let span = merged[low - 1]
      return span.played + min(wall - span.start, span.end - span.start)
    }

    var entries: [Entry] = []
    entries.reserveCapacity(ink.entries.count)
    var lastEnd: TimeInterval = 0
    var groupStart: (wall: TimeInterval, at: TimeInterval)?
    for entry in ink.entries {
      let began = Self.wall(strokes[entry.index].began)
      // Strokes sharing a moment keep sharing it; otherwise never before the stroke before ends (one part-drawn).
      let at: TimeInterval
      if let group = groupStart, began - group.wall < Self.together {
        at = group.at
      } else {
        at = max(played(began), lastEnd)
        groupStart = (began, at)
      }
      entries.append(Entry(index: entry.index, start: at, duration: entry.duration, offsets: entry.offsets))
      lastEnd = max(lastEnd, at + entry.duration)
    }
    let clips = usable.map { Clip(take: $0, start: played(takes[$0].began), length: takes[$0].length) }
    let spansEnd = merged.last.map { $0.played + $0.end - $0.start } ?? 0
    self.entries = entries
    length = max(spansEnd, lastEnd, clips.map(\.end).max() ?? 0)
    timed = ink.timed
    shared = ink.shared
    realSpan = ink.realSpan
    self.clips = clips
  }

  /// The take playing at `t`, and how far into it; nil where nothing was recorded. A later take wins where two meet.
  public func sound(at t: TimeInterval) -> SoundAt? {
    guard let clip = clips.last(where: { $0.start <= t && t < $0.end }) else { return nil }
    return SoundAt(take: clip.take, offset: t - clip.start)
  }

  private static func wall(_ t: TimeInterval) -> TimeInterval { t.isFinite ? t : 0 }
}

/// What playback's audio player should do on a tick, so the sound follows the playhead (story 1374).
public enum BoardSoundSync: Equatable, Sendable {
  /// Leave it as it is.
  case keep
  /// Play this take from this offset, at the playhead's speed.
  case play(BoardPlayback.SoundAt)
  /// Stop: paused, or no take here.
  case stop

  /// The audio drifting further than this from the playhead is put back.
  public static let drift: TimeInterval = 0.25

  /// `heard`: what the player is doing now (nil when it is stopped). `wanted`: where the playhead says the sound is.
  /// `playing`: whether the playhead runs.
  public static func step(heard: BoardPlayback.SoundAt?, wanted: BoardPlayback.SoundAt?, playing: Bool) -> Self {
    guard playing, let wanted else { return heard == nil ? .keep : .stop }
    guard let heard, heard.take == wanted.take, abs(heard.offset - wanted.offset) <= drift else {
      return .play(wanted)
    }
    return .keep
  }
}
