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

    /// The iPad's form sheet, 580 pt wide, less its margins: three plans side by side, in every
    /// currency length sold, and rows again rather than a cut price at a larger text.
    func testThreePlansStandSideBySideInTheFormSheetAndFallBackToRows() {
        let form: CGFloat = 540
        XCTAssertLessThanOrEqual(columnsWidth(size: .large), form)
        XCTAssertLessThanOrEqual(columnsWidth(price: "149,99 € / Jahr", size: .large), form)
        XCTAssertGreaterThan(columnsWidth(size: .accessibility1), form)
        XCTAssertGreaterThan(columnsWidth(price: "Rp 1.499.000.000 / Jahr", size: .large), form)
    }

    /// The founder offer's deadline under the lifetime price: a promise with a date is never cut.
    func testAColumnShowsItsWholeDetail() {
        let form = CGSize(width: 540, height: 5000)
        func height(_ detail: String) -> CGFloat {
            UIHostingController(rootView: columns(detail: detail).dynamicTypeSize(.large))
                .sizeThatFits(in: form).height
        }
        // One more line at least.
        XCTAssertGreaterThan(height("Gründerangebot bis 12. September 2026."), height("12. Mai") + 14)
    }

    /// The width three equal columns ask for, the widest one deciding.
    private func columnsWidth(price: String = "49,99 € / Jahr", size: DynamicTypeSize) -> CGFloat {
        let columns = self.columns(price: price).fixedSize(horizontal: true, vertical: false)
        return UIHostingController(rootView: columns.dynamicTypeSize(size))
            .sizeThatFits(in: CGSize(width: 5000, height: 5000)).width
    }

    private func columns(
        price: String = "49,99 € / Jahr", detail: String = "Gründerangebot bis 12. September 2026."
    ) -> some View {
        EqualColumns(spacing: 10) {
            ForEach([price, "4,99 €", "79,99 €"], id: \.self) { price in
                PaywallPlanRow(
                    title: "Jährlich",
                    price: price,
                    detail: Text(verbatim: detail),
                    badge: "-40 %",
                    minHeight: 58,
                    isSelected: true,
                    select: {},
                    isColumn: true
                )
            }
        }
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
