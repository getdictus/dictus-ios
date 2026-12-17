// DictusCore/Tests/DictusCoreTests/TypingSessionCountersTests.swift
// The `typingSession` line (Adaptive touch / "Fix the previous word" A/B/A measurement):
// each counter, the reset between sessions, no line for an empty session, the exact line,
// and the `retroactiveCorrectionConfigured` line logged beside `adaptiveTouchConfigured`.
import XCTest
@testable import DictusCore

final class TypingSessionCountersTests: XCTestCase {

    // MARK: - Each counter

    func testKeysCountEachCharacterKey() {
        var counters = TypingSessionCounters()
        for _ in 0..<5 { counters.keyTyped() }
        XCTAssertEqual(counters.keys, 5)
        XCTAssertEqual(counters.backspaces, 0)
    }

    func testBackspacesCountEachDeletion() {
        var counters = TypingSessionCounters()
        counters.backspaced()
        counters.backspaced()
        XCTAssertEqual(counters.backspaces, 2)
        XCTAssertEqual(counters.keys, 0)
    }

    func testAnAutocorrectionAndItsUndo() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.autocorrection)
        XCTAssertEqual(counters.autocorrections, 1)
        counters.correctionUndone()
        XCTAssertEqual(counters.autocorrectionsUndone, 1)
        XCTAssertEqual(counters.retroUndone, 0)
    }

    func testARetroRevisionAndItsUndoCountApartFromAutocorrections() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.retroRevision)
        counters.correctionUndone()
        XCTAssertEqual(counters.retroRevisions, 1)
        XCTAssertEqual(counters.retroUndone, 1)
        XCTAssertEqual(counters.autocorrections, 0)
        XCTAssertEqual(counters.autocorrectionsUndone, 0)
    }

    /// The chip takes back the last correction only: an undo after a revision that followed
    /// an autocorrection is the revision's.
    func testAnUndoIsCountedAgainstTheLastCorrection() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.autocorrection)
        counters.correctionApplied(.retroRevision)
        counters.correctionUndone()
        XCTAssertEqual(counters.autocorrections, 1)
        XCTAssertEqual(counters.retroRevisions, 1)
        XCTAssertEqual(counters.retroUndone, 1)
        XCTAssertEqual(counters.autocorrectionsUndone, 0)
    }

    /// One chip, one undo: a second tap (which the bar never offers) counts nothing.
    func testAChipIsUndoneOnce() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.autocorrection)
        counters.correctionUndone()
        counters.correctionUndone()
        XCTAssertEqual(counters.autocorrectionsUndone, 1)
    }

    /// The user's own shortcut is no correction, and undoing its expansion is no refusal.
    func testATextReplacementIsNeitherCountedNorItsUndo() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.textReplacement)
        counters.correctionUndone()
        XCTAssertTrue(counters.isEmpty)
    }

    func testSuggestionsPicked() {
        var counters = TypingSessionCounters()
        counters.suggestionPicked()
        counters.suggestionPicked()
        counters.suggestionPicked()
        XCTAssertEqual(counters.suggestionsPicked, 3)
    }

    /// A stale row (#1250 review): the bar was built from "conce", the user typed on to
    /// "je concern" before tapping. The keyboard counts a pick in `applyReplacement`, which
    /// only the `.ok` / `.replace` outcomes of these two gates reach (`replaceCurrentWord`,
    /// `applyUndoModeSuggestion` in KeyboardRootView, a view no test target builds), so the
    /// gates are what a stale tap must fail. The tap mirrors the view's switch on them.
    func testAStaleRowTapIsNotCountedAsAPick() {
        var counters = TypingSessionCounters()
        func tapReplacing(context: String, barWord: String) {
            if case .ok = AutocorrectReplacement.check(context: context, word: barWord) {
                counters.suggestionPicked()
            }
        }
        func tapOnUndoBar(context: String, barWord: String) {
            switch SuggestionTapRouting.decide(context: context, currentWord: barWord) {
            case .insert, .replace: counters.suggestionPicked()
            case .abort: break
            }
        }

        tapReplacing(context: "je concern", barWord: "conce")
        tapOnUndoBar(context: "je concern", barWord: "conce")
        XCTAssertEqual(counters.suggestionsPicked, 0)
        XCTAssertTrue(counters.isEmpty)

        // The same taps on a fresh row are picks.
        tapReplacing(context: "je conce", barWord: "conce")
        tapOnUndoBar(context: "je conce", barWord: "conce")
        XCTAssertEqual(counters.suggestionsPicked, 2)
    }

    func testSwitchesAreTheLastConfiguration() {
        var counters = TypingSessionCounters()
        XCTAssertFalse(counters.adaptive)
        XCTAssertFalse(counters.retro)
        counters.configured(adaptive: true, retro: false)
        counters.configured(adaptive: true, retro: true)
        XCTAssertTrue(counters.adaptive)
        XCTAssertTrue(counters.retro)
    }

    // MARK: - Sessions

    func testAnEmptySessionWritesNoLine() {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: true)
        XCTAssertNil(counters.end())
    }

    func testEndResetsTheCountsAndKeepsTheSwitches() {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: false)
        counters.keyTyped()
        counters.backspaced()
        counters.correctionApplied(.autocorrection)
        counters.suggestionPicked()
        XCTAssertNotNil(counters.end())

        XCTAssertTrue(counters.isEmpty)
        XCTAssertEqual(counters.keys, 0)
        XCTAssertTrue(counters.adaptive)
        XCTAssertFalse(counters.retro)
        // The next session starts at zero: nothing to write.
        XCTAssertNil(counters.end())
    }

    /// The chip can outlive the keyboard's disappearance: its undo in the next session is
    /// still the correction's, counted in that session.
    func testTheUndoChipCarriesIntoTheNextSession() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.retroRevision)
        _ = counters.end()
        counters.correctionUndone()
        XCTAssertEqual(counters.retroUndone, 1)
        XCTAssertEqual(counters.retroRevisions, 0)
    }

    /// A chip that outlives its session remembers that session's entry (its end, its
    /// switches), where its correction was counted, not the undoing session's (#1250 review).
    func testAnUndoInALaterSessionPointsAtTheSessionThatCountedItsCorrection() {
        let firstEnd = Date(timeIntervalSince1970: 1_800_000_000)
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: true)
        counters.correctionApplied(.retroRevision)
        _ = counters.end(at: firstEnd)
        counters.configured(adaptive: false, retro: false)
        _ = counters.end(at: firstEnd.addingTimeInterval(60)) // an empty session in between
        counters.correctionUndone()
        XCTAssertEqual(counters.undone, [
            .init(correction: .retroRevision, countedIn: .init(endedAt: firstEnd, adaptive: true, retro: true))
        ])
        // The session that recorded them hands them over once: the next starts without.
        _ = counters.end()
        XCTAssertTrue(counters.undone.isEmpty)
    }

    /// Undone in the session that made it: the correction and its undo share that session's
    /// entry, whatever the clock said when each happened.
    func testAnUndoInTheSameSessionPointsAtThatSession() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.autocorrection)
        counters.correctionUndone()
        XCTAssertEqual(counters.undone, [.init(correction: .autocorrection, countedIn: nil)])
    }

    func testATextReplacementUndoIsNotListed() {
        var counters = TypingSessionCounters()
        counters.correctionApplied(.textReplacement)
        counters.correctionUndone()
        XCTAssertTrue(counters.undone.isEmpty)
    }

    // MARK: - The line

    func testTheExactLine() throws {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: false)
        for _ in 0..<42 { counters.keyTyped() }
        for _ in 0..<3 { counters.backspaced() }
        counters.correctionApplied(.autocorrection)
        counters.correctionApplied(.autocorrection)
        counters.correctionUndone()
        counters.suggestionPicked()
        counters.correctionApplied(.retroRevision)

        let event = try XCTUnwrap(counters.end())
        XCTAssertEqual(event.name, "typingSession")
        XCTAssertEqual(event.level, .debug)
        XCTAssertEqual(event.subsystem, .keyboard)
        XCTAssertEqual(
            event.message,
            "keys=42 backspaces=3 autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=1 "
                + "retroRevisions=1 retroUndone=0 adaptive=on retro=off"
        )
        // As written to the file: level, subsystem and name before the fields.
        XCTAssertTrue(event.payload().hasPrefix("DEBUG   [keyboard] <"))
        XCTAssertTrue(event.payload().hasSuffix("> typingSession " + event.message))
    }

    func testOffSwitchesReadOff() {
        var counters = TypingSessionCounters()
        counters.keyTyped()
        XCTAssertEqual(
            counters.logFields,
            "keys=1 backspaces=0 autocorrections=0 autocorrectionsUndone=0 suggestionsPicked=0 "
                + "retroRevisions=0 retroUndone=0 adaptive=off retro=off"
        )
    }

    /// Counts and switch states only: every field is `name=value` with a number or on/off.
    func testTheLineHoldsCountsOnly() throws {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: false, retro: true)
        counters.keyTyped()
        let message = try XCTUnwrap(counters.end()).message
        for field in message.split(separator: " ") {
            let parts = field.split(separator: "=", maxSplits: 1).map(String.init)
            XCTAssertEqual(parts.count, 2, "\(field)")
            XCTAssertTrue(Int(parts[1]) != nil || parts[1] == "on" || parts[1] == "off", "\(field)")
        }
    }

    // MARK: - retroactiveCorrectionConfigured

    func testRetroactiveCorrectionConfiguredLine() {
        let event = LogEvent.retroactiveCorrectionConfigured(on: true, trigger: "viewWillAppear")
        XCTAssertEqual(event.name, "retroactiveCorrectionConfigured")
        XCTAssertEqual(event.level, .debug)
        XCTAssertEqual(event.subsystem, .keyboard)
        XCTAssertEqual(event.message, "on=true trigger=viewWillAppear")
        XCTAssertEqual(
            LogEvent.retroactiveCorrectionConfigured(on: false, trigger: "newView").message,
            "on=false trigger=newView"
        )
    }

    /// Same level and subsystem as the line it is logged beside.
    func testRetroactiveCorrectionConfiguredMatchesAdaptiveTouchConfigured() {
        let retro = LogEvent.retroactiveCorrectionConfigured(on: true, trigger: "newView")
        let adaptive = LogEvent.adaptiveTouchConfigured(on: true, trigger: "newView")
        XCTAssertEqual(retro.level, adaptive.level)
        XCTAssertEqual(retro.subsystem, adaptive.subsystem)
    }
}
