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
    /// `edgeTimeout`, and the lift. Returns where the caret ends.
    private func play(_ points: [CGPoint], every step: TimeInterval, on host: LineHost, pace: TrackpadCursor.Pace, wrapWidth: CGFloat = 716) -> String {
        let shown = host.context
        let state = TrackpadCursor.State(before: shown.before, after: shown.after, wrapWidth: wrapWidth, lineHeight: 20.3, width: width)
        var gesture = TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: pace)
        var time = 0.8
        for point in points {
            time += step
            host.move(by: gesture.move(to: point, at: time, context: { host.context }, width: width))
        }
        for look in [0.03, TrackpadCursor.edgeTimeout + 0.02] {
            host.move(by: gesture.refresh(at: time + look, context: { host.context }, width: width))
        }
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
