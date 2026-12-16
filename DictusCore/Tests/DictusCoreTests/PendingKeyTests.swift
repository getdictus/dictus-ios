// DictusCore/Tests/DictusCoreTests/PendingKeyTests.swift
// The pending key belongs to the finger that pressed it (#1089).
import XCTest
@testable import DictusCore

final class PendingKeyTests: XCTestCase {

    /// The keyboard's touch handling around `PendingKey`, as `GiellaKeyboardView` runs it:
    /// a finger landing types the key pending before it and presses its own; a move goes
    /// through `moved`; a lift types the key when `isTyped(byLifting:)` says so.
    private struct Typist {
        var pending: PendingKey<Int, Character>?
        var text = ""
        /// The key an accent popup is open on (`touchesFoundLongpress`), nil when none is.
        var popup: Character?
        /// Letter fingers that may still become swipes (`SwipeTypingController.pending`).
        var swipeCandidates: Set<Int> = []
        /// The keys typed on landing for fingers still down (`GiellaKeyboardView.typedOnLanding`).
        var typedOnLanding = TypedOnLanding<Int, Character>()

        mutating func down(_ finger: Int, on key: Character) {
            // `touchWillBegin`: the fingers already down were committed by this one.
            swipeCandidates.removeAll()
            if let pending { text.append(pending.key) }
            pending = PendingKey(key: key, finger: finger)
            swipeCandidates.insert(finger)
        }

        mutating func move(_ finger: Int, onto key: Character?) {
            pending = pending?.moved(finger, onto: key)
        }

        mutating func up(_ finger: Int) {
            upTogether([finger])
        }

        /// Fingers landing in one touch event: the key pending before the event is typed,
        /// then each finger presses its key in turn, typing the one pressed before it in the
        /// same event only when `isTyped(byLandingOf:typesEveryFinger:)` says so.
        mutating func downTogether(_ landings: [(Int, Character)], typesEveryFinger: Bool) {
            swipeCandidates.removeAll()
            if let pending { text.append(pending.key) }
            pending = nil
            for (finger, key) in landings {
                if let pending, pending.isTyped(byLandingOf: finger, typesEveryFinger: typesEveryFinger) {
                    text.append(pending.key)
                    typedOnLanding.record(pending.key, typedFor: pending.finger)
                    swipeCandidates.remove(pending.finger)
                }
                pending = PendingKey(key: key, finger: finger)
                swipeCandidates.insert(finger)
            }
        }

        /// The fingers held past the hold delay, the hold read on `key` (the key under the
        /// recognizer's point): its accent popup opens, unless `key` was typed on landing for
        /// a finger still down. The pending key stays pending.
        mutating func hold(on key: Character) {
            guard popup == nil, typedOnLanding.allowsHold(on: key) else { return }
            popup = key
        }

        /// A finger slides a word's path and lifts. A swipe candidate becomes a swipe: the
        /// pending key goes (`swipeDidBegin`, whoever's) and the word goes in on lift. Any
        /// other finger's slide moves nothing it does not own, and it lifts as a tap.
        mutating func swipe(_ finger: Int, typing word: String) {
            guard swipeCandidates.remove(finger) != nil else { return up(finger) }
            pending = nil
            text += word
        }

        /// Fingers lifting in one touch event, as `touchesEnded` reads them. With a popup
        /// open, the lift picks its key and the pending key goes.
        mutating func upTogether(_ fingers: [Int]) {
            swipeCandidates.subtract(fingers)
            typedOnLanding.lifted(fingers)
            if let popup {
                text.append(popup)
                self.popup = nil
                pending = nil
                return
            }
            guard let pending, pending.isTyped(byLifting: fingers) else { return }
            text.append(pending.key)
            self.pending = nil
        }
    }

    // MARK: - Two thumbs

    /// The #1089 case: the right thumb lands on r while the left is still on e, and the left
    /// thumb trembles 1 pt, still on e, before it lifts. It used to type « ee ».
    func testATremorOfTheFirstThumbDoesNotTypeItsLetterAgain() {
        var typist = Typist()
        typist.down(1, on: "e")
        typist.down(2, on: "r")
        typist.move(1, onto: "e")
        typist.up(1)
        typist.up(2)
        XCTAssertEqual(typist.text, "er")
    }

    func testOverlappingRollsTypeEachLetterOnce() {
        for (first, second) in [("e", "r"), ("r", "e"), ("t", "e")] as [(Character, Character)] {
            var typist = Typist()
            typist.down(1, on: first)
            typist.down(2, on: second)
            typist.move(1, onto: first)
            typist.move(1, onto: first)
            typist.up(1)
            typist.move(2, onto: second)
            typist.up(2)
            XCTAssertEqual(typist.text, String([first, second]))
        }
    }

    /// The first thumb sliding onto another key while the second is pressed changes nothing:
    /// its own key was typed when the second landed.
    func testAnotherFingerMovingNeverRetargetsThePendingKey() {
        var typist = Typist()
        typist.down(1, on: "e")
        typist.down(2, on: "r")
        typist.move(1, onto: "t")
        typist.move(1, onto: nil)
        typist.up(1)
        typist.up(2)
        XCTAssertEqual(typist.text, "er")
    }

    /// The first thumb lifting leaves the second's key pending, and the second's lift types it.
    func testAnotherFingerLiftingLeavesThePendingKey() {
        var typist = Typist()
        typist.down(1, on: "e")
        typist.down(2, on: "r")
        typist.up(1)
        XCTAssertEqual(typist.text, "e")
        XCTAssertEqual(typist.pending?.key, "r")
        typist.up(2)
        XCTAssertEqual(typist.text, "er")
    }

    func testThreeOverlappingFingersTypeInOrder() {
        var typist = Typist()
        typist.down(1, on: "t")
        typist.down(2, on: "r")
        typist.move(1, onto: "t")
        typist.down(3, on: "e")
        typist.move(2, onto: "r")
        typist.up(1)
        typist.up(2)
        typist.up(3)
        XCTAssertEqual(typist.text, "tre")
    }

    // MARK: - Fingers landing in the same event (#1089, touch study 2026-12-15)

    /// The study's case: two thumbs land on e and r in the same frame and lift together.
    /// Apple's keyboard types both letters; the switch on, so does this one.
    func testTwoFingersLandingTogetherTypeBothLettersWithTheSwitchOn() {
        for (first, second) in [("e", "r"), ("r", "e")] as [(Character, Character)] {
            var typist = Typist()
            typist.downTogether([(1, first), (2, second)], typesEveryFinger: true)
            typist.upTogether([1, 2])
            XCTAssertEqual(typist.text, String([first, second]))
        }
    }

    /// Switch off, develop's behaviour is kept: the first finger's letter is lost.
    func testTwoFingersLandingTogetherTypeOneLetterWithTheSwitchOff() {
        var typist = Typist()
        typist.downTogether([(1, "e"), (2, "r")], typesEveryFinger: false)
        typist.upTogether([1, 2])
        XCTAssertEqual(typist.text, "r")
    }

    /// Landing together, lifting apart: each letter once, whichever finger lifts first.
    func testFingersLandingTogetherAndLiftingApartTypeEachLetterOnce() {
        for lifts in [[1, 2], [2, 1]] {
            var typist = Typist()
            typist.downTogether([(1, "e"), (2, "r")], typesEveryFinger: true)
            typist.move(1, onto: "e")
            for finger in lifts { typist.up(finger) }
            XCTAssertEqual(typist.text, "er")
        }
    }

    /// A key still pending from an earlier finger is typed first, as before, then both new
    /// fingers' letters.
    func testAPendingKeyThenTwoFingersTogetherTypeAllThreeInOrder() {
        var typist = Typist()
        typist.down(1, on: "t")
        typist.downTogether([(2, "r"), (3, "e")], typesEveryFinger: true)
        typist.up(1)
        typist.upTogether([2, 3])
        XCTAssertEqual(typist.text, "tre")
    }

    /// One finger per event is untouched by the switch.
    func testOneFingerPerEventIsTheSameWithTheSwitchOnOrOff() {
        for typesEveryFinger in [false, true] {
            var typist = Typist()
            for (finger, key) in zip(1..., "bonjour") {
                typist.downTogether([(finger, key)], typesEveryFinger: typesEveryFinger)
                typist.up(finger)
            }
            XCTAssertEqual(typist.text, "bonjour")
        }
    }

    // MARK: - After a letter typed on landing (#1089, CodeRabbit on #1270)

    /// Both thumbs held past the hold delay on e and r, the hold read on e: e was typed when
    /// r landed, so its popup must not open, or the first thumb's lift types e again.
    func testALetterTypedOnLandingOpensNoPopupThatTypesItAgain() {
        var typist = Typist()
        typist.downTogether([(1, "e"), (2, "r")], typesEveryFinger: true)
        typist.hold(on: "e")
        typist.up(1)
        typist.up(2)
        XCTAssertEqual(typist.text, "er")
    }

    /// Switch off, as develop: e was not typed on landing, and its popup types it once.
    func testWithTheSwitchOffTheHeldPopupTypesItsLetterOnceAsBefore() {
        var typist = Typist()
        typist.downTogether([(1, "e"), (2, "r")], typesEveryFinger: false)
        typist.hold(on: "e")
        typist.up(1)
        typist.up(2)
        XCTAssertEqual(typist.text, "e")
    }

    /// The finger whose key is still pending keeps its popup.
    func testTheSecondFingersHeldKeyStillOpensItsPopup() {
        var typist = Typist()
        typist.downTogether([(1, "e"), (2, "u")], typesEveryFinger: true)
        typist.hold(on: "u")
        typist.up(2)
        typist.up(1)
        XCTAssertEqual(typist.text, "eu")
    }

    /// One finger held: its popup types its letter, the switch on or off.
    func testASingleFingerHoldIsTheSameWithTheSwitchOnOrOff() {
        for typesEveryFinger in [false, true] {
            var typist = Typist()
            typist.downTogether([(1, "e")], typesEveryFinger: typesEveryFinger)
            typist.hold(on: "e")
            typist.up(1)
            XCTAssertEqual(typist.text, "e")
        }
    }

    /// Swipe typing on: e was typed when r landed, so the first thumb may no longer become a
    /// swipe, which would type a word on top of e and drop r.
    func testAFingerWhoseLetterWasTypedOnLandingCannotBecomeASwipe() {
        var typist = Typist()
        typist.downTogether([(1, "e"), (2, "r")], typesEveryFinger: true)
        typist.swipe(1, typing: "le")
        typist.up(2)
        XCTAssertEqual(typist.text, "er")
    }

    /// Switch off, as develop: nothing was typed on landing, so the first thumb still swipes.
    func testWithTheSwitchOffTheFirstFingerStillSwipesAsBefore() {
        var typist = Typist()
        typist.downTogether([(1, "e"), (2, "r")], typesEveryFinger: false)
        typist.swipe(1, typing: "le")
        typist.up(2)
        XCTAssertEqual(typist.text, "le")
    }

    /// Only the finger whose letter was typed leaves the swipes: the new one still swipes.
    func testTheNewFingerStillBecomesASwipe() {
        var typist = Typist()
        typist.downTogether([(1, "e"), (2, "r")], typesEveryFinger: true)
        typist.swipe(2, typing: "re")
        typist.up(1)
        XCTAssertEqual(typist.text, "ere")
    }

    /// The rule: a key typed on landing blocks a hold on it until its finger lifts; nothing
    /// recorded, every hold opens.
    func testTypedOnLandingBlocksAHoldOnItsKeyUntilItsFingerLifts() {
        var typed = TypedOnLanding<Int, Character>()
        XCTAssertTrue(typed.isEmpty)
        XCTAssertTrue(typed.allowsHold(on: "e"))
        typed.record("e", typedFor: 1)
        XCTAssertFalse(typed.allowsHold(on: "e"))
        XCTAssertTrue(typed.allowsHold(on: "r"))
        typed.lifted([2])
        XCTAssertFalse(typed.allowsHold(on: "e"))
        typed.lifted([1])
        XCTAssertTrue(typed.allowsHold(on: "e"))
        typed.record("e", typedFor: 3)
        typed.removeAll()
        XCTAssertTrue(typed.isEmpty)
    }

    // MARK: - One finger, as before

    /// A finger that slides across keys types the key it lifts on.
    func testASingleFingerSlideTypesTheKeyItLiftsOn() {
        var typist = Typist()
        typist.down(1, on: "e")
        typist.move(1, onto: "r")
        typist.move(1, onto: "t")
        typist.up(1)
        XCTAssertEqual(typist.text, "t")
    }

    /// Slid off every key, the touch types nothing, even back on a key: the pending key
    /// is dropped, as before.
    func testASingleFingerSlidOffTheKeysTypesNothing() {
        var typist = Typist()
        typist.down(1, on: "e")
        typist.move(1, onto: nil)
        typist.move(1, onto: "r")
        typist.up(1)
        XCTAssertEqual(typist.text, "")
    }

    func testTapsOneAfterAnotherTypeEachKey() {
        var typist = Typist()
        for (finger, key) in zip(1..., "bonjour") {
            typist.down(finger, on: key)
            typist.move(finger, onto: key)
            typist.up(finger)
        }
        XCTAssertEqual(typist.text, "bonjour")
    }

    // MARK: - The rule itself

    func testOwnFingerIsFoundOnlyAmongTheFingersGiven() {
        let pending = PendingKey(key: "e", finger: 7)
        XCTAssertEqual(pending.ownFinger(among: [3, 7]), 7)
        XCTAssertNil(pending.ownFinger(among: [3, 4]))
        XCTAssertTrue(pending.isTyped(byLifting: [7]))
        XCTAssertFalse(pending.isTyped(byLifting: [3]))
    }

    // MARK: - The switch

    /// Off by default everywhere. Turned on, it acts in Debug and TestFlight builds; the App
    /// Store build reads its default (off) whatever is stored (`ExperimentsMenu.value`, #1203).
    func testTheSimultaneousTapsSwitchIsOffByDefaultOnEveryBuild() throws {
        let suite = "dictus.tests.simultaneousTaps"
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
            XCTAssertFalse(settings.isSimultaneousTapsEffective, "\(build.name), never touched")
        }
        KeyboardFeatureSettings(store: store).simultaneousTaps = true
        for build in builds {
            let settings = KeyboardFeatureSettings(store: store, channel: build.channel, configuration: build.configuration)
            XCTAssertTrue(settings.simultaneousTaps, "\(build.name): the choice stays stored")
            XCTAssertEqual(settings.isSimultaneousTapsEffective, build.name != "App Store", "\(build.name), turned on")
        }
        XCTAssertEqual(SharedKeys.keyboardSimultaneousTaps, "dictus.keyboard.simultaneousTaps")
    }

    func testOnlyAnotherFingerLandingWithTheSwitchOnTypesThePendingKey() {
        let pending = PendingKey(key: "e", finger: 7)
        XCTAssertTrue(pending.isTyped(byLandingOf: 3, typesEveryFinger: true))
        XCTAssertFalse(pending.isTyped(byLandingOf: 3, typesEveryFinger: false))
        XCTAssertFalse(pending.isTyped(byLandingOf: 7, typesEveryFinger: true))
        XCTAssertFalse(pending.isTyped(byLandingOf: 7, typesEveryFinger: false))
    }
}
