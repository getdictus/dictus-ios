// DictusAppTests/PolishHandoffDisplayConcludedTests.swift
// The keyboard leaving mid-generation neither swallows a refusal nor alerts on a
// dictation that is typed after all (#532, both reviews).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the hand-off's state lives on `DictationCoordinator`, and both
/// defects were in what it did with the keyboard's two posts.
///
/// - First review: the early post was a `polishDidFinish` read as "nothing produced".
///   The app ended the hand-off, and the final `.refused` post, with the polished text,
///   hit a cleared session. The card kept the raw.
/// - Second review: the early post then showed the not-inserted alert at once. A
///   document identifier that reads unavailable for a moment and comes back before the
///   insertion gate runs gets the text typed after all, with the alert already played
///   and no "Done".
///
/// The Island is read through `handoffIsland`, a recorder here: the hosted tests have no
/// ActivityKit activity, and what matters is what the hand-off asks the Island to show.
/// What a ready ending looks like on screen (its content, its dwell, its alert) is read
/// off the same values `LiveActivityManager.endWithResult` sends.
@MainActor
final class PolishHandoffDisplayConcludedTests: XCTestCase {

    private let raw = "rendez-vous demain dix heures"
    private let polished = "Rendez-vous demain à 10 h."
    private let token = "532-review-token"
    private let field = "1D6E6C1C-0000-0000-0000-000000000532"
    private var coordinator: DictationCoordinator { .shared }
    private var defaults: UserDefaults { AppGroup.defaults }
    private var island = IslandRecorder()

    override func setUp() async throws {
        island = IslandRecorder()
        coordinator.handoffIsland = island
        PolishedTextChannel.clear(in: defaults)
        coordinator.lastResult = raw
        coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: raw)
        coordinator.polishHandoffToken = token
        // What the keyboard writes before either of its posts.
        defaults.set(token, forKey: SharedKeys.lastPolishedHandoffToken)
    }

    override func tearDown() async throws {
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.handoffIsland = LiveActivityManager.shared
        PolishedTextChannel.clear(in: defaults)
        defaults.removeObject(forKey: SharedKeys.lastPolishedHandoffToken)
        coordinator.lastResult = nil
        coordinator.resetStatus()
    }

    // MARK: - The early signal

    /// The pill stops announcing "processing" and shows no ending: whether the text
    /// will be typed is not known yet.
    func testAnEarlySignalParksThePillWithoutAnEnding() {
        coordinator.keyboardConcludedDisplay()

        XCTAssertEqual(island.calls, [.park])
        // The display ended; the hand-off did not.
        XCTAssertTrue(coordinator.polishHandoffDisplayConcluded)
        XCTAssertNotNil(coordinator.polishHandoffSession)
        XCTAssertEqual(coordinator.lastResult, raw)
    }

    // MARK: - The second review's case

    /// Early signal, then the document identifier comes back before the insertion gate
    /// runs, and the keyboard types the text. The Island gets the ordinary "Done": one
    /// second, no alert, no sound, nothing that says "not inserted".
    func testAnEarlySignalThenTheDocumentComesBackShowsTheOrdinaryDone() throws {
        let pending = pendingDictation()
        // The identifier reads unavailable for a moment: that is what sends the early
        // signal.
        XCTAssertFalse(pending.mayInsert(into: nil, keyboardIsAttached: true))
        coordinator.keyboardConcludedDisplay()

        // It matches again by the time the generation returns: the gate lets it through.
        XCTAssertTrue(pending.mayInsert(into: field, keyboardIsAttached: true))
        PolishedTextChannel.record(.inserted(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(island.calls, [.park, .ending(.result, afterParking: true, preview: polished)])
        let ending = try XCTUnwrap(island.lastEnding)
        XCTAssertNil(LiveActivityManager.alert(for: ending), "no alert, so no sound and no expansion")
        XCTAssertEqual(ending.displayDuration, 1)
        let shown = DictusLiveActivityAttributes.ContentState.ready(preview: polished, ending: ending, voiceNote: nil)
        XCTAssertEqual(shown.phase, .ready)
        XCTAssertFalse(shown.isNotInserted)
        XCTAssertNil(shown.notInserted, "the content an inserted dictation always sent")
        // The card follows what the document received.
        XCTAssertEqual(coordinator.lastResult, polished)
        XCTAssertNil(coordinator.polishHandoffSession)
    }

    // MARK: - A real refusal still alerts

    /// The first review's case: early signal, then the generation returns and the gate
    /// refuses it. The alert still goes out, from the parked pill, and the polished text
    /// reaches the card.
    func testAnEarlySignalThenARefusalAlertsAndPutsThePolishedTextOnTheCard() throws {
        let pending = pendingDictation()
        coordinator.keyboardConcludedDisplay()

        XCTAssertFalse(pending.mayInsert(into: "another-field", keyboardIsAttached: true))
        PolishedTextChannel.record(.refused(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(island.calls, [.park, .ending(.keptInDictus, afterParking: true, preview: polished)])
        let ending = try XCTUnwrap(island.lastEnding)
        XCTAssertNotNil(LiveActivityManager.alert(for: ending), "the alert, with its sound")
        XCTAssertEqual(ending.displayDuration, 4)
        let shown = DictusLiveActivityAttributes.ContentState.ready(preview: polished, ending: ending, voiceNote: nil)
        XCTAssertTrue(shown.isNotInserted)
        XCTAssertEqual(coordinator.lastResult, polished)
        XCTAssertNil(coordinator.polishHandoffSession)
        XCTAssertFalse(coordinator.polishHandoffDisplayConcluded)
    }

    // MARK: - Without the early signal, nothing moved

    func testWithoutAnEarlySignalARefusalAlertsAsBefore() {
        PolishedTextChannel.record(.refused(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(island.calls, [.ending(.keptInDictus, afterParking: false, preview: polished)])
    }

    func testWithoutAnEarlySignalAnInsertionShowsTheOrdinaryDone() {
        PolishedTextChannel.record(.inserted(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(island.calls, [.ending(.result, afterParking: false, preview: polished)])
    }

    // MARK: - "Clear history" while the keyboard finishes (#1441)

    /// The keyboard ends, after the clear, a dictation from before it. Home does not show the
    /// text again and the App Group does not keep it. The Island shows how it ended, without
    /// the text, and never says that Dictus keeps it.
    func testADictationClearedMeanwhileDoesNotComeBackOnHome() {
        addTeardownBlock { AppGroup.defaults.removeObject(forKey: SharedKeys.clearNumber) }
        for (ending, shown) in [(PolishedTextChannel.Ending.inserted(polished), LiveActivityReadyEnding.result),
                                (.refused(polished), .notKept),
                                (.nothing, .result)] {
            island = IslandRecorder()
            coordinator.handoffIsland = island
            defaults.removeObject(forKey: SharedKeys.clearNumber)
            coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: raw)
            coordinator.polishHandoffToken = token
            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
            XCTAssertNil(coordinator.lastResult)
            // Handed over before the clear, so without its number.
            PolishedTextChannel.record(ending, clearNumber: 0, in: defaults)

            coordinator.polishHandoffFinished()

            XCTAssertNil(coordinator.lastResult, ending.logOutcome)
            XCTAssertEqual(PolishedTextChannel.read(from: defaults), .nothing, ending.logOutcome)
            XCTAssertEqual(island.calls, [.ending(shown, afterParking: false, preview: nil)])
        }
    }

    // MARK: - What must not reach the Island

    /// An early signal from another hand-off concludes nothing.
    func testAnEarlySignalWithAnotherTokenIsIgnored() {
        defaults.set("another-hand-off", forKey: SharedKeys.lastPolishedHandoffToken)
        coordinator.keyboardConcludedDisplay()

        XCTAssertEqual(island.calls, [])
        XCTAssertFalse(coordinator.polishHandoffDisplayConcluded)
        XCTAssertNotNil(coordinator.polishHandoffSession)
    }

    /// A newer dictation ends the hand-off, so the old final post cannot reach the
    /// card or the Island it now owns. The parked pill's deferred voice note alert is
    /// left for that dictation's own return to standby.
    func testANewerDictationDropsTheFinalPost() {
        coordinator.keyboardConcludedDisplay()
        coordinator.endPolishHandoff(abandonedAs: "new-dictation")

        PolishedTextChannel.record(.refused(polished), in: defaults)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(island.calls, [.park, .endParking(firePendingAlert: false)])
        XCTAssertEqual(coordinator.lastResult, raw)
    }

    // MARK: - The parked pill's deferred voice note alert (#532 third review)

    /// The watchdog ends a parked wait with no ending to show: the deferred alert fires
    /// then, and the Island gets no "Done".
    func testTheWatchdogAfterAnEarlySignalReleasesTheDeferredAlert() {
        coordinator.keyboardConcludedDisplay()

        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertEqual(island.calls, [.park, .endParking(firePendingAlert: true)])
    }

    /// A cancel does the same.
    func testACancelAfterAnEarlySignalReleasesTheDeferredAlert() {
        coordinator.keyboardConcludedDisplay()

        coordinator.endPolishHandoff(abandonedAs: "cancelled")

        XCTAssertEqual(island.calls, [.park, .endParking(firePendingAlert: true)])
    }

    /// Without an early signal nothing was parked, so there is nothing to release.
    func testACancelWithoutAnEarlySignalReleasesNothing() {
        coordinator.endPolishHandoff(abandonedAs: "cancelled")

        XCTAssertEqual(island.calls, [])
    }

    // MARK: - Helpers

    private func pendingDictation() -> PendingDictation {
        PendingDictation(
            raw: raw,
            policy: TranscriptionLanguagePolicy(
                mode: .explicit(.french),
                keyboardLanguage: .french,
                engine: .parakeet,
                modelIdentifier: "parakeet-tdt-0.6b-v3"
            ),
            recordingDuration: 4.2,
            documentIdentifier: field
        )
    }
}

/// Stands in for the Live Activity: records what the hand-off asks it to show.
@MainActor
final class IslandRecorder: PolishHandoffIsland {
    enum Call: Equatable {
        case park
        case endParking(firePendingAlert: Bool)
        case ending(LiveActivityReadyEnding, afterParking: Bool, preview: String?)
    }

    private(set) var calls: [Call] = []

    // Nonisolated so the test case can hold one as a stored default.
    nonisolated init() {}

    var lastEnding: LiveActivityReadyEnding? {
        for call in calls.reversed() {
            if case .ending(let ending, _, _) = call { return ending }
        }
        return nil
    }

    func parkAwaitingOutcome() {
        calls.append(.park)
    }

    func endParking(firePendingAlert: Bool) {
        calls.append(.endParking(firePendingAlert: firePendingAlert))
    }

    func endWithResult(preview: String?, ending: LiveActivityReadyEnding, afterParking: Bool) {
        calls.append(.ending(ending, afterParking: afterParking, preview: preview))
    }
}
