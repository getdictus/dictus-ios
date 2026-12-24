// DictusAppTests/PaywallPlanRowTests.swift
import XCTest
import SwiftUI
@testable import DictusApp

/// The plan row at the largest text size (#1351). 632 pt is the row's width in a 672 pt
/// iPad window, where the one-line row cut the German « Jährlich ».
@MainActor
final class PaywallPlanRowTests: XCTestCase {
    private let narrow: CGFloat = 632
    /// Wide enough for any one-line row, so it gives the one-line height.
    private let unlimited: CGFloat = 3000

    func testTheRowStacksWhenItsTextsDoNotFitOnOneLine() {
        XCTAssertGreaterThan(height(at: narrow), height(at: unlimited) * 1.5)
    }

    func testALongerPriceStacksWhereAShortOneStillFits() {
        let long = "Rp 1.499.000.000 / Jahr"
        XCTAssertEqual(height(at: 900), height(at: unlimited), accuracy: 0.5)
        XCTAssertGreaterThan(height(at: 900, price: long), height(at: unlimited, price: long) * 1.5)
    }

    func testTheRowStaysOnOneLineOnAnIPhoneAndAtTheStandardSizes() {
        XCTAssertEqual(height(at: narrow, stacks: false), height(at: unlimited, stacks: false), accuracy: 0.5)
        XCTAssertEqual(height(at: 320, size: .xxxLarge), height(at: unlimited, size: .xxxLarge), accuracy: 0.5)
    }

    private func height(
        at width: CGFloat,
        price: String = "49,99 € / Jahr",
        size: DynamicTypeSize = .accessibility5,
        stacks: Bool = true
    ) -> CGFloat {
        let row = PaywallPlanRow(
            title: "Jährlich",
            price: price,
            detail: Text(verbatim: "4,17 € / Monat"),
            badge: "-40 %",
            minHeight: 58,
            isSelected: true,
            select: {},
            stacksWhenNarrow: stacks
        )
        return UIHostingController(rootView: row.dynamicTypeSize(size))
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }
}
