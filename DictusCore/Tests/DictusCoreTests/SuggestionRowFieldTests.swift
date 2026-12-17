// DictusCore/Tests/DictusCoreTests/SuggestionRowFieldTests.swift
// A suggestion row from another field is dropped when the keyboard appears there (#1285).
import XCTest
@testable import DictusCore

final class SuggestionRowFieldTests: XCTestCase {

    private let fieldA = "A0000000-0000-0000-0000-000000000000"
    private let fieldB = "B0000000-0000-0000-0000-000000000000"

    /// The CodeRabbit case on #1286: suggestions shown in field A, then the keyboard
    /// appears in field B. `viewWillAppear` takes B as the page baseline, so no later
    /// callback reads a field change; the row has to be dropped at the appearance.
    func testAppearingInAnotherFieldDropsTheRow() {
        var row = SuggestionRowField()
        XCTAssertFalse(row.entered(fieldA))

        XCTAssertTrue(row.entered(fieldB))
    }

    /// A turn re-presents the keyboard in the same field (#1200): the row still
    /// describes the word being typed there.
    func testReappearingInTheSameFieldKeepsTheRow() {
        var row = SuggestionRowField()
        XCTAssertFalse(row.entered(fieldA))

        XCTAssertFalse(row.entered(fieldA))
    }

    /// Typing in field A never drops A's row.
    func testKeystrokesInTheSameFieldKeepTheRow() {
        var row = SuggestionRowField()
        for _ in 0..<3 { XCTAssertFalse(row.entered(fieldA)) }
    }

    /// A host that does not tell its document yet says nothing about the field. The
    /// first document it does tell is compared with the row's, not adopted blindly.
    func testAnUnknownFieldNeitherDropsNorForgetsTheRow() {
        var row = SuggestionRowField()
        XCTAssertFalse(row.entered(fieldA))

        XCTAssertFalse(row.entered(nil))
        XCTAssertEqual(row.document, fieldA)
        XCTAssertTrue(row.entered(fieldB))
    }

    /// The first field ever known is no change: there is no row from elsewhere.
    func testTheFirstKnownFieldDropsNothing() {
        var row = SuggestionRowField()
        XCTAssertFalse(row.entered(nil))
        XCTAssertFalse(row.entered(fieldA))
        XCTAssertEqual(row.document, fieldA)
    }

    /// End to end with the toolbar: A's suggestions shown, a recent unpasted copy, the
    /// keyboard appears in B. Dropping the row lets Paste take the slot.
    func testAppearingInAnotherFieldWithSuggestionsShownOffersARecentCopy() {
        var row = SuggestionRowField()
        _ = row.entered(fieldA)
        var hasSuggestions = true

        if row.entered(fieldB), !PasteOfferMoment.fieldEntered.keepsSuggestions {
            hasSuggestions = false
        }

        let slot = ToolbarCentreSlot.resolve(
            isChoosingMode: false, errorMessage: nil, recoveredTranscription: .none,
            offersDictationUndo: false, hasSuggestions: hasSuggestions, offersPaste: true,
            dictationUnavailable: false, polishUnavailable: false, armedModeName: nil,
            armedModeIsEffective: true, offersPanelHint: false, offersDiscoveryHint: false
        )
        XCTAssertEqual(slot, .paste)
    }
}
