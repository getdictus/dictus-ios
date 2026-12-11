import CoreGraphics
import XCTest
@testable import DictusCore

/// A second finger on the keys while the space-bar trackpad is on (#950, follow-up 2 of
/// docs/research/950-spacebar-trackpad). The events replayed here are the ones the keyboard
/// view received in the simulator on 2026-12-11, `develop` at 99ba10a1, playing the study's
/// « sel-hold » gesture with XCTest's two-finger event records: the trackpad thumb (UIKit's
/// touch object `thumb`) slides left, a second finger lands on « r » 160 pt above (`other`),
/// the thumb lifts, then the second finger. The caret went 127 → 58 → 24 in the host.
///
/// `develop` replays them through the rule `LongPressCursorMovementController` follows with
/// the switch off (`ownTouch(in:)`, `owns(_:)`, unchanged by #950); the switch on replays them
/// through `TrackpadFinger`. Both feed the same `TrackpadCursor.Gesture`, with 10 pt
/// characters and 20 pt lines, and a host that follows each move.
final class TrackpadFingerTests: XCTestCase {

    private enum Finger: Hashable { case thumb, other }

    private enum Event {
        case began(Finger, CGPoint)
        case moved(Finger, CGPoint)
        case ended(Finger, CGPoint)
    }

    /// The study's text (`page-de-test.html`, the probe host's), caret at its end.
    private let text = "Première ligne du texte.\nDeuxième ligne, un peu plus longue que la première.\n"
        + "Troisième ligne.\nQuatrième ligne, la dernière du champ de test."

    /// Where the trackpad starts: the thumb on the space bar, in the keys' coordinates.
    private let start = CGPoint(x: 218, y: 191)

    /// The thumb's own moves, from the trace: 40 pt left, a pause, 60 pt left.
    private var thumbSlides: [Event] {
        stride(from: 214.0, through: 178, by: -4).map { .moved(.thumb, CGPoint(x: $0, y: 191)) }
            + stride(from: 172.0, through: 118, by: -6).map { .moved(.thumb, CGPoint(x: $0, y: 191)) }
    }

    /// The whole « sel-hold » trace. The second finger landed with a stutter (down, up, down at
    /// once). When the thumb lifted, UIKit reported the *other* touch object ending where the
    /// thumb was, then slid the thumb's object up to where the second finger was, and ended it
    /// there.
    private var secondFingerHeld: [Event] {
        let key = CGPoint(x: 138, y: 30)
        let thumbObjectSlidesUp = [(121.0, 167.0), (124.7, 137.7), (128.3, 106.7), (132.3, 76.3), (135.7, 48.7), (138, 30)]
            .map { Event.moved(.thumb, CGPoint(x: $0.0, y: $0.1)) }
        return Array(thumbSlides.prefix(10))
            + [.began(.other, key), .ended(.other, key), .began(.other, key)]
            + thumbSlides.dropFirst(10)
            + [.ended(.other, CGPoint(x: 118, y: 191))]
            + thumbObjectSlidesUp
            + [.ended(.thumb, key)]
    }

    private enum Rule { case develop, ownFinger }

    /// What a replay did to the host: the caret after each event, and the event at which the
    /// trackpad ended.
    private struct Replay {
        var carets: [Int] = []
        var endedAt: Int?
        var caret: Int { carets.last ?? 0 }
    }

    /// Plays `events` through the trackpad as the keyboard view does: a finger landing is
    /// ignored while the trackpad is on (both rules), moves go to the finger the rule follows,
    /// and a lift the rule takes as the trackpad's ends it with `Gesture.lift`.
    private func replay(_ events: [Event], _ rule: Rule, owner: Finger? = .thumb) -> Replay {
        var caret = (text as NSString).length
        let context = { () -> (before: String, after: String) in
            let ns = self.text as NSString
            return (ns.substring(to: caret), ns.substring(from: caret))
        }
        let state = TrackpadCursor.State(before: context().before, after: context().after,
                                         wrapWidth: 300, lineHeight: 20, width: { _ in 10 })
        var gesture = TrackpadCursor.Gesture(state: state, at: start, time: 0)
        var finger = TrackpadFinger(owner: owner, at: start)
        var replay = Replay()
        for (index, event) in events.enumerated() {
            guard replay.endedAt == nil else { break }
            switch event {
            case .began:
                break
            case let .moved(id, point):
                let follows: Bool
                switch rule {
                // `ownTouch(in:)`: the trackpad's touch object if known, else the first touch.
                case .develop: follows = owner.map { $0 == id } ?? true
                case .ownFinger: follows = finger.follows(id, at: point)
                }
                if follows {
                    caret = clamped(caret + gesture.move(to: point, at: 0, context: context, width: { _ in 10 }))
                }
            case let .ended(id, point):
                let ends: Bool
                switch rule {
                // `owns(_:)`: the same test as the moves.
                case .develop: ends = owner.map { $0 == id } ?? true
                case .ownFinger: ends = finger.isLifted(by: id, at: point)
                }
                if ends {
                    caret = clamped(caret + gesture.lift(at: 0))
                    replay.endedAt = index
                }
            }
            replay.carets.append(caret)
        }
        return replay
    }

    /// A host never moves its caret past the text's ends, whatever the step.
    private func clamped(_ caret: Int) -> Int {
        min(max(caret, 0), (text as NSString).length)
    }

    /// Where the caret is once the thumb has done its own slides, before anything lifts.
    private func caretBeforeTheLift(_ replay: Replay) -> Int {
        replay.carets[thumbSlides.count + 3 - 1]
    }

    // MARK: - Develop: the jump

    /// Switch off: the thumb's object slides to the second finger and the cursor follows it
    /// up to the first line, as in the simulator (127 → 24 there).
    func testWithTheSwitchOffTheHeldSecondFingerMakesTheCursorJump() {
        let replay = replay(secondFingerHeld, .develop)
        let beforeLift = caretBeforeTheLift(replay)
        XCTAssertEqual(beforeLift, 130, "the thumb's 100 pt left: 10 characters")
        XCTAssertLessThan(replay.caret, 25, "the cursor jumped to the first line")
        XCTAssertTrue(replay.carets.contains(beforeLift), "the thumb's own moves were followed first")
        XCTAssertGreaterThan(beforeLift - replay.caret, 100)
        XCTAssertEqual(replay.endedAt, secondFingerHeld.count - 1, "ended by the second finger's lift, not the thumb's")
    }

    // MARK: - Switch on: no jump

    /// Switch on: the lift where the thumb was ends the trackpad, so nothing that follows
    /// moves the cursor.
    func testWithTheSwitchOnTheHeldSecondFingerMovesNothing() {
        let replay = replay(secondFingerHeld, .ownFinger)
        let beforeLift = caretBeforeTheLift(replay)
        XCTAssertEqual(beforeLift, 130)
        XCTAssertEqual(replay.caret, beforeLift, "no jump")
        XCTAssertEqual(replay.endedAt, thumbSlides.count + 3, "ended when the thumb lifted")
    }

    /// Switch on: a second finger that lands, slides and lifts somewhere else moves nothing
    /// and ends nothing; the thumb goes on.
    func testWithTheSwitchOnAnotherFingerNeitherMovesNorEndsTheTrackpad() {
        let other = [CGPoint(x: 138, y: 30), CGPoint(x: 160, y: 60), CGPoint(x: 200, y: 90)]
        let events: [Event] = Array(thumbSlides.prefix(10))
            + [.began(.other, other[0]), .moved(.other, other[1]), .moved(.other, other[2]), .ended(.other, other[2])]
            + thumbSlides.dropFirst(10)
            + [.ended(.thumb, CGPoint(x: 118, y: 191))]
        let on = replay(events, .ownFinger)
        let thumbAlone = replay(thumbSlides + [.ended(.thumb, CGPoint(x: 118, y: 191))], .ownFinger)
        XCTAssertEqual(on.caret, thumbAlone.caret)
        XCTAssertEqual(on.endedAt, events.count - 1)
    }

    /// Switch on and a view that never said which finger is the trackpad's: the first finger
    /// that moves is kept, where develop follows whichever comes first in each event.
    func testWithTheSwitchOnAnUnknownFingerIsLatchedOnce() {
        var finger = TrackpadFinger<Finger>(owner: nil, at: start)
        XCTAssertTrue(finger.follows(.thumb, at: CGPoint(x: 210, y: 191)))
        XCTAssertFalse(finger.follows(.other, at: CGPoint(x: 138, y: 30)))
        XCTAssertFalse(finger.isLifted(by: .other, at: CGPoint(x: 138, y: 30)))
        XCTAssertTrue(finger.isLifted(by: .thumb, at: CGPoint(x: 205, y: 191)))
    }

    /// The hand-off is a lift at the thumb's very point, not near it.
    func testOnlyALiftAtTheThumbsPointIsTheThumbs() {
        var finger = TrackpadFinger<Finger>(owner: .thumb, at: start)
        XCTAssertTrue(finger.follows(.thumb, at: CGPoint(x: 118, y: 191)))
        XCTAssertFalse(finger.isLifted(by: .other, at: CGPoint(x: 118, y: 193)))
        XCTAssertFalse(finger.isLifted(by: .other, at: CGPoint(x: 150, y: 191)))
        XCTAssertTrue(finger.isLifted(by: .other, at: CGPoint(x: 118.5, y: 191)))
    }

    // MARK: - One finger: the same either way

    /// The thumb alone: every caret, and the end, the same with the switch off and on.
    func testOneFingerAloneMovesTheSameWithTheSwitchOffAndOn() {
        let events = thumbSlides
            + [(118.0, 171.0), (120, 150), (125, 131)].map { Event.moved(.thumb, CGPoint(x: $0.0, y: $0.1)) }
            + [.ended(.thumb, CGPoint(x: 125, y: 131))]
        let off = replay(events, .develop)
        let on = replay(events, .ownFinger)
        XCTAssertEqual(off.carets, on.carets)
        XCTAssertEqual(off.endedAt, on.endedAt)
        XCTAssertEqual(on.endedAt, events.count - 1)
        XCTAssertNotEqual(on.caret, (text as NSString).length, "the thumb did move the cursor")
    }

    // MARK: - The switch

    /// Off by default everywhere. Turned on, it acts in Debug and TestFlight builds; the App
    /// Store build reads its default (off) whatever is stored (`ExperimentsMenu.value`, #1203).
    func testTheSwitchIsOffByDefaultOnEveryBuild() throws {
        let suite = "dictus.tests.trackpadOwnFinger"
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
            XCTAssertFalse(settings.isTrackpadOwnFingerEffective, "\(build.name), never touched")
        }
        KeyboardFeatureSettings(store: store).trackpadOwnFinger = true
        for build in builds {
            let settings = KeyboardFeatureSettings(store: store, channel: build.channel, configuration: build.configuration)
            XCTAssertTrue(settings.trackpadOwnFinger, "\(build.name): the choice stays stored")
            XCTAssertEqual(settings.isTrackpadOwnFingerEffective, build.name != "App Store", "\(build.name), turned on")
        }
        XCTAssertEqual(SharedKeys.keyboardTrackpadOwnFinger, "dictus.keyboard.trackpadOwnFinger")
    }
}
