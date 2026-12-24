// DictusCore/Tests/DictusCoreTests/ShiftDoubleTapTests.swift
import XCTest
@testable import DictusCore

/// A double tap on shift, and what is not one (#1355).
final class ShiftDoubleTapTests: XCTestCase {
    func testTwoTapsInUnderTheThresholdAreADoubleTap() {
        var shift = ShiftDoubleTap()
        XCTAssertFalse(shift.isSecondTap(at: 10))
        XCTAssertTrue(shift.isSecondTap(at: 10.29))
    }

    func testTwoSlowTapsAreNot() {
        var shift = ShiftDoubleTap()
        XCTAssertFalse(shift.isSecondTap(at: 10))
        XCTAssertFalse(shift.isSecondTap(at: 10.31))
        XCTAssertTrue(shift.isSecondTap(at: 10.5), "the slow tap starts another double tap")
    }

    /// Shift, a letter, shift: two capitals typed one by one, however fast.
    func testAKeyBetweenTwoTapsMakesThemTwoSingleTaps() {
        var shift = ShiftDoubleTap()
        XCTAssertFalse(shift.isSecondTap(at: 10))
        shift.reset()
        XCTAssertFalse(shift.isSecondTap(at: 10.2))
        XCTAssertTrue(shift.isSecondTap(at: 10.4))
    }

    func testAThirdTapIsAFirstOne() {
        var shift = ShiftDoubleTap()
        XCTAssertFalse(shift.isSecondTap(at: 10))
        XCTAssertTrue(shift.isSecondTap(at: 10.1))
        XCTAssertFalse(shift.isSecondTap(at: 10.2))
    }
}
