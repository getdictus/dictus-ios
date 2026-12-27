// DictusCore/Tests/DictusCoreTests/EvenKeyGridTests.swift
// A key's cell always has a positive size, whatever size the grid has at launch (#1367).
import XCTest
@testable import DictusCore

final class EvenKeyGridTests: XCTestCase {

    /// The crash: a floating iPad keyboard's first layout, 0 pt wide and 284 pt tall, gave
    /// {-0.1, 71}.
    func testAGridWithNoWidthYetGivesAPositiveSize() {
        let size = EvenKeyGrid.cellSize(units: 1, rowUnits: 10, rowCount: 4, in: CGSize(width: 0, height: 284))
        XCTAssertEqual(size, CGSize(width: 1, height: 71))
    }

    func testNoGridGivesAZeroOrNegativeSize() {
        for side in [-10, 0, 0.5, 1, 2] as [CGFloat] {
            for units in [0, 0.5, 1, 5] as [CGFloat] {
                for (rowUnits, rowCount) in [(10, 4), (0, 0)] as [(CGFloat, Int)] {
                    let size = EvenKeyGrid.cellSize(
                        units: units, rowUnits: rowUnits, rowCount: rowCount, in: CGSize(width: side, height: side)
                    )
                    XCTAssertGreaterThan(size.width, 0)
                    XCTAssertGreaterThan(size.height, 0)
                }
            }
        }
    }

    /// A grid with its real size keeps the cells it had: floating iPad, iPhone, docked iPad.
    func testALaidOutGridIsUnchanged() {
        for width in [320, 375, 402, 820, 1180] as [CGFloat] {
            for units in [0.5, 1, 1.5, 5] as [CGFloat] {
                let size = EvenKeyGrid.cellSize(units: units, rowUnits: 10, rowCount: 5, in: CGSize(width: width, height: 260))
                XCTAssertEqual(size, CGSize(width: units * ((width - 1) / 10), height: 52))
            }
        }
    }
}
