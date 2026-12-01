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

    /// Killed in the first seconds after « Install Parakeet », before the manifest: the
    /// download starts again.
    func testChosenParakeetWithoutManifestOrFilesIsRestarted() {
        let decision = ModelRecovery.decide(Facts(handoff: .chosen))
        XCTAssertEqual(decision.action, .restarted)
        XCTAssertEqual(decision.reason, "userChoseParakeet")
        XCTAssertFalse(decision.deletesFiles)
    }

    /// A stale bar on the chosen Parakeet restarts rather than purges.
    func testStaleBarOnChosenParakeetIsRestarted() {
        XCTAssertEqual(ModelRecovery.decide(Facts(isShownAsPreparing: true, handoff: .chosen)).action, .restarted)
    }

    /// Chosen and complete on disk: adopted, as any complete model.
    func testChosenParakeetCompleteOnDiskIsAdopted() {
        XCTAssertEqual(ModelRecovery.decide(Facts(filesCompleteOnDisk: true, handoff: .chosen)).action, .adopted)
    }

    func testNothingOnDiskAndNoHandoffIsNothingToDo() {
        let decision = ModelRecovery.decide(Facts())
        XCTAssertEqual(decision.action, .none)
        XCTAssertEqual(decision.reason, "nothingOnDisk")
    }

    // MARK: - « Stay on Apple »

    /// A partial download is deleted, not resumed: a transfer, partials, a stale bar.
    func testDeclinedPartialIsDeletedNotResumed() {
        for facts in [Facts(hasUnfinishedTransfer: true, handoff: .declined),
                      Facts(hasFilesOnDisk: true, handoff: .declined),
                      Facts(isShownAsPreparing: true, handoff: .declined)] {
            XCTAssertEqual(ModelRecovery.decide(facts),
                           ModelRecovery.Decision(.purgedStale, reason: "userChoseApple", deletesFiles: true))
        }
    }

    func testDeclinedWithNothingLeftDoesNothing() {
        XCTAssertEqual(ModelRecovery.decide(Facts(handoff: .declined)),
                       ModelRecovery.Decision(.none, reason: "userChoseApple"))
    }

    /// Pierre, 2026-12-01: a complete Parakeet is kept, installed and inactive. Not yet
    /// registered: it is registered (adopted), never deleted.
    func testDeclinedCompleteNotRegisteredIsAdoptedNotDeleted() {
        let decision = ModelRecovery.decide(Facts(filesCompleteOnDisk: true, hasFilesOnDisk: true, handoff: .declined))
        XCTAssertEqual(decision, ModelRecovery.Decision(.adopted, reason: "userChoseAppleKeepsComplete"))
        XCTAssertFalse(decision.deletesFiles)
    }

    /// A failed registration in this process is left to the card's Retry, still not deleted.
    func testDeclinedCompleteAfterFailureIsLeftAlone() {
        let facts = Facts(filesCompleteOnDisk: true, failedThisProcess: true, hasFilesOnDisk: true, handoff: .declined)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "failedThisProcess"))
    }

    /// A complete model kept at the answer (already registered) is never deleted.
    func testDeclinedButRegisteredIsKept() {
        let facts = Facts(isListedAsDownloaded: true, filesCompleteOnDisk: true, hasFilesOnDisk: true, handoff: .declined)
        XCTAssertEqual(ModelRecovery.decide(facts).action, .none)
    }

    // MARK: - Offer not answered yet

    /// The last onboarding screen completes it: nothing is compiled or restarted before.
    func testAwaitingChoiceNeitherAdoptsNorRestarts() {
        XCTAssertEqual(ModelRecovery.decide(Facts(filesCompleteOnDisk: true, handoff: .awaitingChoice)),
                       ModelRecovery.Decision(.none, reason: "awaitingChoice"))
        XCTAssertEqual(ModelRecovery.decide(Facts(handoff: .awaitingChoice)).action, .none)
    }

    func testAwaitingChoiceStaleBarIsPurgedWithoutDeleting() {
        XCTAssertEqual(ModelRecovery.decide(Facts(isShownAsPreparing: true, handoff: .awaitingChoice)),
                       ModelRecovery.Decision(.purgedStale, reason: "awaitingChoice"))
    }

    /// A transfer the launch adoption is resuming stays with it, answer or not.
    func testAwaitingChoiceTransferIsLeftToTheLaunchAdoption() {
        XCTAssertEqual(ModelRecovery.decide(Facts(hasUnfinishedTransfer: true, handoff: .awaitingChoice)).reason,
                       "transferUnfinished")
    }

    // MARK: - What something else already owns

    /// A registered model, complete or not (#558's repair completes it), is never touched.
    func testListedModelIsLeftAlone() {
        let facts = Facts(isListedAsDownloaded: true, filesCompleteOnDisk: true,
                          isShownAsPreparing: true, handoff: .chosen)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "listed"))
    }

    /// An attempt running in this process: the compile of a normal download sits in exactly
    /// the "complete, not listed" state for 3 to 30 s, and must not get a second compile.
    func testAttemptInFlightIsLeftAlone() {
        let facts = Facts(hasAttemptInFlight: true, filesCompleteOnDisk: true,
                          isShownAsPreparing: true, handoff: .declined)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "attemptInFlight"))
    }

    /// A manifest still transferring belongs to #449's launch adoption.
    func testUnfinishedTransferIsLeftToTheLaunchAdoption() {
        let facts = Facts(hasUnfinishedTransfer: true, isShownAsPreparing: true, handoff: .chosen)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "transferUnfinished"))
    }

    /// A failure in this process leaves the card's Retry to the user, not to every return
    /// to the foreground.
    func testFailureInThisProcessIsLeftToRetry() {
        let facts = Facts(filesCompleteOnDisk: true, failedThisProcess: true, handoff: .chosen)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "failedThisProcess"))
    }

    // MARK: - Where the offer stands

    func testHandoffFollowsTheAnswerForParakeetOnly() {
        let suiteName = "ModelRecoveryTests"
        UserDefaults().removePersistentDomain(forName: suiteName)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }
        guard let defaults = UserDefaults(suiteName: suiteName) else { return XCTFail("no suite") }
        let parakeet = ModelInfo.parakeetV3Identifier

        XCTAssertEqual(ModelRecovery.handoff(for: parakeet, in: defaults), .none)
        ParakeetHandoff.markOffered(in: defaults)
        XCTAssertEqual(ModelRecovery.handoff(for: parakeet, in: defaults), .awaitingChoice)
        ParakeetHandoff.choose(.parakeet, in: defaults)
        XCTAssertEqual(ModelRecovery.handoff(for: parakeet, in: defaults), .chosen)
        XCTAssertEqual(ModelRecovery.handoff(for: "openai_whisper-small", in: defaults), .none)
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertEqual(ModelRecovery.handoff(for: parakeet, in: defaults), .declined)

        // An engine picked on the Models page ends it all: the general rule again.
        ParakeetHandoff.recordModelsPageChoice(.apple, in: defaults)
        XCTAssertEqual(ModelRecovery.handoff(for: parakeet, in: defaults), .none)
    }
}
