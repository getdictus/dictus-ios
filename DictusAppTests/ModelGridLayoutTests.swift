// DictusAppTests/ModelGridLayoutTests.swift
import DictusCore
import SwiftUI
import XCTest
@testable import DictusApp

/// The iPad Models grid's columns, and the card title at the narrowest card (#1348).
@MainActor
final class ModelGridLayoutTests: XCTestCase {
    /// A 300 pt card, less its 16 pt padding on each side and two 44 pt corner buttons.
    private let titleWidth: CGFloat = 300 - 32 - 88

    func testColumnsFollowTheContentWidth() {
        XCTAssertEqual(columnCount(width: 744 - 40), 2, "iPad mini, portrait")
        XCTAssertEqual(columnCount(width: 616), 2, "The narrowest two columns")
        XCTAssertEqual(columnCount(width: 615), 1)
        XCTAssertEqual(columnCount(width: ModelGridLayout.maxContentWidth), 3, "Never four")
    }

    func testAccessibilityTextTakesOneColumn() {
        XCTAssertEqual(columnCount(width: ModelGridLayout.maxContentWidth, size: .accessibility1), 1)
        XCTAssertEqual(columnCount(width: ModelGridLayout.maxContentWidth, size: .xxxLarge), 3)
    }

    /// French and German names as the catalogue has them: whole, on one line.
    func testTheLongestNamesStayOnOneLineInTheNarrowestCard() {
        for name in ["Small (quantifié)", "Small (quantisiert)", "Small (cuantizado)", "Nemotron 3.5"] {
            let title = ModelCardTitle(name: name, engine: "WK", isRecommended: false, stacksWhenNarrow: true)
            // Name, 4 pt, badges: a wrapped name would add a whole line on top.
            let badge = height(ModelCardTitle(name: "", engine: "WK", isRecommended: false), width: 1000)
            let oneLine = height(ModelCardTitle(name: name, engine: "WK", isRecommended: false), width: 1000)
            XCTAssertLessThanOrEqual(height(title, width: titleWidth), oneLine + 4 + badge + 0.5, name)
        }
    }

    func testBadgesGoUnderTheNameOnlyWhereTheyDoNotFit() {
        let title = ModelCardTitle(name: "Parakeet v3", engine: "PK", isRecommended: true, stacksWhenNarrow: true)
        XCTAssertGreaterThan(height(title, width: titleWidth), height(title, width: 1000) + 10)
        XCTAssertEqual(
            height(title, width: 1000),
            height(ModelCardTitle(name: "Parakeet v3", engine: "PK", isRecommended: true), width: 1000),
            accuracy: 0.5
        )
    }

    /// Six 10 pt cells: the grid's height gives its number of rows, so of columns.
    private func columnCount(width: CGFloat, size: DynamicTypeSize = .large) -> Int {
        let grid = LazyVGrid(columns: ModelGridLayout.columns(for: size), spacing: 0) {
            ForEach(0..<6, id: \.self) { _ in Color.clear.frame(height: 10) }
        }
        return Int((60 / height(grid, width: width)).rounded())
    }

    private func height(_ view: some View, width: CGFloat) -> CGFloat {
        UIHostingController(rootView: view.dynamicTypeSize(.large))
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }
}
