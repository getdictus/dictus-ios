// DictusCore/Tests/DictusCoreTests/SuggestionTouchesTests.swift
import XCTest
@testable import DictusCore

/// What a finger landed on, whatever the bar does before it lifts (#1478).
final class SuggestionTouchesTests: XCTestCase {
    private var now: TimeInterval = 100
    private var text = "Toujo"
    private lazy var touches: SuggestionTouches = {
        let touches = SuggestionTouches(clock: { [unowned self] in now })
        touches.readField = { [unowned self] in SuggestionTap.Field(before: text) }
        return touches
    }()

    private let toujo = SuggestionTap.Bar(words: ["Toujo", "Tout", "Tokyo"], mode: .corrections, currentWord: "Toujo")
    private let toujou = SuggestionTap.Bar(words: ["Toujou", "Tout", "Toujours"], mode: .corrections, currentWord: "Toujou")
    private let empty = SuggestionTap.Bar(words: [], mode: .idle, currentWord: "")

    /// Draws `bar`, then waits well past the fade.
    private func show(_ bar: SuggestionTap.Bar) {
        touches.show(bar)
        now += 1
    }

    func testATouchKeepsWhatWasUnderTheFinger() {
        show(toujo)
        touches.land(at: now, isAlone: true)
        text = "Toujou"
        show(toujou)
        let touch = touches.touch(on: 2)
        XCTAssertEqual(touch, .init(bar: toujo, slot: 2, field: .init(before: "Toujo"), isSettled: true))
    }

    func testAfterTheLiftNothingIsKept() {
        show(toujo)
        touches.land(at: now, isAlone: true)
        touches.forget()
        show(toujou)
        XCTAssertEqual(touches.touch(on: 2).bar, toujou, "VoiceOver activates what the bar shows now")
        XCTAssertTrue(touches.touch(on: 2).isSettled)
    }

    // MARK: - The fade

    func testAFingerLandingDuringTheFadeHasNotChosen() {
        show(toujo)
        touches.show(toujou)
        let change = now
        for (delay, settled) in [(-0.02, false), (0, false), (0.14, false), (0.16, true)] {
            touches.land(at: change + delay, isAlone: true)
            XCTAssertEqual(touches.touch(on: 2).isSettled, settled, "\(delay)")
            XCTAssertTrue(touches.touch(on: 1).isSettled, "« Tout » stayed in its slot, \(delay)")
            touches.forget()
        }
    }

    func testAnotherNumberOfSlotsMovesEveryWord() {
        show(toujo)
        touches.show(.init(words: ["Toujo", "Tout"], mode: .corrections, currentWord: "Toujo"))
        touches.land(at: now, isAlone: true)
        XCTAssertFalse(touches.touch(on: 1).isSettled)
    }

    func testTheUndoChipIsNotTheWordItHolds() {
        show(.init(words: ["ca", "va"], mode: .predictions, currentWord: ""))
        touches.show(.init(words: ["ca", "va"], mode: .undoAvailable, currentWord: ""))
        touches.land(at: now, isAlone: true)
        XCTAssertFalse(touches.touch(on: 0).isSettled)
        XCTAssertTrue(touches.touch(on: 1).isSettled)
    }

    // MARK: - Two fingers

    func testTwoFingersOnTheBarChooseNothing() {
        show(toujo)
        touches.land(at: now, isAlone: true)
        touches.land(at: now, isAlone: false)
        XCTAssertFalse(touches.touch(on: 1).isSettled)
        touches.forget()
        touches.land(at: now, isAlone: true)
        XCTAssertTrue(touches.touch(on: 1).isSettled)
    }

    // MARK: - The ☰ under the finger

    func testAFingerLandingAsTheBarEmptiesOpensNothing() {
        XCTAssertFalse(touches.landedAsTheBarEmptied)
        show(toujo)
        touches.show(empty)
        for (delay, blocked) in [(-0.3, true), (0, true), (0.14, true), (0.16, false)] {
            touches.land(at: now + delay, isAlone: true)
            XCTAssertEqual(touches.landedAsTheBarEmptied, blocked, "\(delay)")
            touches.forget()
        }
        XCTAssertFalse(touches.landedAsTheBarEmptied, "VoiceOver lands nowhere")
    }
}
