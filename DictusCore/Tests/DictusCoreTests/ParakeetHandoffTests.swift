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

    // MARK: - The card's « Utiliser » (2026-12-01 night)

    /// Non, then « Utiliser » while the model is still downloading: the promise is recorded,
    /// nothing switches until it is ready, then it switches.
    func testCardUseWhileNotReadyWaitsThenSwitches() {
        ParakeetHandoff.markOffered(model: turbo, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.useFromCard(in: defaults)
        let pending = ParakeetHandoff.isPending(in: defaults)
        XCTAssertTrue(pending)
        XCTAssertEqual(decide(isPending: pending, modelReady: false), .skipped(reason: "modelNotReady"))
        XCTAssertEqual(decide(isPending: pending, modelReady: true), .switched)
    }

    /// Non, then « Utiliser » with the model ready: the switch is immediate.
    func testCardUseWhenReadySwitchesAtOnce() {
        ParakeetHandoff.markOffered(model: ModelInfo.parakeetV3Identifier, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.useFromCard(in: defaults)
        XCTAssertEqual(decide(isPending: ParakeetHandoff.isPending(in: defaults), modelReady: true), .switched)
    }

    /// The card goes for good after « Utiliser », even before the switch.
    func testCardHiddenAfterUse() {
        ParakeetHandoff.markOffered(model: turbo, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertTrue(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: true))
        ParakeetHandoff.useFromCard(in: defaults)
        XCTAssertFalse(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: true))
        // Still closed if the offer were ever declined again.
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertFalse(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: true))
    }

    // MARK: - The Models tab after Non

    /// After Non (or before any answer) the offered model's download or preparation is not
    /// the user's choice: no full-screen preparation screen on Models.
    func testModelsShowsNoFullScreenForTheUnchosenOffer() {
        let parakeet = ModelInfo.parakeetV3Identifier
        ParakeetHandoff.markOffered(model: parakeet, in: defaults)
        XCTAssertTrue(ParakeetHandoff.isUnchosenOfferPreparation(parakeet, in: defaults), "not answered")
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertTrue(ParakeetHandoff.isUnchosenOfferPreparation(parakeet, in: defaults), "Non")
        XCTAssertFalse(ParakeetHandoff.isUnchosenOfferPreparation(turbo, in: defaults), "another model")
        // Nothing selects it by itself: there is no promise.
        XCTAssertEqual(decide(isPending: ParakeetHandoff.isPending(in: defaults), modelReady: true),
                       .skipped(reason: "noPromise"))
    }

    /// After Oui or the card's « Utiliser », the preparation is the user's choice again.
    func testModelsShowsTheFullScreenOnceChosen() {
        let parakeet = ModelInfo.parakeetV3Identifier
        ParakeetHandoff.markOffered(model: parakeet, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.useFromCard(in: defaults)
        XCTAssertFalse(ParakeetHandoff.isUnchosenOfferPreparation(parakeet, in: defaults))
    }

    /// A tap on the ready model on Models selects it, as for any model: the choice names
    /// the downloaded model and the offer ends.
    func testTapOnReadyModelSelectsIt() {
        ParakeetHandoff.markOffered(model: ModelInfo.parakeetV3Identifier, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        SpeechEngineChoice.write(.apple, to: defaults)
        ParakeetHandoff.recordModelsPageChoice(.downloadedModel, in: defaults)
        XCTAssertEqual(SpeechEngineChoice.read(from: defaults), .downloadedModel)
        XCTAssertFalse(ParakeetHandoff.isUnchosenOfferPreparation(ModelInfo.parakeetV3Identifier, in: defaults))
        XCTAssertFalse(ParakeetHandoff.showsTryCard(in: defaults, appleDictates: false))
    }

    /// A download the user starts on Models ends the offer about that model only.
    func testDownloadStartedFromModelsEndsTheOfferAboutThatModel() {
        let parakeet = ModelInfo.parakeetV3Identifier
        ParakeetHandoff.markOffered(model: parakeet, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.endOffer(ifAbout: turbo, in: defaults)
        XCTAssertEqual(ParakeetHandoff.offer(in: defaults), .declined)
        ParakeetHandoff.endOffer(ifAbout: parakeet, in: defaults)
        XCTAssertNil(ParakeetHandoff.offer(in: defaults))
        XCTAssertFalse(ParakeetHandoff.isUnchosenOfferPreparation(parakeet, in: defaults))
    }

    /// « Utiliser », then « Annuler le téléchargement »: no promise left, so the recovery
    /// does not restart it and nothing switches. Another model's cancel changes nothing.
    func testCancellingTheChosenModelsDownloadEndsThePromise() {
        let parakeet = ModelInfo.parakeetV3Identifier
        ParakeetHandoff.markOffered(model: parakeet, in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.useFromCard(in: defaults)
        ParakeetHandoff.forget(ifAbout: turbo, in: defaults)
        XCTAssertTrue(ModelRecovery.userChose(parakeet, in: defaults))
        ParakeetHandoff.forget(ifAbout: parakeet, in: defaults)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
        XCTAssertFalse(ModelRecovery.userChose(parakeet, in: defaults))
    }

    /// The question and the card name the recommended model, Whisper Turbo included.
    func testOfferedModelHasADisplayName() {
        for model in [ModelInfo.parakeetV3Identifier, turbo] {
            XCTAssertFalse(ModelInfo.forIdentifier(model)?.displayName.isEmpty ?? true, model)
        }
    }
}
