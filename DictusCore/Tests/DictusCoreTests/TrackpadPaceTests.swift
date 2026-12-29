import CoreGraphics
import XCTest
@testable import DictusCore

/// The space-bar trackpad at Apple's pace (#1279), behind « Trackpad : vitesse d'Apple »:
/// off, the trackpad moves as develop's did, but for the slant down (#1404); on, it reads the finger's speed from its moves
/// alone and goes as far as Apple's on the #950 study's script, and a drag along a line stays
/// on it.
final class TrackpadPaceTests: XCTestCase {

    // MARK: - Off: develop's trackpad, to the move

    /// `Gesture.move` as develop has it (`aba21d0b`, #1028), copied here word for word on the
    /// `State` it drives, so a change to the `.hex` path shows up as a difference. `slants` adds
    /// the one thing that changed since, a slant down onto a line not shown yet (#1404).
    private struct DevelopGesture {
        var state: TrackpadCursor.State
        var path: [TrackpadCursor.Sample]
        let slants: Bool
        var along: CGFloat = 0
        var originY: CGFloat = 0
        var rested = false
        var hasMoved = false

        mutating func move(to point: CGPoint, at time: TimeInterval, context: () -> (before: String, after: String), width: (Character) -> CGFloat) -> Int {
            let last = path.last ?? TrackpadCursor.Sample(time: time, point: point)
            let sample = TrackpadCursor.Sample(time: time, point: point)
            path = time > last.time ? path.suffix(7) + [sample] : [sample]
            let gain = TrackpadCursor.gain(speed: TrackpadCursor.speed(along: path))
            let dx = point.x - last.point.x, dy = point.y - last.point.y
            let vertical = path.count > 1 ? TrackpadCursor.isVertical(path) : abs(dy) > abs(dx)
            // Every gesture here starts at zero.
            if time - last.time > 0.1, hasMoved { (originY, along, rested) = (last.point.y, 0, true) }
            hasMoved = hasMoved || dx != 0 || dy != 0
            along += abs(dx)
            let slanted = slants && TrackpadCursor.isSlantedDown(path)
                && point.y - originY > (rested ? 10 : 0) && TrackpadCursor.isSlantedDown(dx: along, dy: point.y - originY, rounding: 1)
            var offset = state.move(by: CGVector(dx: dx * gain, dy: dy * gain), at: time, vertical: vertical, slantMargin: slanted ? state.layout.lineHeight / 2 : nil)
            if state.nearsEdge {
                let shown = context()
                if state.catchUp(before: shown.before, after: shown.after, width: width, keepingX: vertical) {
                    offset += state.settle(at: time)
                }
            }
            return offset
        }

        mutating func refresh(at time: TimeInterval, context: () -> (before: String, after: String), width: (Character) -> CGFloat) -> Int {
            if state.nearsEdge {
                let shown = context()
                let vertical = path.count > 1 && TrackpadCursor.isVertical(path)
                state.catchUp(before: shown.before, after: shown.after, width: width, keepingX: vertical)
            }
            return state.settle(at: time)
        }
    }

    /// A field that shares 40 characters either side of its cursor, as a host shares a window
    /// of its text, and follows the trackpad's moves at once.
    private struct Host {
        let text: [Character]
        var caret: Int

        var context: (before: String, after: String) {
            (String(text[max(0, caret - 40)..<caret]), String(text[caret..<min(text.count, caret + 40)]))
        }

        mutating func move(by offset: Int) {
            caret = min(max(0, caret + offset), text.count)
        }
    }

    /// A fixed-seed generator, so a failure replays.
    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state
        }
    }

    private let widths: (Character) -> CGFloat = { $0 == "m" || $0 == "w" ? 13 : $0 == "i" || $0 == "l" ? 4 : 8 }

    /// Two hundred random gestures, each played through develop's move, with the slant down's
    /// rule added (#1404), and through `Gesture`
    /// with the switch off (`pace` left out, and `.hex` given): the same offset at every move,
    /// refresh and lift, and the same cursor and point. Holds, rests, 60 and 120 Hz, samples at the
    /// same time, flicks, slants, and drags past the text the host shares are all in them.
    func testWithTheSwitchOffTheTrackpadMovesAsDevelopButForTheSlantDown() {
        replayRandomGestures(slants: true) { speed, random in
            CGVector(dx: CGFloat.random(in: -1...1, using: &random) * speed, dy: CGFloat.random(in: -1...1, using: &random) * speed * 0.6)
        }
    }

    /// The slant down (#1404) changes nothing else: gestures that go up, straight or slanted,
    /// and ones along a line that sink by up to a fifth of their way, move exactly as before it.
    func testUpAndAlongALineTheSlantRuleChangesNothing() {
        replayRandomGestures(slants: false) { speed, random in
            CGVector(dx: CGFloat.random(in: -1...1, using: &random) * speed, dy: CGFloat.random(in: -1...0, using: &random) * speed * 0.6)
        }
        for side: CGFloat in [-1, 1] {
            replayRandomGestures(slants: false) { speed, random in
                let along = CGFloat.random(in: 0...1, using: &random) * speed
                return CGVector(dx: side * along, dy: along * CGFloat.random(in: 0...0.2, using: &random))
            }
        }
    }

    private func replayRandomGestures(slants: Bool, _ travel: (CGFloat, inout Seeded) -> CGVector) {
        let lines = ["Première ligne du texte.", "Deuxième ligne, un peu plus longue que la première, assez pour passer à la ligne.",
                     "Troisième ligne.", "", "Quatrième ligne, la dernière du champ de test, avec des mmm et des iii."]
        let text = Array(String(repeating: lines.joined(separator: "\n") + "\n", count: 3))
        var random = Seeded(state: 1279)
        for run in 0..<200 {
            let caret = Int.random(in: 0...text.count, using: &random)
            var hosts = [Host(text: text, caret: caret), Host(text: text, caret: caret), Host(text: text, caret: caret)]
            let shown = hosts[0].context
            let start = TrackpadCursor.State(before: shown.before, after: shown.after, wrapWidth: 360, lineHeight: 20.3, width: widths)
            var develop = DevelopGesture(state: start, path: [TrackpadCursor.Sample(time: 0, point: .zero)], slants: slants)
            var omitted = TrackpadCursor.Gesture(state: start, at: .zero, time: 0)
            var hex = TrackpadCursor.Gesture(state: start, at: .zero, time: 0, pace: .hex)
            var time: TimeInterval = Double.random(in: 0...0.8, using: &random)
            var point = CGPoint.zero
            for step in 0..<Int.random(in: 1...60, using: &random) {
                let frame = [1.0 / 120, 1.0 / 60, 0, 0.004, 1.0 / 120, 1.0 / 60, 0.004, 0.2][Int.random(in: 0...7, using: &random)]
                time += step == 0 ? 0 : frame
                let speed = CGFloat([0.5, 3, 8, 20, 40][Int.random(in: 0...4, using: &random)])
                let moved = travel(speed, &random)
                point.x += moved.dx
                point.y += moved.dy
                var offsets: [Int] = []
                offsets.append(develop.move(to: point, at: time, context: { hosts[0].context }, width: widths))
                offsets.append(omitted.move(to: point, at: time, context: { hosts[1].context }, width: widths))
                offsets.append(hex.move(to: point, at: time, context: { hosts[2].context }, width: widths))
                if Int.random(in: 0...3, using: &random) == 0 {
                    let later = time + 0.03
                    offsets[0] += develop.refresh(at: later, context: { hosts[0].context }, width: widths)
                    offsets[1] += omitted.refresh(at: later, context: { hosts[1].context }, width: widths)
                    offsets[2] += hex.refresh(at: later, context: { hosts[2].context }, width: widths)
                }
                XCTAssertEqual(offsets[1], offsets[0], "run \(run), step \(step): pace left out")
                XCTAssertEqual(offsets[2], offsets[0], "run \(run), step \(step): .hex")
                for i in hosts.indices { hosts[i].move(by: offsets[i]) }
            }
            let lift = develop.state.settle(at: time + 0.2, lifting: true)
            XCTAssertEqual(omitted.lift(at: time + 0.2), lift, "run \(run): lift")
            XCTAssertEqual(hex.lift(at: time + 0.2), lift, "run \(run): lift, .hex")
            XCTAssertEqual(omitted.state.cursor, develop.state.cursor, "run \(run)")
            XCTAssertEqual(omitted.state.point, develop.state.point, "run \(run)")
            XCTAssertEqual(hex.state.cursor, develop.state.cursor, "run \(run)")
            XCTAssertEqual(hex.path, develop.path, "run \(run)")
        }
    }

    /// The keyboard's default is develop's pace, as long as the switch is off.
    func testTheGestureGoesAtDevelopsPaceUnlessTold() {
        let state = TrackpadCursor.State(before: "abc", after: "", wrapWidth: 300, lineHeight: 20, width: { _ in 10 })
        XCTAssertEqual(TrackpadCursor.Gesture(state: state, at: .zero, time: 0).pace, .hex)
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.trackpadApplePace)
    }

    // MARK: - The switch

    /// Off by default everywhere. Turned on, it acts in Debug and TestFlight builds; the App
    /// Store build reads its default (off) whatever is stored (`ExperimentsMenu.value`, #1203).
    func testTheSwitchIsOffByDefaultOnEveryBuild() throws {
        let suite = "dictus.tests.trackpadApplePace"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        defer { store.removePersistentDomain(forName: suite) }
        let builds: [(name: String, channel: BuildChannel, configuration: BuildConfiguration)] = [
            ("Debug", .testBuild, .debug),
            ("TestFlight", .testBuild, .release),
            ("App Store", .appStore, .release),
        ]
        for build in builds {
            let settings = KeyboardFeatureSettings(store: store, channel: build.channel, configuration: build.configuration)
            XCTAssertFalse(settings.isTrackpadApplePaceEffective, "\(build.name), never touched")
        }
        KeyboardFeatureSettings(store: store).trackpadApplePace = true
        for build in builds {
            let settings = KeyboardFeatureSettings(store: store, channel: build.channel, configuration: build.configuration)
            XCTAssertTrue(settings.trackpadApplePace, "\(build.name): the choice stays stored")
            XCTAssertEqual(settings.isTrackpadApplePaceEffective, build.name != "App Store", "\(build.name), turned on")
        }
        XCTAssertEqual(SharedKeys.keyboardTrackpadApplePace, "dictus.keyboard.trackpadApplePace")
    }

    // MARK: - The speed (the #1279 trace)

    /// The trace: the trackpad starts at the touch-down time, and the first move came 716 ms
    /// later, 34 pt at 2,000 pt/s. Develop read 47 pt/s, gain 1; Apple's pace reads the move.
    func testTheFirstMoveAfterTheHoldReadsTheFingerNotTheHold() {
        let path = [TrackpadCursor.Sample(time: 0, point: .zero), TrackpadCursor.Sample(time: 0.7161, point: CGPoint(x: 33.7, y: 0))]
        XCTAssertEqual(TrackpadCursor.speed(along: path), 47, accuracy: 1, "develop's")
        XCTAssertEqual(TrackpadCursor.pacedSpeed(along: path), 2022, accuracy: 1, "one 60 Hz frame")
        // A finger moving at 120 Hz reads the same either way.
        let steady = (0...6).map { TrackpadCursor.Sample(time: Double($0) / 120, point: CGPoint(x: CGFloat($0) * 5, y: 0)) }
        XCTAssertEqual(TrackpadCursor.pacedSpeed(along: steady), TrackpadCursor.speed(along: steady))
        XCTAssertEqual(TrackpadCursor.pacedSpeed(along: steady), 600, accuracy: 1)
        // A slow finger after the hold stays slow: 1 pt in its first frame is 60 pt/s.
        let slow = [TrackpadCursor.Sample(time: 0, point: .zero), TrackpadCursor.Sample(time: 0.7, point: CGPoint(x: 1, y: 0))]
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: TrackpadCursor.pacedSpeed(along: slow)), 1, accuracy: 0.001)
    }

    /// A sample at the time of the one before (the trace's lift, two moves at 0 ms) emptied
    /// develop's path, so the move after it read a finger at rest. Apple's pace keeps the path.
    func testASampleAtTheSameTimeKeepsTheSpeed() {
        let state = TrackpadCursor.State(before: "", after: String(repeating: "a", count: 300), wrapWidth: 10_000, lineHeight: 20, width: { _ in 1 })
        var develop = TrackpadCursor.Gesture(state: state, at: .zero, time: 0)
        var apple = TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: .apple)
        for i in 1...4 {
            let point = CGPoint(x: CGFloat(i) * 16.7, y: 0)
            _ = develop.move(to: point, at: Double(i) / 60, context: { ("", "") }, width: { _ in 1 })
            _ = apple.move(to: point, at: Double(i) / 60, context: { ("", "") }, width: { _ in 1 })
        }
        let again = CGPoint(x: 4 * 16.7 + 2, y: 0)
        _ = develop.move(to: again, at: 4.0 / 60, context: { ("", "") }, width: { _ in 1 })
        _ = apple.move(to: again, at: 4.0 / 60, context: { ("", "") }, width: { _ in 1 })
        XCTAssertEqual(develop.path.count, 1, "develop's: emptied")
        XCTAssertEqual(develop.lastGain, 1)
        XCTAssertEqual(apple.path.count, 5, "Apple's pace: the last sample moved")
        XCTAssertEqual(apple.path.last?.point, again)
        XCTAssertGreaterThan(apple.lastGain, 2.5, "still about 1,100 pt/s")
    }

    // MARK: - The gain

    /// Apple's measured gains on the study's script, 1.22, 1.86, 2.67 and 3.37 times the finger
    /// at 150, 400, 1,000 and 2,000 pt/s, with the curve a little above each.
    func testApplesPaceGainFollowsTheStudy() {
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 0), 1)
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 60), 1)
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 160), 1.22, accuracy: 0.001)
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 400), 1.9, accuracy: 0.001)
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 1000), 2.75, accuracy: 0.001)
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 2000), 3.45, accuracy: 0.001)
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 100_000), TrackpadCursor.maxGain)
        // Slow drags stay at develop's: the study's slow moves land on Apple's character.
        XCTAssertEqual(TrackpadCursor.applePaceGain(speed: 83), TrackpadCursor.gain(speed: 83), accuracy: 0.01)
        var previous = TrackpadCursor.applePaceGain(speed: 0)
        for speed in stride(from: CGFloat(5), through: 4000, by: 5) {
            let gain = TrackpadCursor.applePaceGain(speed: speed)
            XCTAssertGreaterThanOrEqual(gain, previous, "at \(speed) pt/s")
            XCTAssertLessThan(gain - previous, 0.02, "no jump at \(speed) pt/s")
            previous = gain
        }
    }

    /// The study's script as XCTest plays it: the space bar held still 0.7 s, then 80 pt right
    /// at a steady speed, one move a 60 Hz frame, the last one partial. On a line of 1 pt
    /// characters, the characters moved are the point's travel.
    private func travel(at speed: CGFloat, pace: TrackpadCursor.Pace) -> Int {
        let text = String(repeating: "a", count: 400)
        let state = TrackpadCursor.State(before: "", after: text, wrapWidth: 10_000, lineHeight: 20, width: { _ in 1 })
        var gesture = TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: pace)
        var moved = 0
        var frame = 1
        while true {
            let x = min(80, speed * CGFloat(frame) / 60)
            moved += gesture.move(to: CGPoint(x: x, y: 0), at: 0.7 + Double(frame) / 60, context: { ("", text) }, width: { _ in 1 })
            if x >= 80 { break }
            frame += 1
        }
        return moved + gesture.lift(at: 0.7 + Double(frame + 6) / 60)
    }

    /// Apple's moved 98, 149, 214 and 270 pt of text (12 / 19 / 27 / 34 characters of the body
    /// font) for those drags: within 15 % at every speed at Apple's pace. Develop's stopped
    /// at 89 / 109 / 143 / 146, which is what the trace measured on the simulator.
    func testTheStudysDragsGoAsFarAsApplesAtApplesPace() {
        for (speed, apple) in [(150, 97.8), (400, 148.8), (1000, 213.7), (2000, 269.7)] as [(CGFloat, Double)] {
            let dictus = Double(travel(at: speed, pace: .apple))
            XCTAssertEqual(dictus, apple, accuracy: apple * 0.15, "\(speed) pt/s at Apple's pace")
            XCTAssertEqual(dictus, apple, accuracy: apple * 0.06, "\(speed) pt/s, the calibration itself")
        }
        for (speed, apple) in [(400, 148.8), (1000, 213.7), (2000, 269.7)] as [(CGFloat, Double)] {
            XCTAssertLessThan(Double(travel(at: speed, pace: .hex)), apple * 0.85, "\(speed) pt/s, develop's falls short")
        }
    }

    // MARK: - Up and down along a line

    /// The study's five rows (the body font's 20.3 pt lines), the cursor at the end of the last.
    private func slant(dx: CGFloat, dy: CGFloat, seconds: TimeInterval, pace: TrackpadCursor.Pace) -> Int {
        let text = "Première ligne du texte.\nDeuxième ligne, un peu plus longue\nque la première.\nTroisième ligne.\nQuatrième ligne, la dernière du champ de test."
        let state = TrackpadCursor.State(before: text, after: "", wrapWidth: 400, lineHeight: 20.287, width: { _ in 8 })
        var gesture = TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: pace)
        let frames = Int((seconds * 60).rounded())
        for frame in 1...frames {
            let f = CGFloat(frame) / CGFloat(frames)
            _ = gesture.move(to: CGPoint(x: dx * f, y: dy * f), at: 0.7 + Double(frame) / 60, context: { (text, "") }, width: { _ in 8 })
        }
        _ = gesture.lift(at: 0.7 + seconds + 0.1)
        return gesture.state.layout.row(of: gesture.state.cursor)
    }

    /// The study's slant, 60 pt left and 30 up in a second: Apple's caret went up one row, from
    /// row 5 to row 4, and develop's two (§1.1). Develop's point starts mid-row, 30.4 pt below
    /// the row 3 line, and its gain of 1.03 crossed it.
    func testTheStudysSlantGoesUpOneRowAsOnApples() {
        XCTAssertEqual(slant(dx: -60, dy: -30, seconds: 1, pace: .apple), 3, "row 4, as Apple's")
        XCTAssertEqual(slant(dx: -60, dy: -30, seconds: 1, pace: .hex), 2, "develop's: row 3")
    }

    /// A fast drag along a line that drifts 10 pt up stays on its line: develop's took the
    /// drift 2.6 times, onto the line above.
    func testAFastDragAlongALineStaysOnIt() {
        XCTAssertEqual(slant(dx: -80, dy: -10, seconds: 0.05, pace: .apple), 4)
        XCTAssertLessThan(slant(dx: -80, dy: -10, seconds: 0.05, pace: .hex), 4)
    }

    /// Eight rows of 80 characters of 4 pt, 20 pt apart, the cursor 10 characters into row 4:
    /// every move these tests make stays off the rows near the known text's edges, where the
    /// trackpad reads the host again (`State.nearsEdge`).
    private struct Rows {
        static let line = String(repeating: "a", count: 80)
        static let before = (Array(repeating: line, count: 4) + [String(line.prefix(10))]).joined(separator: "\n")
        static let after = ([String(line.dropFirst(10))] + Array(repeating: line, count: 3)).joined(separator: "\n")
        static func gesture() -> TrackpadCursor.Gesture {
            let state = TrackpadCursor.State(before: before, after: after, wrapWidth: 1000, lineHeight: 20, width: { _ in 4 })
            return TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: .apple)
        }
        static func move(_ gesture: inout TrackpadCursor.Gesture, to point: CGPoint, at time: TimeInterval) {
            _ = gesture.move(to: point, at: time, context: { (before, after) }, width: { _ in 4 })
        }
    }

    /// A drag along a line, a rest, then straight up: the finger starts afresh, so the move up
    /// is not damped as part of the drag before it (PR #1282's review). 60 pt right in six
    /// 60 Hz moves, 250 ms still, then 16 pt up in four, from the middle of a 20 pt row (`Rows`): 19 pt
    /// at develop's gain for 240 pt/s, one row up. Kept in the old path, the rest still read
    /// as along a line and passed on 8 pt, short of the line 10 pt above.
    func testAMoveUpAfterARestIsNotTakenForTheDragBeforeIt() {
        var gesture = Rows.gesture()
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4)
        var time = 0.7
        for step in 1...6 {
            time += 1.0 / 60
            Rows.move(&gesture, to: CGPoint(x: CGFloat(step) * 10, y: 0), at: time)
        }
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4, "along its row")
        time += 0.25
        for step in 1...4 {
            if step > 1 { time += 1.0 / 60 }
            Rows.move(&gesture, to: CGPoint(x: 60, y: -CGFloat(step) * 4), at: time)
        }
        _ = gesture.lift(at: time + 0.1)
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 3, "one row up after the rest")
    }

    /// A drag along a line, then straight up with no rest and no turn sideways: the move up
    /// reads as its own (PR #1282's fourth review). At 120 Hz from the middle of a 20 pt row
    /// (`Rows`), 60 pt right in six moves, then 16 pt up in four. Read with the drag before
    /// it, the leg was 30 pt across for 16 up, along a line, so the 16 pt went up at half,
    /// 8 pt, short of the line 10 pt above.
    func testAMoveStraightUpWithNoRestChangesRow() {
        var gesture = Rows.gesture()
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4)
        let points = (1...6).map { CGPoint(x: CGFloat($0) * 10, y: 0) }
            + (1...4).map { CGPoint(x: 60, y: -CGFloat($0) * 4) }
        for (i, point) in points.enumerated() {
            Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
        }
        _ = gesture.lift(at: 0.7 + 0.2)
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 3, "one row up")
    }

    /// A clear move up changes row the same way whether its middle sample arrived or not (PR
    /// #1282's eighth review): from the middle of a 20 pt row (`Rows`), (25, 0), (50, 0), then
    /// (50, -16) 1/60 s later, alone or after (50, -8) halfway. Alone, it was one steep move,
    /// taken for drift: 8 pt up, short of the row 10 pt above. At full gain from its start it
    /// would go 38 pt, two rows up. The 10 pt of drift are damped and the 6 pt past them are
    /// not, in one sample or two: the same point, one row up.
    func testAMoveUpChangesRowInOneSampleOrTwo() {
        let start = [(CGPoint(x: 25, y: 0), 0.7), (CGPoint(x: 50, y: 0), 0.7 + 1.0 / 120)]
        let end = (CGPoint(x: 50, y: -16), 0.7 + 3.0 / 120)
        let ways = [("one sample", start + [end]), ("two samples", start + [(CGPoint(x: 50, y: -8), 0.7 + 2.0 / 120), end])]
        var heights: [CGFloat] = []
        for (name, samples) in ways {
            var gesture = Rows.gesture()
            XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4)
            for (point, time) in samples { Rows.move(&gesture, to: point, at: time) }
            heights.append(gesture.state.point.y)
            _ = gesture.lift(at: 0.7 + 0.1)
            XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 3, "\(name): one row up")
        }
        XCTAssertEqual(heights[0], heights[1], accuracy: 0.001, "the same way up")
    }

    /// Drift split across samples stays drift (PR #1282's fifth review): at 120 Hz from the
    /// middle of a 20 pt row (`Rows`), (25, 0), (50, 0), (50, -4), (50, -8). Two steep moves
    /// and 8 pt up made a move up of its own, so the second 4 pt took about 2.2 times, 10.8 pt
    /// in all, onto the row above; in one sample the same 8 pt stayed damped. Up to 10 pt
    /// (the documented drift), split or not, the drag stays on its row.
    func testDriftSplitAcrossSamplesStaysDamped() {
        for drift: CGFloat in [8, 10] {
            var gesture = Rows.gesture()
            XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4)
            let points = [
                CGPoint(x: 25, y: 0), CGPoint(x: 50, y: 0),
                CGPoint(x: 50, y: -drift / 2), CGPoint(x: 50, y: -drift)
            ]
            for (i, point) in points.enumerated() {
                Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
            }
            XCTAssertEqual(gesture.lastVerticalGain, TrackpadCursor.slantDamping, "\(drift) pt: the drift is damped")
            _ = gesture.lift(at: 0.7 + 0.1)
            XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4, "\(drift) pt: still on its row")
        }
    }

    /// Drift stays drift when the drag before it has left the path's eight samples (PR #1282's
    /// sixth review): at 120 Hz from the middle of a 20 pt row (`Rows`), 50 pt right in two
    /// moves, eight moves of 0.125 pt up, then 9 pt more. The path by then held the way up
    /// alone, so the 9 pt read as steep and went at full gain, though the drift is 10 pt in all.
    func testSlowDriftStaysDampedOnceTheDragHasLeftThePath() {
        var gesture = Rows.gesture()
        let points = [CGPoint(x: 25, y: 0), CGPoint(x: 50, y: 0)]
            + (1...8).map { CGPoint(x: 50, y: -CGFloat($0) * 0.125) } + [CGPoint(x: 50, y: -10)]
        for (i, point) in points.enumerated() {
            Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
            XCTAssertEqual(gesture.lastVerticalGain, TrackpadCursor.slantDamping, "move \(i): the drift is damped")
        }
        _ = gesture.lift(at: 0.7 + 0.2)
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4, "still on its row")
    }

    /// Once a move up has gone past the drift, coming back down is no drift either: 50 pt
    /// right, 40 pt up in ten moves, 40 pt down in ten, all undamped after the first 10 pt up. Move
    /// 4 crosses them, from 8 to 12 pt: half of it is still drift.
    func testComingBackFromAMoveUpIsNotDamped() {
        var gesture = Rows.gesture()
        let ups = (1...10).map { CGPoint(x: 50, y: -CGFloat($0) * 4) }
        let points = [CGPoint(x: 25, y: 0), CGPoint(x: 50, y: 0)] + ups + ups.dropLast().reversed() + [CGPoint(x: 50, y: 0)]
        for (i, point) in points.enumerated() {
            Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
            if i == 4 {
                let halfDrift = 0.5 * (TrackpadCursor.slantDamping + TrackpadCursor.gain(speed: gesture.lastSpeed))
                XCTAssertEqual(gesture.lastVerticalGain, halfDrift, accuracy: 0.001, "the move across 10 pt")
            }
            if i >= 5 { XCTAssertGreaterThanOrEqual(gesture.lastVerticalGain, 1, "move \(i)") }
        }
    }

    /// A short way back from a move up is no drift, even while the drag along the line before it
    /// is still among the last eight samples (PR #1282's seventh review): at 120 Hz, 50 pt right,
    /// 12 pt up in two moves, then back down to 8, 4 and 0 pt. Back under 10 pt, the path read
    /// along the line again, and the way down went at half.
    func testAShortWayBackFromAMoveUpIsNotDamped() {
        var gesture = Rows.gesture()
        let heights: [CGFloat] = [6, 12, 8, 8, 4, 0]
        let points = [CGPoint(x: 25, y: 0), CGPoint(x: 50, y: 0)] + heights.map { CGPoint(x: 50, y: -$0) }
        for (i, point) in points.enumerated() {
            Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
            if i >= 3 { XCTAssertGreaterThanOrEqual(gesture.lastVerticalGain, 1, "move \(i)") }
        }
    }

    /// A drag that goes and comes back along its line stays on it (PR #1282's review): at
    /// 120 Hz from the middle of a 20 pt row (`Rows`), (0, 0) to (20, 0), (40, 0), (20, 0),
    /// then (0, -5). The path's two ends cancel out, so they read straight up and took the
    /// 5 pt of drift at full gain, 14 pt, onto the row above; the leg since the turn is along
    /// the line and damps it.
    func testTheRowDoesNotChangeOnTheWayBack() {
        var gesture = Rows.gesture()
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4)
        let points = [CGPoint(x: 20, y: 0), CGPoint(x: 40, y: 0), CGPoint(x: 20, y: 0), CGPoint(x: 0, y: -5)]
        for (i, point) in points.enumerated() {
            Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
        }
        XCTAssertEqual(gesture.lastVerticalGain, TrackpadCursor.slantDamping, "the drift is damped")
        _ = gesture.lift(at: 0.7 + 0.1)
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4, "still on its row")
    }

    /// A 1 pt jitter back along the line is not a turn (PR #1282's second review): at 120 Hz
    /// from the middle of a 20 pt row, (0, 0) to (20, 0), (40, 0), then (39, -5). Taken as a
    /// turn, the leg held that one move, read steep, and took the 5 pt of drift at full gain,
    /// onto the row above; the drag before it is along the line and damps it.
    func testAOnePointJitterBackIsNotATurn() {
        var gesture = Rows.gesture()
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4)
        let points = [CGPoint(x: 20, y: 0), CGPoint(x: 40, y: 0), CGPoint(x: 39, y: -5)]
        for (i, point) in points.enumerated() {
            Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
        }
        XCTAssertEqual(gesture.lastVerticalGain, TrackpadCursor.slantDamping, "the drift is damped")
        _ = gesture.lift(at: 0.7 + 0.1)
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4, "still on its row")
    }

    /// Shakes that go back and forth within a point never add up to a turn (PR #1282's third
    /// review): at 120 Hz from the middle of a 20 pt row, (0, 0) to (20, 0), (40, 0), (39, 0),
    /// (40, 0), (39, 0), then (40, -8). Four 1 pt steps summed to the 4 pt of a turn, so the
    /// leg was the shakes alone, with no travel sideways, and took the 8 pt of drift at full
    /// gain, onto the row above. The finger never left a 1 pt band: the leg is the whole drag.
    func testShakesWithinAPointNeverAddUpToATurn() {
        var gesture = Rows.gesture()
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4)
        let points = [
            CGPoint(x: 20, y: 0), CGPoint(x: 40, y: 0), CGPoint(x: 39, y: 0),
            CGPoint(x: 40, y: 0), CGPoint(x: 39, y: 0), CGPoint(x: 40, y: -8)
        ]
        for (i, point) in points.enumerated() {
            Rows.move(&gesture, to: point, at: 0.7 + Double(i) / 120)
        }
        XCTAssertEqual(gesture.lastVerticalGain, TrackpadCursor.slantDamping, "the drift is damped")
        _ = gesture.lift(at: 0.7 + 0.1)
        XCTAssertEqual(gesture.state.layout.row(of: gesture.state.cursor), 4, "still on its row")
    }

    /// The gains the gesture reports (the Debug trace's) are the ones its move used: straight
    /// up at 1,000 pt/s, 2.75 along a line but 2.0 up and down; along a line, 0.5 up and down.
    func testTheGestureReportsTheGainsItMovedBy() {
        var gesture = Rows.gesture()
        var y = gesture.state.point.y
        Rows.move(&gesture, to: CGPoint(x: 0, y: -1000.0 / 60), at: 0.7)
        XCTAssertEqual(gesture.lastGain, TrackpadCursor.applePaceGain(speed: gesture.lastSpeed))
        XCTAssertEqual(gesture.lastVerticalGain, 2, accuracy: 0.001)
        XCTAssertEqual(gesture.state.point.y - y, -1000.0 / 60 * gesture.lastVerticalGain, accuracy: 0.001)
        Rows.move(&gesture, to: CGPoint(x: 10, y: -1000.0 / 60 - 1), at: 0.7 + 1.0 / 60)
        y = gesture.state.point.y
        // From the hold, 40 across for 18.7 up: mostly along a line.
        Rows.move(&gesture, to: CGPoint(x: 40, y: -1000.0 / 60 - 2), at: 0.7 + 2.0 / 60)
        XCTAssertEqual(gesture.lastVerticalGain, TrackpadCursor.slantDamping)
        XCTAssertEqual(gesture.state.point.y - y, -1 * TrackpadCursor.slantDamping, accuracy: 0.001)
    }

    /// Up and down keep develop's gain: straight up, and a slant steeper than 34° (Hex measured
    /// Apple's going four lines up for 40 pt right and up in 57 ms, Hex #2219). Along a line,
    /// Apple's curve.
    func testUpAndDownKeepDevelopsGain() {
        XCTAssertFalse(TrackpadCursor.isMostlyAlong(dx: 0, dy: -60))
        XCTAssertFalse(TrackpadCursor.isMostlyAlong(dx: 40, dy: -40))
        XCTAssertTrue(TrackpadCursor.isMostlyAlong(dx: -60, dy: -30))
        XCTAssertEqual(TrackpadCursor.travel(dx: 40, dy: -40, speed: 1000, along: false), CGVector(dx: 110, dy: -80))
        XCTAssertEqual(TrackpadCursor.travel(dx: -60, dy: -30, speed: 1000, along: true), CGVector(dx: -165, dy: -15))
        // 60 pt straight up at 150 pt/s: develop's two rows (§1.3, Apple's too).
        XCTAssertEqual(slant(dx: 0, dy: -60, seconds: 0.4, pace: .apple), slant(dx: 0, dy: -60, seconds: 0.4, pace: .hex))
        // 60 pt up at 1,000 pt/s reaches the first row (§1.3: Apple's row 1).
        XCTAssertEqual(slant(dx: 0, dy: -60, seconds: 0.06, pace: .apple), 0)
    }
}
