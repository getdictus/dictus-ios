// DictusCore/Tests/DictusCoreTests/ModelRecoveryTests.swift
import XCTest
@testable import DictusCore

/// #1057: what the app does for a model download a killed process left behind.
final class ModelRecoveryTests: XCTestCase {

    private typealias Facts = ModelRecovery.Facts

    // MARK: - The four outcomes

    /// Case (c) measured: the transfer finished in the background, the manifest is gone,
    /// the files are complete and the model is not registered.
    func testCompleteFilesNotListedAreAdopted() {
        let decision = ModelRecovery.decide(Facts(filesCompleteOnDisk: true))
        XCTAssertEqual(decision.action, .adopted)
        XCTAssertEqual(decision.reason, "filesCompleteNotListed")
    }

    /// The same process: the screen still shows the 26 % it was seeded with. Complete files
    /// win over the stale bar: the model is adopted, not purged.
    func testStaleBarOverCompleteFilesIsAdoptedNotPurged() {
        let decision = ModelRecovery.decide(Facts(filesCompleteOnDisk: true, isShownAsPreparing: true))
        XCTAssertEqual(decision.action, .adopted)
    }

    /// A bar no transfer, attempt or file backs.
    func testStaleDownloadingStateIsPurged() {
        let decision = ModelRecovery.decide(Facts(isShownAsPreparing: true))
        XCTAssertEqual(decision.action, .purgedStale)
        XCTAssertEqual(decision.reason, "noTransferNoFiles")
    }

    /// Killed in the first seconds, before the manifest: the handoff's download starts again.
    func testHandoffWithoutManifestOrFilesIsRestarted() {
        let decision = ModelRecovery.decide(Facts(isHandoffTarget: true))
        XCTAssertEqual(decision.action, .restarted)
        XCTAssertEqual(decision.reason, "handoffWithoutDownload")
    }

    /// A stale bar on the handoff's model restarts rather than purges.
    func testStaleBarOnHandoffTargetIsRestarted() {
        XCTAssertEqual(ModelRecovery.decide(Facts(isShownAsPreparing: true, isHandoffTarget: true)).action,
                       .restarted)
    }

    func testNothingOnDiskAndNoHandoffIsNothingToDo() {
        let decision = ModelRecovery.decide(Facts())
        XCTAssertEqual(decision.action, .none)
        XCTAssertEqual(decision.reason, "nothingOnDisk")
    }

    // MARK: - What something else already owns

    /// A registered model, complete or not (#558's repair completes it), is never touched.
    func testListedModelIsLeftAlone() {
        let facts = Facts(isListedAsDownloaded: true, filesCompleteOnDisk: true,
                          isShownAsPreparing: true, isHandoffTarget: true)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "listed"))
    }

    /// An attempt running in this process: the compile of a normal download sits in exactly
    /// the "complete, not listed" state for 3 to 30 s, and must not get a second compile.
    func testAttemptInFlightIsLeftAlone() {
        let facts = Facts(hasAttemptInFlight: true, filesCompleteOnDisk: true,
                          isShownAsPreparing: true, isHandoffTarget: true)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "attemptInFlight"))
    }

    /// A manifest still transferring belongs to #449's launch adoption.
    func testUnfinishedTransferIsLeftToTheLaunchAdoption() {
        let facts = Facts(hasUnfinishedTransfer: true, isShownAsPreparing: true, isHandoffTarget: true)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "transferUnfinished"))
    }

    /// A failure in this process leaves the card's Retry to the user, not to every return
    /// to the foreground.
    func testFailureInThisProcessIsLeftToRetry() {
        let facts = Facts(filesCompleteOnDisk: true, failedThisProcess: true, isHandoffTarget: true)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "failedThisProcess"))
    }

    // MARK: - Handoff target

    func testHandoffTargetIsParakeetWithTheMarkerOnly() {
        let suiteName = "ModelRecoveryTests"
        UserDefaults().removePersistentDomain(forName: suiteName)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }
        guard let defaults = UserDefaults(suiteName: suiteName) else { return XCTFail("no suite") }

        XCTAssertFalse(ModelRecovery.isHandoffTarget("parakeet-tdt-0.6b-v3", in: defaults))
        ParakeetHandoff.choose(.parakeet, in: defaults)
        XCTAssertTrue(ModelRecovery.isHandoffTarget("parakeet-tdt-0.6b-v3", in: defaults))
        XCTAssertFalse(ModelRecovery.isHandoffTarget("openai_whisper-small", in: defaults))

        // The user picking an engine on the Models page ends the handoff, so nothing restarts.
        ParakeetHandoff.recordModelsPageChoice(.apple, in: defaults)
        XCTAssertFalse(ModelRecovery.isHandoffTarget("parakeet-tdt-0.6b-v3", in: defaults))
    }
}
