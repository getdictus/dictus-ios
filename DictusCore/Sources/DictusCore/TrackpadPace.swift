// DictusCore/Sources/DictusCore/TrackpadPace.swift
// How far the space-bar trackpad takes a finger's travel: develop's pace or Apple's (#1279).
import CoreGraphics
import Foundation

extension TrackpadCursor {

    /// How a gesture reads the finger's speed and turns its travel into the point's (#1279).
    ///
    /// WHY two: Apple's pace is an experiment behind « Trackpad : vitesse d'Apple »
    /// (`KeyboardFeatureSettings.isTrackpadApplePaceEffective`), off by default, and off the
    /// trackpad must move exactly as develop does. `.hex` is develop's code path, untouched.
    public enum Pace: Equatable, Sendable {
        /// develop's, Hex's port (#1028): `speed(along:)` and `gain(speed:)` on both axes.
        case hex
        /// Apple's, as the #950 study measured it on the simulator with XCTest's drags
        /// (`docs/research/950-spacebar-trackpad`, §1.1 to §1.3): the speed read from the
        /// finger's moves alone (`pacedSpeed(along:)`), along a line `applePaceGain(speed:)`,
        /// up and down develop's `gain(speed:)`, damped on a drag mostly along a line
        /// (`travel(dx:dy:speed:along:)`).
        case apple
    }

    // MARK: - Apple's pace: the speed

    /// The finger's speed (points a second) as `speed(along:)` reads it, except across a rest:
    /// a gap longer than `restGap` between two samples is the finger held still, so the move
    /// that ends it took one `motionFrame`, not the whole gap.
    ///
    /// WHY (the #1279 trace): the trackpad starts with the finger still, at its touch-down
    /// time. The first move came 716 ms later, so it read 7 to 47 pt/s and went at gain 1 —
    /// at 2,000 pt/s that first move is 34 of the drag's 80 pt. A moving finger reports every
    /// frame, so a longer gap can only be a finger at rest.
    public static func pacedSpeed(along path: [Sample]) -> CGFloat {
        guard let last = path.last, path.count > 1 else { return 0 }
        var first = path.count - 2
        while first > 0, last.time - path[first - 1].time <= speedWindow { first -= 1 }
        var distance: CGFloat = 0
        var duration: TimeInterval = 0
        for i in (first + 1)..<path.count {
            let dx = path[i].point.x - path[i - 1].point.x, dy = path[i].point.y - path[i - 1].point.y
            distance += (dx * dx + dy * dy).squareRoot()
            let gap = path[i].time - path[i - 1].time
            duration += gap > restGap ? motionFrame : gap
        }
        return distance / max(duration, 1.0 / 120)
    }

    /// Longer than this between two samples, the finger was still: three 60 Hz frames.
    public static let restGap: TimeInterval = 0.05

    /// The longest a moving finger goes between two samples: a 60 Hz frame. ProMotion screens
    /// report at 120 Hz and their coalesced touches faster still.
    public static let motionFrame: TimeInterval = 1.0 / 60

    // MARK: - Apple's pace: the gain

    /// How far the point goes per point of finger travel at `speed`, at Apple's pace: through
    /// `applePaceCurve`, straight between its points, `maxGain` past its last.
    ///
    /// WHY not `gain(speed:)`: on the #950 study's script (80 pt right at 150 / 400 / 1,000 /
    /// 2,000 pt/s, the same XCTest drags for both keyboards) Apple's keyboard moved 12 / 19 /
    /// 27 / 34 characters of the body font, 98 / 149 / 214 / 270 pt: 1.22, 1.86, 2.67 and
    /// 3.37 times the finger. Hex's formula, read from another tool, gives 1.12, 1.38, 2.0 and
    /// 2.6, so even with the speed read right it stopped at 11 / 13 / 20 / 25.
    public static func applePaceGain(speed: CGFloat) -> CGFloat {
        let curve = applePaceCurve
        guard let first = curve.first, speed > first.speed else { return 1 }
        for (low, high) in zip(curve, curve.dropFirst()) where speed <= high.speed {
            return low.gain + (high.gain - low.gain) * (speed - low.speed) / (high.speed - low.speed)
        }
        return maxGain
    }

    /// The points `applePaceGain(speed:)` goes through, slowest first. Its middle points are
    /// Apple's measured gains, nudged up by a few hundredths: the gain each drag reads is a
    /// little under its nominal speed's at the drag's last, partial frame. Under 60 pt/s the
    /// finger's own travel, as develop's slow drags already land on Apple's character
    /// (§1.1); 4 times from 2,800 pt/s, develop's `maxGain`.
    public static let applePaceCurve: [(speed: CGFloat, gain: CGFloat)] = [
        (60, 1), (160, 1.22), (400, 1.9), (1000, 2.75), (2000, 3.45), (2800, maxGain)
    ]

    // MARK: - Apple's pace: up and down along a line

    /// A finger going mostly along a line, `dy` no more than two thirds of `dx`: under about
    /// 34°.
    public static func isMostlyAlong(dx: CGFloat, dy: CGFloat) -> Bool {
        dx != 0 && abs(dy) * 3 <= abs(dx) * 2
    }

    /// The share of the finger's up-and-down travel a drag mostly along a line passes on,
    /// with no gain.
    public static let slantDamping: CGFloat = 0.5

    /// The point's travel for the finger's `dx`, `dy` at `speed`: along a line at
    /// `applePaceGain(speed:)`, up and down at develop's `gain(speed:)`, or at `slantDamping`
    /// with no gain when the finger is going mostly along a line (`along`, `isMostlyAlong`).
    ///
    /// WHY two curves: the study measured Apple's speed along a line only (§1.2). Up and down,
    /// develop's gain already landed on Apple's line (§1.1's 45 and 25 pt, §1.3's 60 pt at
    /// 150 pt/s); Apple's steeper curve took that 60 pt up two rows past Apple's (the #1279
    /// simulator run).
    ///
    /// WHY the damping (§1.1): a slow 60 × 30 pt drag up-left moved Apple's caret one line and
    /// develop's two. Develop's point starts mid-row and a 20.3 pt line put that line 30.4 pt
    /// up, which gain 1.03 crossed by half a point. At speed it is worse: 80 pt right with a
    /// 10 pt drift goes 26 pt up at gain 2.6, a line. Damping keeps a drag along its line, as
    /// on Apple's; a slant steeper than 34° keeps its gain up and down, as Hex measured on
    /// Apple's (40 pt right and up in 57 ms went four lines up, Hex #2219).
    public static func travel(dx: CGFloat, dy: CGFloat, speed: CGFloat, along: Bool) -> CGVector {
        travel(dx: dx, dy: dy, gains: paceGains(speed: speed, along: along))
    }

    /// The finger's `dx`, `dy` times `gains`: the point's travel.
    static func travel(dx: CGFloat, dy: CGFloat, gains: (x: CGFloat, y: CGFloat)) -> CGVector {
        CGVector(dx: dx * gains.x, dy: dy * gains.y)
    }

    /// The multipliers `travel(dx:dy:speed:along:)` applies at Apple's pace: along a line
    /// (`x`) and up and down (`y`), the damping included. `Gesture` keeps the ones it moved by,
    /// so the Debug trace shows what the move used, not a copy of the rule.
    public static func paceGains(speed: CGFloat, along: Bool) -> (x: CGFloat, y: CGFloat) {
        (applePaceGain(speed: speed), along ? slantDamping : gain(speed: speed))
    }

    /// Whether the finger went mostly along a line over its current leg (`legStart(of:)`: its
    /// last moves since it turned back along the line, the path starting afresh after a rest),
    /// or by this move alone at the gesture's first. A sustained move up or down at the
    /// path's end (`steepRunStart(of:)`) is a leg of its own.
    static func isMostlyAlong(_ path: [Sample], dx: CGFloat, dy: CGFloat) -> Bool {
        guard path.count > 1, let last = path.last else { return isMostlyAlong(dx: dx, dy: dy) }
        let first = path[steepRunStart(of: path) ?? legStart(of: path)]
        return isMostlyAlong(dx: last.point.x - first.point.x, dy: last.point.y - first.point.y)
    }

    /// How many steep moves in a row, and how far up or down in points they must go past,
    /// make a move up or down of its own rather than drift: 10 pt, the drift a drag along a
    /// line keeps on its row (`testAFastDragAlongALineStaysOnIt`).
    static let steepRun = (moves: 2, travel: CGFloat(10))

    /// Where the path's last run of steep moves starts (each one steeper than
    /// `isMostlyAlong(dx:dy:)`'s 34°), when it holds `steepRun` moves or more and goes
    /// more than `steepRun.travel` up or down; otherwise nil.
    ///
    /// WHY (PR #1282's fourth review): the finger can go straight up from a drag along a line
    /// with no rest and no turn sideways. 60 pt right, then 16 pt up at 120 Hz read as one leg,
    /// 30 pt across for 16 up, along a line: the 16 pt went up at half, 8 pt, short of the
    /// line 10 pt above. Drift stays damped: the reviews' drift came in one steep move
    /// (1 pt back and 5 up, 1 pt and 8 up), not two.
    ///
    /// WHY past 10 pt (PR #1282's fifth review): the same drift split across samples, 25 pt
    /// right twice then 4 pt up twice, made a run of two steep moves and 8 pt. Its second
    /// 4 pt took about 2.2 times, 10.8 pt in all, onto the row above, where the 8 pt in one
    /// sample stayed damped. Drift up to 10 pt stays damped however it is split; the 16 pt
    /// move up still changes row.
    static func steepRunStart(of path: [Sample]) -> Int? {
        var start = path.count - 1
        var moves = 0
        while start > 0 {
            let dx = path[start].point.x - path[start - 1].point.x
            let dy = path[start].point.y - path[start - 1].point.y
            // A still sample is no move: it neither ends the run nor counts in it.
            if dx != 0 || dy != 0 {
                guard !isMostlyAlong(dx: dx, dy: dy) else { break }
                moves += 1
            }
            start -= 1
        }
        guard let last = path.last, moves >= steepRun.moves,
              abs(last.point.y - path[start].point.y) > steepRun.travel else { return nil }
        return start
    }

    /// How far the finger must come back along the line from its leg's farthest point, in
    /// points, for the turn to start a new leg. Under it, a move back is jitter.
    static let minimumTurn: CGFloat = 4

    /// Where the finger's current leg starts in `path`: the farthest point sideways before
    /// the finger last came back along the line by `minimumTurn` or more, or the path's
    /// first. Each leg runs from one such turn to the next (a zigzag with a threshold).
    ///
    /// WHY (PR #1282's review): the path's two ends cancel out on a drag that goes and comes
    /// back. 20 pt right twice, 20 pt back, then 20 pt back with 5 pt of drift ends where it
    /// started, so it read as straight up and took the drift at full gain, 14 pt, off a 20 pt
    /// row. The leg since the turn (40 pt back, 5 pt up) is mostly along a line. The speed
    /// still reads the whole path.
    ///
    /// WHY the threshold, measured from the farthest point (PR #1282's second and third
    /// reviews): a thumb going right shakes back a point now and then. Taken as a turn, the
    /// leg held that one move, 1 pt back and 5 pt up, read it steep and took the drift at
    /// full gain. Summing the shakes' steps was no better: four 1 pt steps back and forth
    /// made 4 pt while the finger stayed in a 1 pt band. The distance from the farthest point
    /// is signed, so shakes never add up.
    static func legStart(of path: [Sample]) -> Int {
        guard let first = path.first else { return 0 }
        var start = 0
        var farthest = 0
        var direction: CGFloat = 0
        for index in path.indices.dropFirst() {
            let x = path[index].point.x
            if direction == 0 {
                // The first leg takes its direction once it has gone `minimumTurn` sideways.
                if abs(x - first.point.x) >= minimumTurn {
                    direction = x > first.point.x ? 1 : -1
                    farthest = index
                }
            } else if (x - path[farthest].point.x) * direction > 0 {
                farthest = index
            } else if (path[farthest].point.x - x) * direction >= minimumTurn {
                start = farthest
                farthest = index
                direction = -direction
            }
        }
        return start
    }
}
