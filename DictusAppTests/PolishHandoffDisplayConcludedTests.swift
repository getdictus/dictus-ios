// DictusAppTests/PolishHandoffDisplayConcludedTests.swift
// The keyboard leaving mid-generation no longer swallows the refusal (#532 review).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the hand-off's state lives on `DictationCoordinator`, and the
/// defect was in what it forgot. Before the fix the keyboard's early post was a
/// `polishDidFinish` read as "nothing produced": the app ended the hand-off, and the
/// final `.refused` post — with the polished text — hit a cleared session. The card kept
/// the raw. These tests drive the two posts in the order the keyboard sends them.
@MainActor
final class PolishHandoffDisplayConcludedTests: XCTestCase {

    private let raw = "rendez-vous demain dix heures"
    private let polished = "Rendez-vous demain à 10 h."
    private let token = "532-review-token"
    private var coordinator: DictationCoordinator { .shared }
    private var defaults: UserDefaults { AppGroup.defaults }

    override func setUp() async throws {
        PolishedTextChannel.clear(in: defaults)
        coordinator.lastResult = raw
        coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: raw)
        coordinator.polishHandoffToken = token
        // What the keyboard writes before either of its posts.
        defaults.set(token, forKey: SharedKeys.lastPolishedHandoffToken)
    }

    override func tearDown() async throws {
        coordinator.endPolishHandoff(abandonedAs: nil)
        PolishedTextChannel.clear(in: defaults)
        defaults.removeObject(forKey: SharedKeys.lastPolishedHandoffToken)
        coordinator.lastResult = nil
        coordinator.resetStatus()
    }

    /// The case the review filed: early signal, then the generation returns and the
    /// insertion gate refuses it.
    func testAnEarlySignalThenARefusalPutsThePolishedTextOnTheCard() {
        coordinator.keyboardConcludedDisplay()

        // The display ended; the hand-off did not.
        XCTAssertTrue(coordinator.polishHandoffDisplayConcluded)
        XCTAssertNotNil(coordinator.polishHandoffSession)
        XCTAssertEqual(coordinator.lastResult, raw)

        PolishedTextChannel.record(.refused(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(coordinator.lastResult, polished)
        XCTAssertNil(coordinator.polishHandoffSession)
        XCTAssertFalse(coordinator.polishHandoffDisplayConcluded)
    }

    /// The document became reachable again before the generation returned, and the
    /// keyboard typed it: the card follows what the document received.
    func testAnEarlySignalThenAnInsertionStillReachesTheCard() {
        coordinator.keyboardConcludedDisplay()
        PolishedTextChannel.record(.inserted(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(coordinator.lastResult, polished)
        XCTAssertNil(coordinator.polishHandoffSession)
    }

    /// An early signal from another hand-off concludes nothing.
    func testAnEarlySignalWithAnotherTokenIsIgnored() {
        defaults.set("another-hand-off", forKey: SharedKeys.lastPolishedHandoffToken)
        coordinator.keyboardConcludedDisplay()

        XCTAssertFalse(coordinator.polishHandoffDisplayConcluded)
        XCTAssertNotNil(coordinator.polishHandoffSession)
    }

    /// A newer dictation ends the hand-off, so the old final post cannot reach the
    /// card or the Island it now owns.
    func testANewerDictationDropsTheFinalPost() {
        coordinator.keyboardConcludedDisplay()
        coordinator.endPolishHandoff(abandonedAs: "new-dictation")

        PolishedTextChannel.record(.refused(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(coordinator.lastResult, raw)
    }
}
