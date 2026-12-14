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
