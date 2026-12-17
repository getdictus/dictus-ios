// DictusCore/Tests/DictusCoreTests/PasteOfferMomentTests.swift
// The Paste pill shows on entering a field after a copy, without a keystroke (#1285).
import XCTest
@testable import DictusCore

final class PasteOfferMomentTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private let copy = PasteboardSnapshot(changeCount: 7, hasInsertableContent: true)

    override func setUpWithError() throws {
        suiteName = "PasteOfferMomentTests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    /// What `KeyboardRootView` does at a moment: run the check, or skip it because the
    /// clipboard has not moved since the last one. `nil` when it skipped.
    private func check(_ moment: PasteOfferMoment,
                       offer: ClipboardPasteOffer,
                       hasFullAccess: Bool = true) -> Bool? {
        let moved = offer.lastSeenChangeCount != copy.changeCount
        guard moved || moment.checksUnmovedClipboard else { return nil }
        return offer.isOffered(hasFullAccess: hasFullAccess, pasteboard: copy, now: now)
    }

    private func slot(hasSuggestions: Bool, offersPaste: Bool) -> ToolbarCentreSlot {
        ToolbarCentreSlot.resolve(
            isChoosingMode: false, errorMessage: nil, recoveredTranscription: .none,
            offersDictationUndo: false, hasSuggestions: hasSuggestions, offersPaste: offersPaste,
            dictationUnavailable: false, polishUnavailable: false, armedModeName: nil,
            armedModeIsEffective: true, offersPanelHint: false, offersDiscoveryHint: false
        )
    }

    // MARK: - (a) The controller is wired after onAppear

    /// SwiftUI's `onAppear` runs before `viewWillAppear` wires the controller, so its
    /// check reads no Full Access. On an app switch the copy was already sighted by the
    /// keyboard being left (the store is the App Group's), and visibility never went
    /// false, so nothing else checks: the wiring itself has to, without a keystroke.
    func testTheControllerWiredAfterOnAppearOffersPasteWithoutAKeystroke() {
        let offer = ClipboardPasteOffer(defaults: defaults)
        // The keyboard the user is leaving noticed the copy.
        XCTAssertTrue(offer.isOffered(hasFullAccess: true, pasteboard: copy, now: now))
        // The arriving keyboard's onAppear: no controller yet, so no Full Access.
        XCTAssertFalse(offer.isOffered(hasFullAccess: false, pasteboard: copy, now: now))

        XCTAssertEqual(check(.controllerAttached, offer: offer), true)
    }

    /// The per-keystroke check still stops at the change count: it runs on every key.
    func testADocumentChangeSkipsAClipboardItHasAlreadySeen() {
        let offer = ClipboardPasteOffer(defaults: defaults)
        XCTAssertTrue(offer.isOffered(hasFullAccess: true, pasteboard: copy, now: now))
        XCTAssertNil(check(.documentChanged, offer: offer))
        XCTAssertFalse(PasteOfferMoment.documentChanged.checksUnmovedClipboard)
    }

    /// Without Full Access the wiring offers nothing, and the pasteboard stays unread.
    func testTheWiringOffersNothingWithoutFullAccess() {
        let offer = ClipboardPasteOffer(defaults: defaults)
        XCTAssertEqual(check(.controllerAttached, offer: offer, hasFullAccess: false), false)
    }

    // MARK: - (b) Entering a field while suggestions are shown

    /// The row was computed for the word being typed in the field the user left. Kept,
    /// it outranks Paste and hides a recent copy in a field it says nothing about.
    func testEnteringAFieldWithSuggestionsShownOffersARecentCopy() {
        let offer = ClipboardPasteOffer(defaults: defaults)
        XCTAssertTrue(offer.isOffered(hasFullAccess: true, pasteboard: copy, now: now))
        let hadSuggestions = true
        XCTAssertEqual(slot(hasSuggestions: hadSuggestions, offersPaste: true), .suggestions)

        let moment = PasteOfferMoment.fieldEntered
        let offersPaste = check(moment, offer: offer) ?? false
        let hasSuggestions = hadSuggestions && moment.keepsSuggestions

        XCTAssertEqual(slot(hasSuggestions: hasSuggestions, offersPaste: offersPaste), .paste)
    }

    /// A pasted copy is not offered again on entering a field.
    func testEnteringAFieldDoesNotReofferAPastedCopy() {
        let offer = ClipboardPasteOffer(defaults: defaults)
        XCTAssertTrue(offer.isOffered(hasFullAccess: true, pasteboard: copy, now: now))
        offer.notePasted(changeCount: copy.changeCount)
        XCTAssertNotEqual(check(.fieldEntered, offer: offer), true)
    }

    /// Typing keeps its suggestions, and a re-presentation in the same field (a turn,
    /// #1200) goes through `controllerAttached`, which keeps them too.
    func testOnlyAFieldEntryDropsTheSuggestions() {
        XCTAssertTrue(PasteOfferMoment.documentChanged.keepsSuggestions)
        XCTAssertTrue(PasteOfferMoment.controllerAttached.keepsSuggestions)
        XCTAssertFalse(PasteOfferMoment.fieldEntered.keepsSuggestions)
    }
}
