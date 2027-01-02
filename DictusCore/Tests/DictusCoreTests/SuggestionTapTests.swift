// DictusCore/Tests/DictusCoreTests/SuggestionTapTests.swift
import XCTest
@testable import DictusCore

/// The word written is the one under the finger when it landed, or none (#1478). One test per
/// line of the issue's table; the finger lands, something happens, the finger lifts.
final class SuggestionTapTests: XCTestCase {
    private typealias Bar = SuggestionTap.Bar
    private typealias Field = SuggestionTap.Field

    private let toujo = Bar(words: ["Toujo", "Tout", "Tokyo"], mode: .corrections, currentWord: "Toujo")
    private let toujou = Bar(words: ["Toujou", "Toutou", "Toujours"], mode: .corrections, currentWord: "Toujou")
    private let nextWords = Bar(words: ["et", "je", "à"], mode: .predictions, currentWord: "")
    private let undo = Bar(words: ["ca", "va", "fait"], mode: .undoAvailable, currentWord: "")

    /// Lands on `slot` of `bar` with `before` in the field; lifts with `newBar` and `after`.
    private func tap(
        _ slot: Int, of bar: Bar, in before: String, settled: Bool = true,
        thenBar newBar: Bar? = nil, thenField field: Field? = nil
    ) -> SuggestionTap.Outcome {
        let landing = Field(document: "a", before: before)
        let touch = SuggestionTap.Touch(bar: bar, slot: slot, field: landing, isSettled: settled)
        return SuggestionTap.lift(touch, bar: newBar ?? bar, field: field ?? landing)
    }

    private func typed(_ before: String) -> Field { Field(document: "a", before: before) }

    // MARK: - The same word

    func testTheTouchedWordGoesInWhenNothingChanged() {
        XCTAssertEqual(tap(1, of: toujo, in: "je Toujo").action, .replaceWord(with: "Tout", deleteCount: 5))
        XCTAssertEqual(tap(0, of: toujo, in: "je Toujo").action, .keepTypedWord("Toujo"))
        let completions = Bar(words: ["bonne", "bonjour"], mode: .completions, currentWord: "bon")
        XCTAssertEqual(tap(1, of: completions, in: "bon").action, .replaceWord(with: "bonjour", deleteCount: 3))
    }

    /// The bar is computed again for the same word, and another word takes the slot.
    func testTheTouchedWordGoesInWhenOnlyTheBarChanged() {
        let again = Bar(words: ["Toujo", "Toujours"], mode: .candidates, currentWord: "Toujo")
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenBar: again).action, .replaceWord(with: "Tout", deleteCount: 5))
    }

    // MARK: - The word goes on

    func testTheTouchedWordReplacesTheWholeWordWhenALetterWasAdded() {
        let outcome = tap(1, of: toujo, in: "je Toujo", thenBar: toujou, thenField: typed("je Toujou"))
        XCTAssertEqual(outcome.action, .replaceWord(with: "Tout", deleteCount: 6))
    }

    /// The letter is in the field, the bar has not followed yet.
    func testTheTouchedWordReplacesTheWholeWordWhenTheBarIsLate() {
        XCTAssertEqual(
            tap(1, of: toujo, in: "Toujo", thenField: typed("Toujou")).action,
            .replaceWord(with: "Tout", deleteCount: 6)
        )
        XCTAssertEqual(
            tap(1, of: toujo, in: "Toujou", thenBar: toujou).action,
            .replaceWord(with: "Tout", deleteCount: 6)
        )
    }

    func testTheUndoBarsCompletionReplacesTheWholeWord() {
        let bar = Bar(words: ["ca", "bonne", "bonjour"], mode: .undoAvailable, currentWord: "bon")
        let next = Bar(words: ["ca", "bonjour"], mode: .undoAvailable, currentWord: "bonj")
        XCTAssertEqual(tap(1, of: bar, in: "ça bon").action, .replaceWord(with: "bonne", deleteCount: 3))
        XCTAssertEqual(
            tap(1, of: bar, in: "ça bon", thenBar: next, thenField: typed("ça bonj")).action,
            .replaceWord(with: "bonne", deleteCount: 4)
        )
    }

    // MARK: - Slot 0, the typed word

    func testTheTypedWordWithALetterAddedIsNotWritten() {
        XCTAssertEqual(tap(0, of: toujo, in: "Toujo", thenBar: toujou, thenField: typed("Toujou")).action, .nothing)
        XCTAssertEqual(tap(0, of: toujo, in: "Toujou", thenBar: toujou).action, .nothing)
        // Completions can hold the typed word too.
        let completions = Bar(words: ["merci", "mercis"], mode: .completions, currentWord: "merci")
        XCTAssertEqual(tap(0, of: completions, in: "merci", thenField: typed("mercie")).action, .nothing)
    }

    // MARK: - The word ended, was erased, the cursor or the field moved

    func testNothingOnceTheWordHasEnded() {
        for end in [" ", ",", ".", "'", "-", "\n"] {
            XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenField: typed("Toujo" + end)).action, .nothing, end)
            XCTAssertEqual(tap(0, of: toujo, in: "Toujo", thenField: typed("Toujo" + end)).action, .nothing, end)
        }
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenBar: nextWords, thenField: typed("Tout ")).action, .nothing)
        XCTAssertEqual(
            tap(1, of: toujo, in: "Toujo", thenBar: toujo, thenField: typed("Toujo Toujo")).action, .nothing,
            "the same letters again, in another word"
        )
    }

    func testNothingOnceALetterWasErased() {
        let touj = Bar(words: ["Touj", "Tous", "Tout"], mode: .corrections, currentWord: "Touj")
        for slot in 0...2 {
            XCTAssertEqual(tap(slot, of: toujo, in: "Toujo", thenBar: touj, thenField: typed("Touj")).action, .nothing)
        }
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenField: typed("")).action, .nothing)
    }

    func testNothingInAnotherField() {
        XCTAssertEqual(
            tap(1, of: toujo, in: "Toujo", thenField: Field(document: "b", before: "Toujo")).action, .nothing
        )
    }

    func testNothingOnceTheCursorMovedOrTextIsSelected() {
        for field in [
            Field(document: "a", before: "Tou", after: "jo"),
            Field(document: "a", before: "Toujo", after: " Toujo"),
            Field(document: "a", before: "Toujo", selected: "urs")
        ] {
            XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenField: field).action, .nothing, "\(field)")
        }
    }

    // MARK: - The bar is for something else

    func testATapBegunOnAWordNeverUndoes() {
        XCTAssertEqual(tap(0, of: toujo, in: "ça Toujo", thenBar: undo).action, .nothing)
        XCTAssertEqual(tap(0, of: nextWords, in: "ça ", thenBar: undo).action, .nothing)
    }

    func testATapBegunOnUndoNeverWritesAWord() {
        for bar in [toujo, nextWords] {
            XCTAssertEqual(tap(0, of: undo, in: "ça ", thenBar: bar).action, .nothing)
        }
        let another = Bar(words: ["voila", "et"], mode: .undoAvailable, currentWord: "")
        XCTAssertEqual(tap(0, of: undo, in: "ça ", thenBar: another).action, .nothing, "another correction")
    }

    func testNothingOnceTheBarShowsSwipeReadingsOrNextWords() {
        let readings = Bar(words: ["merci", "merde", "mardi"], mode: .swipeAlternatives, currentWord: "")
        for bar in [readings, nextWords, Bar(words: ["mer"], mode: .swipePreview, currentWord: "")] {
            XCTAssertEqual(tap(0, of: toujo, in: "Toujo", thenBar: bar).action, .nothing, "\(bar)")
        }
        XCTAssertEqual(tap(0, of: readings, in: "merci", thenBar: toujo).action, .nothing)
        XCTAssertEqual(tap(1, of: nextWords, in: "Bonjour ", thenBar: readings).action, .nothing)
    }

    func testANextWordIsNotWrittenOnceALetterIsTyped() {
        let m = Bar(words: ["mais", "merci"], mode: .completions, currentWord: "m")
        XCTAssertEqual(tap(0, of: nextWords, in: "Bonjour ", thenBar: m, thenField: typed("Bonjour m")).action, .nothing)
        XCTAssertEqual(tap(0, of: nextWords, in: "Bonjour ", thenField: typed("Bonjour m")).action, .nothing, "the bar is late")
        XCTAssertEqual(tap(0, of: nextWords, in: "Bonjour m").action, .nothing, "the bar was late at the landing")
    }

    // MARK: - The bar emptied

    func testNothingOnceTheBarIsEmpty() {
        let empty = Bar(words: [], mode: .idle, currentWord: "")
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenBar: empty).action, .nothing)
    }

    /// A slot the new bar does not have: its button is gone, so the keyboard never gets here.
    /// The rule would write the touched word, never another.
    func testAShorterBarNeverGivesAnotherWord() {
        let two = Bar(words: ["Toujou", "Toutou"], mode: .corrections, currentWord: "Toujou")
        XCTAssertEqual(
            tap(1, of: toujo, in: "Toujo", thenBar: two, thenField: typed("Toujou")).action,
            .replaceWord(with: "Tout", deleteCount: 6)
        )
    }

    // MARK: - The fade

    func testNothingWhenTheOldWordWasStillOnScreen() {
        for bar in [toujo, nextWords, undo] {
            for slot in 0...2 {
                let before = bar == toujo ? "Toujo" : "ça "
                XCTAssertEqual(tap(slot, of: bar, in: before, settled: false).action, .nothing, "\(bar.mode) \(slot)")
            }
        }
    }

    // MARK: - Why nothing was written

    func testEveryRefusalSaysWhy() {
        let empty = Bar(words: [], mode: .idle, currentWord: "")
        let landing = Field(document: "a", before: "Toujo")
        let two = SuggestionTap.Touch(bar: toujo, slot: 1, field: landing, isSettled: true, isAlone: false)
        XCTAssertEqual(SuggestionTap.lift(two, bar: toujo, field: landing).refusal, .twoFingers)
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", settled: false).refusal, .fading)
        XCTAssertEqual(tap(1, of: empty, in: "Toujo").refusal, .noWord)
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenBar: empty).refusal, .barEmptied)
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenBar: nextWords).refusal, .barMovedOn)
        XCTAssertEqual(
            tap(1, of: toujo, in: "Toujo", thenField: Field(document: "b", before: "Toujo")).refusal, .otherField
        )
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenField: typed("Toujo ")).refusal, .textChanged)
        XCTAssertEqual(tap(0, of: toujo, in: "Toujo", thenField: typed("Toujou")).refusal, .letterAdded)
        XCTAssertNil(tap(1, of: toujo, in: "Toujo").refusal)
    }

    #if DEBUG
    func testTheLogLineHoldsTheReasonAlone() {
        for refusal in SuggestionTap.Refusal.allCases {
            XCTAssertEqual(
                AutocorrectDebugLog.suggestionTapRefusedLine(refusal), "SUGGESTION-TAP-REFUSED reason=\(refusal)"
            )
        }
    }
    #endif

    // MARK: - Learning

    func testOnlyTheWordWrittenIsLearned() {
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo").learns, "Tout")
        XCTAssertEqual(tap(0, of: toujo, in: "Toujo").learns, "Toujo")
        XCTAssertEqual(tap(1, of: toujo, in: "Toujo", thenBar: toujou, thenField: typed("Toujou")).learns, "Tout")
    }

    func testATapThatWritesNothingTeachesNothing() {
        XCTAssertNil(tap(1, of: toujo, in: "Toujo", thenField: typed("Toujo ")).learns)
        XCTAssertNil(tap(1, of: toujo, in: "Toujo", thenBar: toujou, thenField: typed("Touj")).learns)
        XCTAssertNil(tap(0, of: toujo, in: "Toujo", thenBar: toujou, thenField: typed("Toujou")).learns)
    }

    // MARK: - What the other uses do is unchanged

    func testUndoNextWordsAndSwipeReadingsStillAct() {
        XCTAssertEqual(tap(0, of: undo, in: "ça "), .init(action: .undoCorrection))
        XCTAssertEqual(tap(0, of: undo, in: "ça ", thenField: typed("ça m")), .init(action: .undoCorrection))
        XCTAssertEqual(tap(1, of: undo, in: "ça "), .init(action: .insertPrediction("va")))
        XCTAssertEqual(tap(1, of: nextWords, in: "Bonjour "), .init(action: .insertPrediction("je")))
        XCTAssertEqual(tap(1, of: nextWords, in: "Bonjour, "), .init(action: .insertPrediction("je")))
        let readings = Bar(words: ["merci", "mardi"], mode: .swipeAlternatives, currentWord: "")
        XCTAssertEqual(tap(1, of: readings, in: "merde"), .init(action: .replaceSwipedWord(with: "mardi")))
        let preview = Bar(words: ["mer"], mode: .swipePreview, currentWord: "")
        XCTAssertEqual(tap(0, of: preview, in: "").action, .nothing)
    }

    func testAccentsCompareAsTheyRead() {
        let bar = Bar(words: ["éta", "était"], mode: .candidates, currentWord: "\u{E9}ta")
        XCTAssertEqual(tap(1, of: bar, in: "il e\u{301}ta").action, .replaceWord(with: "était", deleteCount: 3))
    }
}
