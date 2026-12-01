// DictusCore/Tests/DictusCoreTests/ParakeetHandoffTests.swift
import XCTest
@testable import DictusCore

/// #1057, design v3 (Pierre, 2026-12-01 evening): the last onboarding step's Oui / Non about
/// the recommended model, the switch once it is ready, and Home's card.
final class ParakeetHandoffTests: XCTestCase {

    private var defaults: UserDefaults!
    private let suiteName = "ParakeetHandoffTests"
    private let turbo = "openai_whisper-large-v3-v20240930_turbo_632MB"

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suiteName)
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        UserDefaults().removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func decide(isPending: Bool = true, choice: SpeechEngineChoice = .apple, modelReady: Bool = true,
                        dictationActive: Bool = false,
                        voiceNotesRunning: Bool = false) -> ParakeetHandoff.SwitchDecision {
        ParakeetHandoff.decideSwitch(isPending: isPending, choice: choice, modelReady: modelReady,
                                     dictationActive: dictationActive, voiceNotesRunning: voiceNotesRunning)
    }

    // MARK: - The answer

    func testOfferAloneIsNoPromise() {
        ParakeetHandoff.markOffered(model: ModelInfo.parakeetV3Identifier, in: defaults)
        XCTAssertEqual(ParakeetHandoff.offer(in: defaults), .awaitingChoice)
        XCTAssertEqual(ParakeetHandoff.offeredModel(in: defaults), ModelInfo.parakeetV3Identifier)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
    }

    func testOuiRecordsThePromiseAndKeepsTheModel() {
        ParakeetHandoff.markOffered(model: turbo, in: defaults)
        ParakeetHandoff.choose(.recommendedModel, in: defaults)
        XCTAssertTrue(ParakeetHandoff.isPending(in: defaults))
        XCTAssertNil(ParakeetHandoff.offer(in: defaults))
        XCTAssertEqual(ParakeetHandoff.offeredModel(in: defaults), turbo)
    }

    /// Non: no promise, so nothing ever switches. Nothing here cancels the download: the
    /// model lands installed and inactive.
    func testNonRecordsTheRefusalAndNoPromise() {
        ParakeetHandoff.markOffered(model: ModelInfo.parakeetV3Identifier, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
        XCTAssertEqual(ParakeetHandoff.offer(in: defaults), .declined)
        XCTAssertEqual(ParakeetHandoff.offeredModel(in: defaults), ModelInfo.parakeetV3Identifier, "the card names it")
        XCTAssertEqual(decide(isPending: ParakeetHandoff.isPending(in: defaults), modelReady: true),
                       .skipped(reason: "noPromise"))
    }

    func testModelsPageChoiceEndsOfferAndPromise() {
        ParakeetHandoff.markOffered(model: turbo, in: defaults)
        ParakeetHandoff.choose(.recommendedModel, in: defaults)
        ParakeetHandoff.recordModelsPageChoice(.apple, in: defaults)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
        XCTAssertNil(ParakeetHandoff.offer(in: defaults))
        XCTAssertNil(ParakeetHandoff.offeredModel(in: defaults))
    }

    // MARK: - The switch

    /// Oui and the download already done: switch at once.
    func testOuiWithModelReadySwitches() {
        XCTAssertEqual(decide(), .switched)
    }

    /// Oui while the download runs: nothing until the compile, then the switch.
    func testOuiWhileDownloadingWaitsThenSwitches() {
        XCTAssertEqual(decide(modelReady: false), .skipped(reason: "modelNotReady"))
        XCTAssertEqual(decide(modelReady: true), .switched)
    }

    /// Never during a dictation or a transcription, keyboard or app alike: both run in the app.
    func testDefersWhileDictating() {
        XCTAssertEqual(decide(dictationActive: true), .deferred(reason: "dictationActive"))
    }

    func testDefersWhileTheVoiceNoteQueueRuns() {
        XCTAssertEqual(decide(voiceNotesRunning: true), .deferred(reason: "voiceNoteQueueRunning"))
    }

    func testAlreadyOnADownloadedModelNoSwitch() {
        XCTAssertEqual(decide(choice: .downloadedModel), .skipped(reason: "notOnApple"))
    }

    func testActiveStatusesAreTheOnesThatDefer() {
        let active = DictationStatus.allCases.filter(ParakeetHandoff.isDictationActive)
        XCTAssertEqual(Set(active), [.requested, .recording, .transcribing, .processing])
    }

    func testSwitchKeepsThePromise() {
        ParakeetHandoff.markOffered(model: turbo, in: defaults)
        ParakeetHandoff.choose(.recommendedModel, in: defaults)
        ParakeetHandoff.recordSwitch(in: defaults)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
    }

    // MARK: - Home's card

    func testCardOnlyAfterNon() {
        XCTAssertFalse(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: true))
        ParakeetHandoff.markOffered(model: turbo, in: defaults)
        XCTAssertFalse(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: true))
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertTrue(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: true))
        // Another engine dictates (picked on Models): the card has nothing left to offer.
        XCTAssertFalse(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: false))
    }

    func testCardStaysClosed() {
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.dismissTryCard(in: defaults)
        XCTAssertFalse(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: true))
    }

    /// The question and the card name the recommended model, Whisper Turbo included.
    func testOfferedModelHasADisplayName() {
        for model in [ModelInfo.parakeetV3Identifier, turbo] {
            XCTAssertFalse(ModelInfo.forIdentifier(model)?.displayName.isEmpty ?? true, model)
        }
    }
}
