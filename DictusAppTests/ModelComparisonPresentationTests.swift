// DictusAppTests/ModelComparisonPresentationTests.swift
// When the comparison sheet holds back a preparation screen or an error (#1392).
import XCTest
@testable import DictusApp

final class ModelComparisonPresentationTests: XCTestCase {
    /// SwiftUI never presents this sheet, so neither `didAppear` nor `didClose` comes.
    func testASheetCancelledBeforeItAppearsHoldsNothingBack() {
        var comparison = ModelComparisonPresentation()
        comparison.isRequested = true

        XCTAssertTrue(comparison.makeWay())
        XCTAssertFalse(comparison.isRequested)
        XCTAssertFalse(comparison.isOnScreen)
        XCTAssertTrue(comparison.makeWay(), "A later preparation or error must still show.")
    }

    func testASheetOnScreenHoldsOtherScreensUntilItHasClosed() {
        var comparison = ModelComparisonPresentation()
        comparison.isRequested = true
        comparison.didAppear()

        XCTAssertFalse(comparison.makeWay())
        XCTAssertFalse(comparison.isRequested, "The sheet must start closing.")
        XCTAssertFalse(comparison.makeWay(), "Still closing.")

        comparison.didClose()
        XCTAssertTrue(comparison.makeWay())
    }
}
