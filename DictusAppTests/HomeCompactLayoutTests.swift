// DictusAppTests/HomeCompactLayoutTests.swift
import XCTest
import SwiftUI
@testable import DictusApp

/// Home's compact cards (#1440): the active model's line never cuts a text, and an iPad keeps
/// its measures. The last transcription's height does not depend on its text.
@MainActor
final class HomeCompactLayoutTests: XCTestCase {
    /// The card's width on an iPhone SE: 375 pt less Home's padding.
    private let phoneSE: CGFloat = 343
    /// Wide enough for any one-line row, so it gives the one-line height.
    private let unlimited: CGFloat = 3000

    func testTheModelTakesOneLineAtTheDefaultSize() {
        XCTAssertEqual(height(at: phoneSE), height(at: unlimited), accuracy: 0.5)
    }

    /// The catalogue's longest name, in German: it does not fit beside its label and size.
    func testAModelTooWideForOneLineTakesTwoInsteadOfBeingCut() {
        let long = "Small (quantisiert)"
        let oneLine = height(at: unlimited, name: long)
        XCTAssertGreaterThan(height(at: phoneSE, name: long), oneLine + 10)
        XCTAssertLessThan(height(at: phoneSE, name: long), oneLine * 2)
    }

    /// Too wide for a line of its own, the name wraps: the card is the iPad's three-line one.
    func testLargeTextWrapsInsteadOfBeingCut() {
        let long = "Small (quantisiert)"
        XCTAssertEqual(
            height(at: phoneSE, name: long, size: .accessibility5),
            height(at: phoneSE, name: long, size: .accessibility5, isCompact: false),
            accuracy: 0.5
        )
    }

    /// Any iPad window, a narrow one included, since the size class is not asked.
    func testAnIPadKeepsItsMeasuresAndAnIPhoneIsAlwaysCompact() {
        let usual = HomeCardsLayout(spacing: 24, logoHeight: 60, logoTopPadding: 8, isCompact: false)
        let tight = HomeCardsLayout(spacing: 12, logoHeight: 44, logoTopPadding: 0, isCompact: false)
        let compact = HomeCardsLayout(spacing: 12, logoHeight: 44, logoTopPadding: 0, isCompact: true)
        XCTAssertEqual(HomeCardsLayout.resolve(idiom: .pad, isTight: false), usual)
        XCTAssertEqual(HomeCardsLayout.resolve(idiom: .pad, isTight: true), tight)
        XCTAssertEqual(HomeCardsLayout.resolve(idiom: .phone, isTight: false), compact)
    }

    /// The cards below the last transcription stay in place between a short and a long dictation.
    func testTheLastTranscriptionKeepsItsHeightWhateverItsLength() {
        let long = String(repeating: "Nous commençons samedi à dix heures par un tour de table. ", count: 6)
        let compact = transcriptionHeight(long)
        XCTAssertEqual(transcriptionHeight("Merci"), compact, accuracy: 0.5)
        // The text does run past the two lines: a card that allows three is taller.
        XCTAssertGreaterThan(transcriptionHeight(long, isCompact: false), compact + 10)
    }

    /// The card Home draws, on its own: it reads nothing from Home's environment.
    private func transcriptionHeight(_ text: String, isCompact: Bool = true) -> CGFloat {
        let home = HomeView(modelManager: ModelManager(), showHistory: .constant(false))
        return height(of: home.transcriptionCard(result: text, isCompact: isCompact), at: phoneSE, size: .large)
    }

    private func height(
        at width: CGFloat,
        name: String = "Parakeet v3",
        size: DynamicTypeSize = .large,
        isCompact: Bool = true
    ) -> CGFloat {
        let card = ActiveModelCard(name: Text(verbatim: name), detail: Text(verbatim: "~217 MB"), isCompact: isCompact)
            .environment(\.locale, Locale(identifier: "de"))
        return height(of: card, at: width, size: size)
    }

    private func height(of card: some View, at width: CGFloat, size: DynamicTypeSize) -> CGFloat {
        UIHostingController(rootView: card.dynamicTypeSize(size))
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }
}
