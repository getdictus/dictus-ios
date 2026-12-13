// DictusCore/Tests/DictusCoreTests/FieldPeriodKeyTests.swift
// The « . » key next to the space bar in URL, e-mail and web search fields (#1148).

import XCTest
@testable import DictusCore

final class FieldPeriodKeyTests: XCTestCase {

    private let allKinds: [HostFieldPolicy.KeyboardKind] = [
        .standard, .asciiCapable, .url, .email, .webSearch, .twitter, .numeric, .phone, .namePhone
    ]

    // MARK: - Field → key

    /// Pierre's rule (2026-12-10): URL, e-mail and web search, where Apple's keyboard has a
    /// « . » in its bottom row. No switch since 2026-12-11.
    func testTheKeyShowsInAddressFieldsOnly() {
        for kind in allKinds {
            let addressField = [.url, .email, .webSearch].contains(kind)
            XCTAssertEqual(FieldPeriodKey.isShown(in: kind), addressField, "\(kind)")
        }
    }

    /// The fields the user types prose in keep their row: that is where the double space
    /// already types « . », and where Apple shows no key.
    func testATextFieldNeverGetsTheKey() {
        XCTAssertFalse(FieldPeriodKey.isShown(in: .standard))
        XCTAssertFalse(FieldPeriodKey.isShown(in: .asciiCapable))
        XCTAssertFalse(FieldPeriodKey.isShown(in: .twitter))
    }

    // MARK: - Width taken from the space bar

    func testTheKeyIsOneUnitTakenFromTheSpaceBar() {
        XCTAssertEqual(FieldPeriodKey.unitWidth, 1.0)
        XCTAssertEqual(FieldPeriodKey.spaceWidth(carving: 5.5), 4.5, "iPhone row")
        XCTAssertEqual(FieldPeriodKey.spaceWidth(carving: 4.0), 3.0, "row with the globe key")
        XCTAssertEqual(FieldPeriodKey.spaceWidth(carving: 3.0), 2.0, "globe and iPad hide key")
    }

    func testNoKeyWhereTheBarWouldDropBelowTwoUnits() {
        XCTAssertNil(FieldPeriodKey.spaceWidth(carving: 2.9))
        XCTAssertNil(FieldPeriodKey.spaceWidth(carving: 1.0))
    }

    /// Every bottom row the keyboard builds (`KeyboardBottomRowWidths`) gets the key, and the
    /// row still totals 10 units: the key only moves width from the bar to itself, so every
    /// other key keeps its frame and only the bar's right end moves.
    func testEveryBottomRowTakesTheKeyAndKeepsTenUnits() throws {
        for needsGlobe in [false, true] {
            for showsHideKey in [false, true] {
                let widths = KeyboardBottomRowWidths.make(needsGlobe: needsGlobe, showsHideKey: showsHideKey)
                let space = try XCTUnwrap(FieldPeriodKey.spaceWidth(carving: widths.space),
                                          "globe \(needsGlobe) hide \(showsHideKey)")
                XCTAssertGreaterThanOrEqual(space, FieldPeriodKey.minimumSpaceWidth)
                XCTAssertEqual(widths.total - widths.space + space + FieldPeriodKey.unitWidth, 10,
                               accuracy: 1e-9, "globe \(needsGlobe) hide \(showsHideKey)")
            }
        }
    }
}
