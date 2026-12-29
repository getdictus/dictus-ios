import CoreGraphics
import XCTest
@testable import DictusCore

/// Thousands of nearly horizontal drags, each beside develop's own move (PR #1445's second
/// review): the slant down (#1404) must never take the caret to another line where develop keeps
/// it. Every value is fixed, so a failure replays, and its message gives the whole path.
final class TrackpadSlantSweepTests: XCTestCase {

    /// One stretch of the finger's way: `moves` of `dx`, `dy`, after a rest of `rest` seconds.
    private struct Stretch {
        var dx: CGFloat
        var dy: CGFloat
        var moves: Int
        var rest: TimeInterval = 0
    }

    private struct Path {
        let stretches: [Stretch]
        let pace: TrackpadCursor.Pace
        let lineHeight: CGFloat
        let rate: Double

        var description: String {
            "\(pace), rows of \(lineHeight) pt, \(Int(rate)) Hz: " + stretches.map {
                ($0.rest > 0 ? "rest \($0.rest) s, " : "") + "\($0.moves) x (\($0.dx), \($0.dy))"
            }.joined(separator: ", then ")
        }
    }

    /// The issue's field: the host shares 40 characters before the caret, and after it only the
    /// caret's line.
    private struct Host {
        static let text = Array((1...5).map { "Line \($0) has some words in it" }.joined(separator: "\n"))
        /// The line each caret place is on.
        static let lines = text.reduce(into: [1]) { $0.append(($0.last ?? 1) + ($1 == "\n" ? 1 : 0)) }
        /// What the host shows at each caret place.
        static let contexts: [(before: String, after: String)] = (0...text.count).map { caret in
            let end = text[caret...].firstIndex(of: "\n") ?? text.count
            return (String(text[max(0, caret - 40)..<caret]), String(text[caret..<end]))
        }
        var caret = 69

        var line: Int { Self.lines[caret] }
        var context: (before: String, after: String) { Self.contexts[caret] }

        mutating func move(by offset: Int) {
            if (0...Self.text.count).contains(caret + offset) { caret += offset }
        }
    }

    /// develop's trackpad: the same finger, speed and gains, which this rule does not touch, on a
    /// `State` that is never told of a slant.
    private struct Develop {
        var state: TrackpadCursor.State
        var host = Host()

        mutating func move(dx: CGFloat, dy: CGFloat, as gesture: TrackpadCursor.Gesture, at time: TimeInterval) {
            let vertical = gesture.path.count > 1 ? TrackpadCursor.isVertical(gesture.path) : abs(dy) > abs(dx)
            // As `Gesture.move`: the host is read before it follows this move.
            let offset = state.move(by: CGVector(dx: dx * gesture.lastGain, dy: dy * gesture.lastVerticalGain), at: time, vertical: vertical)
            host.move(by: offset + (catchUp(vertical: vertical) ? state.settle(at: time) : 0))
        }

        /// As `Gesture.refresh`.
        mutating func refresh(at time: TimeInterval, vertical: Bool) {
            _ = catchUp(vertical: vertical)
            host.move(by: state.settle(at: time))
        }

        private mutating func catchUp(vertical: Bool) -> Bool {
            guard state.nearsEdge else { return false }
            let shown = host.context
            return state.catchUp(before: shown.before, after: shown.after, width: { _ in 8 }, keepingX: vertical)
        }
    }

    /// The keyboard's copy of the text at the start, laid out once for each line height.
    private static let states = Dictionary(uniqueKeysWithValues: lineHeights.map { lineHeight in
        let shown = Host().context
        return (lineHeight, TrackpadCursor.State(before: shown.before, after: shown.after, wrapWidth: 716, lineHeight: lineHeight, width: { _ in 8 }))
    })
    private static let lineHeights: [CGFloat] = [16, 20.3, 26]

    /// Plays a path on both, and gives the caret's lines at every move, look and at the lift.
    private func lines(_ path: Path) -> (slant: [Int], develop: [Int]) {
        guard let state = Self.states[path.lineHeight] else { return ([], []) }
        var host = Host()
        var gesture = TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: path.pace)
        var develop = Develop(state: state)
        var time = 0.8, point = CGPoint.zero
        var lines: (slant: [Int], develop: [Int]) = ([], [])
        func note() {
            lines.slant.append(host.line)
            lines.develop.append(develop.host.line)
        }
        func look(within rest: TimeInterval = 1) {
            let vertical = gesture.path.count > 1 && TrackpadCursor.isVertical(gesture.path)
            for after in [0.03, TrackpadCursor.edgeTimeout + 0.02] where after < rest {
                host.move(by: gesture.refresh(at: time + after, context: { host.context }, width: { _ in 8 }))
                develop.refresh(at: time + after, vertical: vertical)
                note()
            }
        }
        for stretch in path.stretches {
            if stretch.rest > 0 {
                look(within: stretch.rest + 1 / path.rate)
                time += stretch.rest
            }
            for _ in 0..<stretch.moves {
                time += 1 / path.rate
                point.x += stretch.dx
                point.y += stretch.dy
                host.move(by: gesture.move(to: point, at: time, context: { host.context }, width: { _ in 8 }))
                develop.move(dx: stretch.dx, dy: stretch.dy, as: gesture, at: time)
                note()
            }
        }
        look()
        host.move(by: gesture.lift(at: time + 0.3))
        develop.host.move(by: develop.state.settle(at: time + 0.3, lifting: true))
        note()
        return lines
    }

    private func everyWay(_ stretches: (_ side: CGFloat, _ rate: Double) -> [[Stretch]]) -> [Path] {
        var paths: [Path] = []
        for pace in [TrackpadCursor.Pace.hex, .apple] {
            for lineHeight in Self.lineHeights {
                for rate in [60.0, 120] {
                    for side: CGFloat in [-1, 1] {
                        paths += stretches(side, rate).map { Path(stretches: $0, pace: pace, lineHeight: lineHeight, rate: rate) }
                    }
                }
            }
        }
        return paths
    }

    /// Along the line at a slope under the slant's, a way back of 1 to 20 pt in one move or a few,
    /// with a rest before it, after it or none, and on again, or a rest and a small move of any
    /// slope: the same line as develop throughout.
    func testNearlyHorizontalDragsChangeLineOnlyWhereDevelopDoes() {
        let paths = everyWay { side, _ in
            var all: [[Stretch]] = []
            for slope: CGFloat in [0.15, 0.3, 0.39] {
                for (step, moves) in [(CGFloat(4), 16), (13, 4), (13, 7)] {
                    let out = Stretch(dx: side * step, dy: step * slope, moves: moves)
                    all.append([out])
                    // A rest, then a small move of any slope, under 10 pt down (PR #1445's
                    // third review): the finger settles.
                    for (dx, dy, parts) in [(CGFloat(5), CGFloat(3), 1), (-5, 3, 1), (2, 9, 3), (15, 9.9, 3), (-20, 9.9, 2), (0, 6, 2)] where slope > 0.15 {
                        let part = CGFloat(parts)
                        all.append([out, Stretch(dx: side * dx / part, dy: dy / part, moves: parts, rest: 0.4)])
                    }
                    // A finger that dithers by less than a turn, then more.
                    for wide: CGFloat in [3, 9] {
                        let zigzag = (0..<6).map { Stretch(dx: ($0 % 2 == 0 ? -side : side) * wide, dy: wide * slope, moves: 1) }
                        all.append([out] + zigzag)
                    }
                    for (back, parts) in [(CGFloat(1), 1), (3, 1), (3.9, 3), (6, 2), (12, 4), (20, 2)] {
                        let part = back / CGFloat(parts)
                        for rests in [(0.0, 0.0), (0.4, 0), (0, 0.4)] {
                            let way = Stretch(dx: -side * part, dy: part * slope, moves: parts, rest: rests.0)
                            all.append([out, way, Stretch(dx: side * 5, dy: 5 * slope, moves: 3, rest: rests.1)])
                        }
                    }
                }
            }
            return all
        }
        assertDevelopsLines(paths)
    }

    /// Slow drags, straight and steeper at their end, whose slope since the start stays under the
    /// slant's: 8 to 90 ms between moves, or uneven around 50 and just under 100 ms, with positions
    /// rounded to a third of a point, half or a whole one.
    func testSlowDragsUnderTheSlopeChangeLineOnlyWhereDevelopDoes() {
        // Each half of the drag: 40 pt along, and its descent.
        let halves: [(CGFloat, CGFloat)] = [(13, 13), (15.4, 15.4), (15.9, 15.9), (3, 17), (6, 25)]
        let cadences: [[TimeInterval]] = [[8], [33], [49], [52], [70], [90], [52, 48, 48], [52, 17, 17, 17], [98, 90]]
        var paths: [Path] = []
        for (first, second) in halves {
            for cadence in cadences {
                for (step, grain) in [(CGFloat(5), CGFloat(1) / 3), (5, 0.5), (5, 1), (13.33, 0.5), (13.33, 1)] {
                    for phase: CGFloat in [0, 0.7] {
                        let half = Int((40 / step).rounded())
                        func place(_ index: Int) -> CGPoint {
                            let x = 40 * CGFloat(index) / CGFloat(half)
                            let y = x < 40 ? x / 40 * first : first + (x - 40) / 40 * second
                            return CGPoint(x: ((x + phase * grain) / grain).rounded() * grain, y: ((y + (1 - phase) * 0.9 * grain) / grain).rounded() * grain)
                        }
                        for (pace, side) in [(TrackpadCursor.Pace.hex, CGFloat(-1)), (.hex, 1), (.apple, -1), (.apple, 1)] {
                            // `rest` adds to one frame at the path's rate; 125 Hz is the shortest gap.
                            paths.append(Path(stretches: (1...half * 2).map { index in
                                let from = place(index - 1), to = place(index)
                                return Stretch(dx: side * (to.x - from.x), dy: to.y - from.y, moves: 1, rest: index == 1 ? 0 : cadence[index % cadence.count] / 1000 - 0.008)
                            }, pace: pace, lineHeight: 20.3, rate: 125))
                        }
                    }
                }
            }
        }
        assertDevelopsLines(paths)
    }

    private func assertDevelopsLines(_ paths: [Path]) {
        var failures: [String] = []
        for path in paths {
            let played = lines(path)
            if let step = zip(played.slant, played.develop).enumerated().first(where: { $1.0 != $1.1 })?.offset {
                failures.append("line \(played.slant[step]), develop \(played.develop[step]), at step \(step): \(path.description)")
            }
        }
        print("TrackpadSlantSweepTests: \(paths.count) drags, \(failures.count) off develop's line")
        XCTAssertTrue(failures.isEmpty, "\(failures.count) of \(paths.count) drags:\n" + failures.prefix(12).joined(separator: "\n"))
    }

    /// The sweep is not empty: the same players take a real slant to a line below (two at speed), where develop
    /// stays, at once, after a drag along the line and a rest, and in three quick moves.
    func testRealSlantsStillReachTheLineBelow() {
        let paths = everyWay { side, rate in
            let moves = Int(rate / 2)
            let slant = Stretch(dx: side * 60 / CGFloat(moves), dy: 30 / CGFloat(moves), moves: moves)
            var rested = slant
            rested.rest = 0.4
            return [
                [slant],
                [Stretch(dx: side * 2, dy: 0, moves: 20), rested],
                [Stretch(dx: side * 10, dy: 0, moves: 4), Stretch(dx: side * 20, dy: 10, moves: 3, rest: 0.4)]
            ]
        }
        for path in paths {
            let played = lines(path)
            XCTAssertGreaterThan(played.slant.last ?? 0, 3, path.description)
            XCTAssertEqual(played.develop.last, 3, "develop, \(path.description)")
        }
    }
}
