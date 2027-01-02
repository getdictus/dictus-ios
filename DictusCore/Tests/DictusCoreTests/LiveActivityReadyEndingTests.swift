import XCTest
@testable import DictusCore

/// What the Live Activity says about a finished keyboard dictation (#532).
///
/// Before #532 a refused insertion got the same one-second "Done" as one that landed.
/// These tests pin the three halves of the fix: the refusal is told apart, the inserted
/// path is unchanged, and the log the refusal is diagnosed from still says what it said.
final class LiveActivityReadyEndingTests: XCTestCase {

    // MARK: - The refused ending

    func testARefusedInsertionIsKeptInDictus() {
        XCTAssertEqual(LiveActivityReadyEnding(handoff: .refused("salut")), .keptInDictus)
    }

    func testARefusedInsertionStaysLongerThanTheSuccessFlash() {
        let refused = LiveActivityReadyEnding(handoff: .refused("salut"))
        XCTAssertEqual(refused.displayDuration, 4)
        XCTAssertGreaterThan(refused.displayDuration, LiveActivityReadyEnding.result.displayDuration)
    }

    func testARefusedInsertionMarksTheContentNotInserted() {
        XCTAssertEqual(LiveActivityReadyEnding(handoff: .refused("salut")).notInsertedFlag, true)
    }

    // MARK: - The inserted ending is unchanged

    func testAnInsertedDictationKeepsTheOneSecondFlash() {
        let inserted = LiveActivityReadyEnding(handoff: .inserted("salut"))
        XCTAssertEqual(inserted, .result)
        XCTAssertEqual(inserted.displayDuration, 1)
    }

    /// Nil, not false: the content an inserted dictation sends must be the one it sent
    /// before #532, field for field.
    func testAnInsertedDictationAddsNothingToTheContent() {
        XCTAssertNil(LiveActivityReadyEnding(handoff: .inserted("salut")).notInsertedFlag)
    }

    /// Out of #532's scope on purpose: an armed mode that produced nothing explains
    /// itself in the keyboard, and the early post cannot know the generation's result.
    func testNothingProducedKeepsTheOrdinaryEnding() {
        XCTAssertEqual(LiveActivityReadyEnding(handoff: .nothing), .result)
    }

    // MARK: - The automatic presentation (#532 review)

    /// The pill holds one fact; the alert expands the island so the user also reads
    /// where the text is, without a long press.
    func testOnlyARefusalAlerts() {
        XCTAssertTrue(LiveActivityReadyEnding.keptInDictus.alertsUser)
        XCTAssertFalse(LiveActivityReadyEnding.result.alertsUser)
    }

    // MARK: - The keyboard leaving mid-generation (#532 second review)

    /// The pill parked on standby by the early signal can show the outcome the final
    /// post carries: the typed "Done", or the kept-in-Dictus alert.
    func testAParkedPillCanShowTheDeferredOutcome() {
        var machine = LiveActivityStateMachine()
        machine.forcePhase(.processing)
        XCTAssertTrue(machine.transition(to: .standby), "the early signal parks the pill")

        XCTAssertTrue(machine.resumeForDeferredOutcome())
        XCTAssertEqual(machine.currentPhase, .ready)
        XCTAssertTrue(machine.transition(to: .standby), "the dwell still brings it home")
    }

    /// Only from standby: a pill a newer dictation is recording on, or one already
    /// showing a result, belongs to someone else.
    func testTheDeferredOutcomeLeavesAnyOtherPhaseAlone() {
        for phase: LiveActivityStateMachine.Phase in [.idle, .recording, .transcribing, .processing, .ready, .failed] {
            var machine = LiveActivityStateMachine()
            machine.forcePhase(phase)
            XCTAssertFalse(machine.resumeForDeferredOutcome(), "\(phase)")
            XCTAssertEqual(machine.currentPhase, phase)
        }
    }

    /// The named entry widens nothing else: an ordinary `endWithResult` from standby is
    /// still the stale result #42 rejects.
    func testStandbyToReadyIsStillRejectedForOrdinaryResults() {
        var machine = LiveActivityStateMachine()
        machine.forcePhase(.standby)
        XCTAssertFalse(machine.transition(to: .ready))
        XCTAssertEqual(machine.currentPhase, .standby)
    }

    // MARK: - The log keeps its three values

    /// The Island now reads the ending, and must not have moved what the log says about
    /// it: `outcome=inserted` appears only for a dictation the document received.
    func testTheLogStillHasThreeValuesAndOnlyAnInsertionSaysInserted() {
        let cases: [(PolishedTextChannel.Ending, String, LiveActivityReadyEnding)] = [
            (.inserted("a"), "inserted", .result),
            (.refused("a"), "refused-with-text", .keptInDictus),
            (.nothing, "not-inserted", .result)
        ]
        XCTAssertEqual(Set(cases.map(\.1)).count, 3)
        for (ending, log, island) in cases {
            XCTAssertEqual(ending.logOutcome, log, "\(ending)")
            XCTAssertEqual(LiveActivityReadyEnding(handoff: ending), island, "\(ending)")
        }
    }

    // MARK: - After "Clear history" (#1441)

    /// Nothing keeps the text any more: the notice still says it was not typed, and never that
    /// Dictus keeps it.
    func testARefusalAfterAClearDoesNotSayTheTextIsKept() {
        let refused = LiveActivityReadyEnding(handoff: .refused("salut"), historyCleared: true)
        XCTAssertEqual(refused, .notKept)
        XCTAssertTrue(refused.alertsUser)
        XCTAssertEqual(refused.displayDuration, LiveActivityReadyEnding.keptInDictus.displayDuration)
        XCTAssertEqual(refused.notInsertedFlag, true)
        XCTAssertEqual(refused.historyClearedFlag, true)
    }

    func testAClearChangesNoOtherEnding() {
        XCTAssertEqual(LiveActivityReadyEnding(handoff: .inserted("salut"), historyCleared: true), .result)
        XCTAssertEqual(LiveActivityReadyEnding(handoff: .nothing, historyCleared: true), .result)
        XCTAssertNil(LiveActivityReadyEnding(handoff: .refused("salut")).historyClearedFlag)
    }
}
