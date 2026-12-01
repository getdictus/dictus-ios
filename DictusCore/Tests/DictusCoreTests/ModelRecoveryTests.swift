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

    /// Oui, then killed: complete files are adopted; the switch follows the compile.
    func testCompleteFilesOfTheChosenModelAreAdopted() {
        XCTAssertEqual(ModelRecovery.decide(Facts(filesCompleteOnDisk: true, userChoseThisModel: true)).action,
                       .adopted)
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

    /// Oui, then killed in the first seconds, before the manifest: the download starts again.
    func testChosenModelWithoutManifestOrFilesIsRestarted() {
        let decision = ModelRecovery.decide(Facts(userChoseThisModel: true))
        XCTAssertEqual(decision.action, .restarted)
        XCTAssertEqual(decision.reason, "userSaidYes")
    }

    /// A stale bar on the chosen model restarts rather than purges.
    func testStaleBarOnChosenModelIsRestarted() {
        XCTAssertEqual(ModelRecovery.decide(Facts(isShownAsPreparing: true, userChoseThisModel: true)).action,
                       .restarted)
    }

    /// Non (or no answer yet): nothing on disk is never restarted.
    func testNothingOnDiskWithoutOuiIsNothingToDo() {
        let decision = ModelRecovery.decide(Facts())
        XCTAssertEqual(decision.action, .none)
        XCTAssertEqual(decision.reason, "nothingOnDisk")
    }

    // MARK: - What something else already owns

    /// A registered model, complete or not (#558's repair completes it), is never touched.
    func testListedModelIsLeftAlone() {
        let facts = Facts(isListedAsDownloaded: true, filesCompleteOnDisk: true,
                          isShownAsPreparing: true, userChoseThisModel: true)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "listed"))
    }

    /// An attempt running in this process: the compile of a normal download sits in exactly
    /// the "complete, not listed" state for 3 to 30 s, and must not get a second compile.
    func testAttemptInFlightIsLeftAlone() {
        let facts = Facts(hasAttemptInFlight: true, filesCompleteOnDisk: true,
                          isShownAsPreparing: true, userChoseThisModel: true)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "attemptInFlight"))
    }

    /// A manifest still transferring belongs to #449's launch adoption: a partial download
    /// resumes whatever the answer, Non included, as before #1139.
    func testUnfinishedTransferIsLeftToTheLaunchAdoption() {
        for chose in [false, true] {
            let facts = Facts(hasUnfinishedTransfer: true, isShownAsPreparing: true, userChoseThisModel: chose)
            XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "transferUnfinished"))
        }
    }

    /// A failure in this process leaves the card's Retry to the user, not to every return
    /// to the foreground.
    func testFailureInThisProcessIsLeftToRetry() {
        let facts = Facts(filesCompleteOnDisk: true, failedThisProcess: true, userChoseThisModel: true)
        XCTAssertEqual(ModelRecovery.decide(facts), ModelRecovery.Decision(.none, reason: "failedThisProcess"))
    }

    // MARK: - Which model the user chose

    func testUserChoseFollowsTheAnswerAndTheOfferedModel() {
        let suiteName = "ModelRecoveryTests"
        UserDefaults().removePersistentDomain(forName: suiteName)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }
        guard let defaults = UserDefaults(suiteName: suiteName) else { return XCTFail("no suite") }
        let turbo = "openai_whisper-large-v3-v20240930_turbo_632MB"

        ParakeetHandoff.markOffered(model: turbo, in: defaults)
        XCTAssertFalse(ModelRecovery.userChose(turbo, in: defaults), "no answer yet")
        ParakeetHandoff.choose(.recommendedModel, in: defaults)
        XCTAssertTrue(ModelRecovery.userChose(turbo, in: defaults))
        XCTAssertFalse(ModelRecovery.userChose(ModelInfo.parakeetV3Identifier, in: defaults), "another model")

        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertFalse(ModelRecovery.userChose(turbo, in: defaults), "Non")
    }
}
