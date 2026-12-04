import Foundation
import XCTest

@testable import ContextCore

/// The oracle is the whiteboard spec's *With the sound (option 3)* (stories 1372–1374, bead context-grabber-ng33):
/// inside a take time runs as it did, so the sound is never cut; a pause over two seconds outside every take plays as
/// half a second; a tap, a skip or the handle moves the sound with the ink; silent where nothing was recorded.
final class BoardPlaybackSoundTests: XCTestCase {
  typealias Playback = BoardPlayback
  typealias Stroke = BoardPlayback.Stroke
  typealias Take = BoardPlayback.Take
  typealias SoundAt = BoardPlayback.SoundAt

  private let t0: TimeInterval = 1_800_000_000

  /// A stroke begun at `t` (seconds) taking `seconds` over `points` points.
  private func stroke(_ t: TimeInterval, _ seconds: TimeInterval = 1, points: Int = 5) -> Stroke {
    Stroke(began: t0 + t, offsets: (0..<points).map { seconds * Double($0) / Double(points - 1) })
  }

  private func take(_ t: TimeInterval, _ length: TimeInterval) -> Take { Take(began: t0 + t, length: length) }

  /// Story 1374: three strokes ten seconds apart inside a take keep their ten seconds, in step with the sound.
  func testStrokesInsideATakeKeepTheirRealGaps() {
    let playback = Playback([stroke(5), stroke(15), stroke(25)], takes: [take(0, 30)])
    XCTAssertEqual(playback.entries.map(\.start), [5, 15, 25])
    XCTAssertEqual(playback.length, 30)
    XCTAssertEqual(playback.clips, [Playback.Clip(take: 0, start: 0, length: 30)])
    XCTAssertEqual(playback.sound(at: 15), SoundAt(take: 0, offset: 15), "the third stroke's moment, heard")
  }

  /// Story 1374: a minute's pause after the take plays as half a second, and the later ink draws in silence.
  func testAPauseOutsideEveryTakeIsShortenedAndSilent() {
    let playback = Playback([stroke(5), stroke(100)], takes: [take(0, 10)])
    XCTAssertEqual(playback.entries.map(\.start), [5, 10.5])
    XCTAssertEqual(playback.length, 11.5)
    XCTAssertNil(playback.sound(at: 10.2), "the half-second pause is silent")
    XCTAssertNil(playback.sound(at: 11), "the later stroke draws in silence")
  }

  /// Ink before the take starts plays first; the take's sound starts when its moment comes.
  func testInkBeforeATakeComesFirst() {
    let playback = Playback([stroke(0), stroke(60)], takes: [take(58, 10)])
    XCTAssertEqual(playback.entries.map(\.start), [0, 3.5], "a 57 s pause as 0.5 s, then 2 s into the take")
    XCTAssertEqual(playback.clips.map(\.start), [1.5])
    XCTAssertNil(playback.sound(at: 1))
    XCTAssertEqual(playback.sound(at: 3.5), SoundAt(take: 0, offset: 2))
    XCTAssertEqual(playback.length, 11.5)
  }

  /// Story 1373: a take with no ink still plays, whole.
  func testATakeWithNoInkPlaysWhole() {
    let playback = Playback([], takes: [take(0, 42)])
    XCTAssertEqual(playback.count, 0)
    XCTAssertEqual(playback.length, 42)
    XCTAssertEqual(playback.sound(at: 41.9), SoundAt(take: 0, offset: 41.9))
    XCTAssertNil(playback.sound(at: 42))
  }

  /// Two takes an hour apart: each plays whole, the hour between as half a second; the second take's index is its own.
  func testTwoTakesAnHourApart() {
    let playback = Playback([stroke(1), stroke(3601)], takes: [take(0, 5), take(3600, 5)])
    XCTAssertEqual(playback.clips.map(\.start), [0, 5.5])
    XCTAssertEqual(playback.entries.map(\.start), [1, 6.5])
    XCTAssertEqual(playback.sound(at: 6.5), SoundAt(take: 1, offset: 1))
    XCTAssertEqual(playback.length, 10.5)
  }

  /// Story 1374: a tap on a stroke seeks to its start, and the sound there is the take at that stroke's moment.
  func testATapOnAStrokeFindsItsSound() throws {
    let playback = Playback([stroke(5), stroke(15), stroke(25)], takes: [take(0, 30)])
    let start = try XCTUnwrap(playback.start(of: 2))
    XCTAssertEqual(playback.sound(at: start), SoundAt(take: 0, offset: 25))
    XCTAssertEqual(playback.frame(at: start).shown, [0, 1])
  }

  /// A deleted or broken take is left out; with none left the timeline is the ink-only one.
  func testNoUsableTakeIsTheInkOnlyTimeline() {
    let strokes = [stroke(0), stroke(60), stroke(120)]
    let broken = [Take(began: .nan, length: 3), take(0, 0), take(0, -1)]
    XCTAssertEqual(Playback(strokes, takes: broken), Playback(strokes))
    XCTAssertEqual(Playback(strokes, takes: []), Playback(strokes))
  }

  /// Two strokes drawn at once inside a take never play part-drawn together: the second waits for the first.
  func testOverlappingStrokesInATakeStillDrawOneAtATime() {
    let playback = Playback([stroke(0, 4), stroke(2, 1)], takes: [take(0, 10)])
    XCTAssertEqual(playback.entries.map(\.start), [0, 4])
  }

  /// Strokes that share a moment (a kept text) still appear together inside a take.
  func testStrokesSharingAMomentAppearTogether() {
    let letters = [stroke(3, 0, points: 2), stroke(3, 0, points: 2)]
    let playback = Playback(letters, takes: [take(0, 10)])
    XCTAssertEqual(playback.entries.map(\.start), [3, 3])
  }

  // MARK: - Keeping the audio player with the playhead

  func testSyncStartsTheTakeWhenThePlayheadEntersIt() {
    XCTAssertEqual(
      BoardSoundSync.step(heard: nil, wanted: SoundAt(take: 0, offset: 2), playing: true),
      .play(SoundAt(take: 0, offset: 2)))
  }

  func testSyncKeepsASmallDrift() {
    XCTAssertEqual(
      BoardSoundSync.step(
        heard: SoundAt(take: 0, offset: 2.2), wanted: SoundAt(take: 0, offset: 2), playing: true), .keep)
  }

  /// A tap, a skip or the handle: the playhead jumps and the sound is put back to it.
  func testSyncSeeksAfterAJump() {
    XCTAssertEqual(
      BoardSoundSync.step(heard: SoundAt(take: 0, offset: 2), wanted: SoundAt(take: 0, offset: 12), playing: true),
      .play(SoundAt(take: 0, offset: 12)))
    XCTAssertEqual(
      BoardSoundSync.step(heard: SoundAt(take: 0, offset: 4), wanted: SoundAt(take: 1, offset: 0.1), playing: true),
      .play(SoundAt(take: 1, offset: 0.1)), "a new take")
  }

  func testSyncStopsWhenPausedOrSilent() {
    let heard = SoundAt(take: 0, offset: 2)
    XCTAssertEqual(BoardSoundSync.step(heard: heard, wanted: heard, playing: false), .stop)
    XCTAssertEqual(BoardSoundSync.step(heard: heard, wanted: nil, playing: true), .stop)
    XCTAssertEqual(BoardSoundSync.step(heard: nil, wanted: nil, playing: true), .keep)
  }

  /// At 2× the clock moves twice as far a tick; the sound the playhead wants moves with it.
  func testTheSoundFollowsTheClockAtSpeed() {
    let playback = Playback([stroke(5)], takes: [take(0, 30)])
    var clock = BoardPlaybackClock(length: playback.length)
    for _ in 0..<3 { clock.nextSpeed() }  // 1× → 1.25× → 1.5× → 2×
    XCTAssertEqual(clock.speed, 2)
    clock.play()
    clock.advance(3)
    XCTAssertEqual(playback.sound(at: clock.position), SoundAt(take: 0, offset: 6))
  }
}
