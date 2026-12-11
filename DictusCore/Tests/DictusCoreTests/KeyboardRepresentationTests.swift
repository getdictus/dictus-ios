// DictusCore/Tests/DictusCoreTests/KeyboardRepresentationTests.swift
// Which appearances are iOS putting the keyboard back after a rotation (#1200).
import XCTest
@testable import DictusCore

final class KeyboardRepresentationTests: XCTestCase {

    // MARK: - The re-presentation after a rotation keeps the page

    /// The timings measured on the iPhone Duo simulator: open upright → open turned
    /// (transition 0.64 s before, off screen for 5 ms) and folded → folded turned
    /// (0.37 s, 2 ms).
    func testMeasuredRepresentationsKeepThePage() {
        for (transition, disappearance) in [(0.64, 0.005), (0.37, 0.002)] {
            XCTAssertTrue(KeyboardRepresentation.isRepresentation(sinceTransition: transition, sinceDisappearance: disappearance))
            XCTAssertEqual(KeyboardRepresentation.rebuild(sinceTransition: transition, sinceDisappearance: disappearance), .transition)
            XCTAssertTrue(KeyboardRepresentation.rebuild(sinceTransition: transition, sinceDisappearance: disappearance).keepsPage)
        }
    }

    func testTheWindowsAreInclusive() {
        XCTAssertTrue(KeyboardRepresentation.isRepresentation(
            sinceTransition: KeyboardRepresentation.transitionWindow,
            sinceDisappearance: KeyboardRepresentation.disappearanceWindow))
    }

    // MARK: - Every real appearance still opens on the letters (#889)

    /// The keyboard's first appearance: no transition, no disappearance.
    func testFirstAppearanceIsNotARepresentation() {
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: nil, sinceDisappearance: nil))
        XCTAssertEqual(KeyboardRepresentation.rebuild(sinceTransition: nil, sinceDisappearance: nil), .appearance)
    }

    /// Hidden and shown again by the user, in this field or another, with no rotation.
    func testHideAndShowWithoutRotationIsNotARepresentation() {
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: nil, sinceDisappearance: 2.3))
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: nil, sinceDisappearance: 0.01))
    }

    /// The phone turned a while ago, then the keyboard hidden and shown again.
    func testHideAndShowLongAfterARotationIsNotARepresentation() {
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: 30, sinceDisappearance: 2))
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: 30, sinceDisappearance: 0.01))
    }

    /// The phone just turned, then the keyboard hidden by the user and shown again by a tap.
    func testHideAndShowRightAfterARotationIsNotARepresentation() {
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: 1.5, sinceDisappearance: 1.2))
    }

    /// A rotation with no disappearance recorded: nothing to put back.
    func testRotationWithoutDisappearanceIsNotARepresentation() {
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: 0.4, sinceDisappearance: nil))
    }

    /// A clock that went backwards (a stale timestamp from before a reset) never counts.
    func testNegativeIntervalsAreNotARepresentation() {
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: -0.1, sinceDisappearance: 0.01))
        XCTAssertFalse(KeyboardRepresentation.isRepresentation(sinceTransition: 0.4, sinceDisappearance: -0.01))
    }
}
