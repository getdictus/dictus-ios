import CoreGraphics
import XCTest
@testable import DictusCore

/// The space-bar trackpad dragged down on a slant, onto a line the host has not shown yet
/// (#1404). The gesture is the issue's: the space bar held 0.8 s, then 60 pt along and 30 pt
/// down in half a second, 30 moves. Apple's keyboard goes down one line, three runs of three.
final class TrackpadSlantTests: XCTestCase {

    /// The issue's field as iPadOS 27.2's UITextView shares it: the text up to 40 characters
    /// before the cursor, and only the cursor's line after it. So the line below shows only
    /// once the cursor has stepped past the known text. A move that would leave the text is
    /// ignored.
    private final class LineHost {
        let text: [Character]
        private(set) var caret: Int

        init(_ text: String, line: Int, column: Int) {
            self.text = Array(text)
            let lines = text.components(separatedBy: "\n")
            caret = lines.prefix(line - 1).reduce(0) { $0 + $1.count + 1 } + column
        }

        var context: (before: String, after: String) {
            let end = text[caret...].firstIndex(of: "\n") ?? text.count
            return (String(text[max(0, caret - 40)..<caret]), String(text[caret..<end]))
        }

        func move(by offset: Int) {
            if (0...text.count).contains(caret + offset) { caret += offset }
        }

        /// The caret's line and column, as « 3:13 ».
        var place: String {
            let lines = String(text[..<caret]).components(separatedBy: "\n")
            return "\(lines.count):\(lines.last?.count ?? 0)"
        }
    }

    private static let field = (1...5).map { "Line \($0) has some words in it" }.joined(separator: "\n")
    private let paces: [TrackpadCursor.Pace] = [.hex, .apple]
    /// About the body font's: 8 pt a character, 20.3 pt a line, as the keyboard lays text out.
    private let width: (Character) -> CGFloat = { _ in 8 }

    /// Plays `points` (the finger's, from the hold at zero), one every `step` seconds, as the
    /// keyboard does: each move, then the look 30 ms after the last one, the look past
    /// `edgeTimeout`, and the lift. After `restAfter` points the finger rests 0.4 s, and the
    /// keyboard looks then too. Returns where the caret ends.
    private func play(_ points: [CGPoint], every step: TimeInterval, restAfter: Int? = nil, on host: LineHost, pace: TrackpadCursor.Pace, wrapWidth: CGFloat = 716) -> String {
        let shown = host.context
        let state = TrackpadCursor.State(before: shown.before, after: shown.after, wrapWidth: wrapWidth, lineHeight: 20.3, width: width)
        var gesture = TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: pace)
        var time = 0.8
        func look() {
            for after in [0.03, TrackpadCursor.edgeTimeout + 0.02] {
                host.move(by: gesture.refresh(at: time + after, context: { host.context }, width: width))
            }
        }
        for (index, point) in points.enumerated() {
            if index == restAfter {
                look()
                time += 0.4
            }
            time += step
            host.move(by: gesture.move(to: point, at: time, context: { host.context }, width: width))
        }
        look()
        host.move(by: gesture.lift(at: time + 0.3))
        return host.place
    }

    private func drag(_ dx: CGFloat, _ dy: CGFloat, moves: Int = 30) -> [CGPoint] {
        (1...moves).map { CGPoint(x: dx * CGFloat($0) / CGFloat(moves), y: dy * CGFloat($0) / CGFloat(moves)) }
    }

    private func column(_ place: String) -> Int { Int(place.dropFirst(2)) ?? -99 }

    private func host(line: Int = 3, column: Int = 13) -> LineHost { LineHost(Self.field, line: line, column: column) }

    /// The issue's drag, to the left and to the right: one line down, on the column the same
    /// drag along the line ends on. It stayed on line 3 at both paces.
    func testASlantDownReachesALineTheHostHasNotShown() {
        for pace in paces {
            for dx: CGFloat in [-60, 60] {
                let along = play(drag(dx, 0), every: 1.0 / 60, on: host(), pace: pace)
                XCTAssertTrue(along.hasPrefix("3:"), "\(pace), \(dx) pt along: \(along)")
                let slant = play(drag(dx, 30), every: 1.0 / 60, on: host(), pace: pace)
                XCTAssertEqual(slant.first, "4", "\(pace), \(dx) pt along and 30 down: \(slant)")
                XCTAssertEqual(column(slant), column(along), accuracy: 1, "\(pace), \(dx) pt: the column")
            }
        }
    }

    /// Drift is not a slant: along a line with the finger sinking a little, slowly or in a
    /// flick, there and back, or shaking by a point, the cursor stays on its line.
    func testADragAlongALineThatDriftsDownStaysOnIt() {
        struct Drift {
            let name: String
            let points: [CGPoint]
            let step: TimeInterval
        }
        let drifts = [
            Drift(name: "80 along, 8 down", points: drag(-80, 8), step: 1.0 / 60),
            Drift(name: "80 along, 12 down", points: drag(-80, 12), step: 1.0 / 60),
            Drift(name: "80 along, 20 down", points: drag(-80, 20), step: 1.0 / 60),
            Drift(name: "80 along, 8 down, a flick", points: drag(-80, 8, moves: 10), step: 0.008),
            Drift(name: "there and back, 26 down", points: drag(-80, 13) + drag(80, 13).map { CGPoint(x: $0.x - 80, y: $0.y + 13) }, step: 1.0 / 60),
            Drift(name: "100 along, 25 down, shaking", points: drag(-100, 25, moves: 100).enumerated().map {
                CGPoint(x: $1.x, y: $1.y + ($0 % 2 == 0 ? 1 : 0))
            }, step: 1.0 / 120)
        ]
        for pace in paces {
            for drift in drifts {
                let place = play(drift.points, every: drift.step, on: host(), pace: pace)
                XCTAssertEqual(place.first, "3", "\(pace), \(drift.name): \(place)")
            }
        }
    }

    /// `first`, then `second` from where it ends.
    private func then(_ first: [CGPoint], _ second: [CGPoint]) -> [CGPoint] {
        let end = first.last ?? .zero
        return first + second.map { CGPoint(x: end.x + $0.x, y: end.y + $0.y) }
    }

    /// Along a line and back within the path's eight samples, sinking by a quarter of the way
    /// (PR #1445's review): the way back does not cancel the way there, so it is drift.
    func testAQuickWayBackThatDriftsDownStaysOnItsLine() {
        for pace in paces {
            for side: CGFloat in [-1, 1] {
                let points = then(drag(side * 60, 15, moves: 4), drag(side * -30, 7.5, moves: 2))
                let place = play(points, every: 1.0 / 120, on: host(), pace: pace)
                XCTAssertEqual(place.first, "3", "\(pace), side \(side): \(place)")
            }
        }
    }

    /// A way back too short for a turn (PR #1445's second review): 52 pt along, then 3 pt back,
    /// each sinking by 0.39 of its way, is drift.
    func testAShortWayBackThatDriftsDownStaysOnItsLine() {
        for pace in paces {
            for side: CGFloat in [-1, 1] {
                let points = then(drag(side * 52, 20.28, moves: 4), drag(side * -3, 1.17, moves: 1))
                let place = play(points, every: 1.0 / 60, on: host(), pace: pace)
                XCTAssertEqual(place.first, "3", "\(pace), side \(side): \(place)")
            }
        }
    }

    /// 40 pt along, a rest with the finger down, then the issue's slant (PR #1445's review): the
    /// slant is read from the rest, not from where the trackpad started.
    func testASlantDownAfterARestReachesTheNextLine() {
        for pace in paces {
            for (side, column) in [(CGFloat(-1), 20), (1, 5)] {
                func end(_ down: CGFloat) -> String {
                    play(then(drag(side * 40, 0, moves: 20), drag(side * 60, down)), every: 1.0 / 60, restAfter: 20, on: host(column: column), pace: pace)
                }
                let along = end(0), slant = end(30)
                XCTAssertEqual(along.first, "3", "\(pace), side \(side), along: \(along)")
                XCTAssertEqual(slant.first, "4", "\(pace), side \(side), slant: \(slant)")
                XCTAssertEqual(self.column(slant), self.column(along), accuracy: 1, "\(pace), side \(side): the column")
            }
        }
    }

    /// A drag that drifted almost to the line below, a rest, then the finger settling by 3 pt:
    /// still drift, and the cursor stays on its line.
    func testAFingerSettlingAfterARestStaysOnItsLine() {
        for pace in paces {
            for side: CGFloat in [-1, 1] {
                let points = then(drag(side * 80, 20), drag(side * 6, 3, moves: 3))
                let place = play(points, every: 1.0 / 60, restAfter: 30, on: host(), pace: pace)
                XCTAssertEqual(place.first, "3", "\(pace), side \(side): \(place)")
            }
        }
    }

    /// The same after a drag just under the slope (PR #1445's third review): 52 pt along with
    /// 20.28 down, a rest, then 5 pt along and 3 down in one move.
    func testASmallSlantAfterDriftAndARestStaysOnItsLine() {
        for pace in paces {
            for side: CGFloat in [-1, 1] {
                let points = then(drag(side * 52, 20.28, moves: 4), drag(side * 5, 3, moves: 1))
                let place = play(points, every: 1.0 / 60, restAfter: 4, on: host(), pace: pace)
                XCTAssertEqual(place.first, "3", "\(pace), side \(side): \(place)")
            }
        }
    }

    /// A finger back at its first height before a rest has still moved (PR #1445's fourth review):
    /// 11 pt straight down, 1 pt up eleven times, a rest, then 15 pt along and 8 down. That rest is
    /// not the hold of the space bar, so 8 pt down is too little for a slant.
    func testARestBackAtTheFirstHeightIsStillARest() {
        for pace in paces {
            for side: CGFloat in [-1, 1] {
                let points = then(then(drag(0, 11, moves: 1), drag(0, -11, moves: 11)), drag(side * 15, 8, moves: 1))
                let place = play(points, every: 0.049, restAfter: 12, on: host(), pace: pace)
                XCTAssertEqual(place.first, "3", "\(pace), side \(side): \(place)")
            }
        }
    }

    /// On the text's last line there is nothing below: the host ignores the step past the end,
    /// and the cursor ends where the same drag along the line does.
    func testASlantDownOnTheLastLineStaysOnIt() {
        for pace in paces {
            let along = play(drag(-60, 0), every: 1.0 / 60, on: host(line: 5), pace: pace)
            let slant = play(drag(-60, 30), every: 1.0 / 60, on: host(line: 5), pace: pace)
            XCTAssertEqual(slant.first, "5", "\(pace): \(slant)")
            XCTAssertEqual(column(slant), column(along), accuracy: 1, "\(pace): the column")
        }
    }

    /// Straight down and up still go one line, on the same column.
    func testStraightDownAndUpGoOneLine() {
        for pace in paces {
            XCTAssertEqual(play(drag(0, 30), every: 1.0 / 60, on: host(), pace: pace), "4:13", "\(pace), down")
            XCTAssertEqual(play(drag(0, -25), every: 1.0 / 60, on: host(), pace: pace), "2:13", "\(pace), up")
        }
    }
}
