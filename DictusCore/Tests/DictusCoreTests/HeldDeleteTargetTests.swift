import XCTest
@testable import DictusCore

/// Whether a held backspace's repeat tick has anything left to delete (#419, #431).
///
/// The proxy shapes marked "measured" are what UIKit reported to the Dictus keyboard on the
/// iOS 26.5 simulator, in `docs/research/431-backspace-offset-zero/`.
final class HeldDeleteTargetTests: XCTestCase {

    private func nothingToDelete(
        hasText: Bool,
        selected: String? = nil,
        before: String?,
        after: String?
    ) -> Bool {
        HeldDeleteTarget.hasNothingToDelete(
            hasText: hasText,
            selectedText: selected,
            contextBeforeInput: before,
            contextAfterInput: after
        )
    }

    // MARK: - The empty field (#419)

    func testEmptyFieldHasNothingToDelete() {
        // Measured: hasText false, nothing on either side.
        XCTAssertTrue(nothingToDelete(hasText: false, before: nil, after: nil))
    }

    func testEmptyFieldReportedWithEmptyStringsHasNothingToDelete() {
        XCTAssertTrue(nothingToDelete(hasText: false, selected: "", before: "", after: ""))
    }

    // MARK: - The caret at offset 0 of a field that still holds text (#431)

    func testCaretAtStartOfAbcAsUIKitReportsItHasNothingToDelete() {
        // Measured, UITextView and UITextField alike: "abc", caret before the "a".
        // #419's predicate stopped at hasText and let the repeat buzz on.
        XCTAssertTrue(nothingToDelete(hasText: true, before: nil, after: "abc"))
    }

    // MARK: - An empty "" before-context keeps #419's guard

    func testEmptyStringBeforeWithTextKeepsRepeating() {
        // UIKit never reported "" at offset 0. A host that bounds its context to the
        // paragraph could report "" with text further back: the repeat must go on.
        XCTAssertFalse(nothingToDelete(hasText: true, before: "", after: "abc"))
        XCTAssertFalse(nothingToDelete(hasText: true, before: "", after: nil))
        XCTAssertFalse(nothingToDelete(hasText: true, before: "", after: ""))
    }

    func testEmptyStringBeforeWithoutTextHasNothingToDelete() {
        XCTAssertTrue(nothingToDelete(hasText: false, before: "", after: nil))
    }

    func testCaretAtStartBeforeALeadingLineBreakHasNothingToDelete() {
        // Measured: "\nabc", caret at 0 -- UIKit says hasText false and shares nothing.
        XCTAssertTrue(nothingToDelete(hasText: false, before: nil, after: nil))
    }

    // MARK: - Select all, the case that reverted the first attempt (#419)

    func testSelectAllFromOffsetZeroIsAPendingDeletion() {
        XCTAssertFalse(nothingToDelete(hasText: true, selected: "abc", before: "", after: ""))
    }

    func testSelectAllWithNothingSharedAroundItIsAPendingDeletion() {
        XCTAssertFalse(nothingToDelete(hasText: true, selected: "abc", before: nil, after: nil))
    }

    func testSelectionAtStartWithTextAfterItIsAPendingDeletion() {
        // "abc def" with "abc" selected: nothing before, text after, and still a deletion.
        XCTAssertFalse(nothingToDelete(hasText: true, selected: "abc", before: nil, after: " def"))
    }

    // MARK: - An ordinary caret

    func testCaretAtEndOfTextHasSomethingToDelete() {
        XCTAssertFalse(nothingToDelete(hasText: true, before: "abc", after: nil))
    }

    func testCaretInTheMiddleHasSomethingToDelete() {
        // Measured: "abc", caret at 2.
        XCTAssertFalse(nothingToDelete(hasText: true, before: "ab", after: "c"))
    }

    func testCaretAfterALineBreakHasSomethingToDelete() {
        // A paragraph break is a character the backspace deletes.
        XCTAssertFalse(nothingToDelete(hasText: true, before: "abc\n", after: "def"))
    }

    // MARK: - A host that withholds the context (secure field, #286)

    func testNilContextOnBothSidesWithTextIsNeverReadAsEmpty() {
        // A password field: the host says nothing about either side of the caret, so the
        // backspace keeps its feedback. Reading nil as "" here would silence a deletion
        // that still happens.
        XCTAssertFalse(nothingToDelete(hasText: true, before: nil, after: nil))
    }

    func testNilBeforeWithAnEmptyAfterIsStillWithheld() {
        // An empty after-context proves nothing about the text before the caret.
        XCTAssertFalse(nothingToDelete(hasText: true, before: nil, after: ""))
    }

    func testNilContextWithoutTextHasNothingToDelete() {
        XCTAssertTrue(nothingToDelete(hasText: false, before: nil, after: nil))
    }

    // MARK: - Unchanged from #419 outside the one case #431 adds

    /// #419's predicate, verbatim, as it shipped on develop.
    private func rule419(hasText: Bool, selected: String?, before: String?) -> Bool {
        guard !hasText else { return false }
        guard (selected ?? "").isEmpty else { return false }
        return (before ?? "").isEmpty
    }

    func testDiffersFrom419OnlyWithNilBeforeAndTextAfter() {
        let strings: [String?] = [nil, "", "abc"]
        var differing: [String] = []
        for hasText in [false, true] {
            for selected in strings {
                for before in strings {
                    for after in strings {
                        let now = nothingToDelete(hasText: hasText, selected: selected, before: before, after: after)
                        guard now != rule419(hasText: hasText, selected: selected, before: before) else { continue }
                        differing.append(
                            "hasText=\(hasText) selected=\(String(describing: selected)) "
                                + "before=\(String(describing: before)) after=\(String(describing: after)) -> \(now)"
                        )
                    }
                }
            }
        }
        // Out of 54 combinations, exactly these two: nothing selected, nil before, text
        // after, hasText true -- the caret at the start of "abc" as UIKit reports it.
        XCTAssertEqual(differing, [
            "hasText=true selected=nil before=nil after=Optional(\"abc\") -> true",
            "hasText=true selected=Optional(\"\") before=nil after=Optional(\"abc\") -> true"
        ])
    }
}
