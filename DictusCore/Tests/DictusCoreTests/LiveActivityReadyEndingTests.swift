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

    // MARK: - The keyboard leaving mid-generation (#532 review)

    /// The early signal shows the notice at once: the document is out of reach and the
    /// raw is already on the card.
    func testAnEarlyDisplaySignalShowsTheKeptInDictusNotice() {
        XCTAssertEqual(LiveActivityReadyEnding.atDisplayConcluded, .keptInDictus)
    }

    /// After it, the final post leaves the Island alone whatever it carries: the refusal
    /// was already told, and a "Done" for a document that came back would replay a
    /// dictation the Island has moved on from.
    func testAfterAnEarlySignalTheFinalPostLeavesTheIslandAlone() {
        for ending: PolishedTextChannel.Ending in [.refused("a"), .inserted("a"), .nothing] {
            XCTAssertNil(LiveActivityReadyEnding.atFinish(ending, displayConcluded: true), "\(ending)")
        }
    }

    /// Without one, the final post shows exactly what it showed before the review.
    func testWithoutAnEarlySignalTheFinalPostShowsItsEnding() {
        XCTAssertEqual(LiveActivityReadyEnding.atFinish(.refused("a"), displayConcluded: false), .keptInDictus)
        XCTAssertEqual(LiveActivityReadyEnding.atFinish(.inserted("a"), displayConcluded: false), .result)
        XCTAssertEqual(LiveActivityReadyEnding.atFinish(.nothing, displayConcluded: false), .result)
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
}
