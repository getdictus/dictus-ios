// DictusCore/Tests/DictusCoreTests/ParakeetHandoffTests.swift
import XCTest
@testable import DictusCore

/// #1057 (Pierre's decision 2026-12-01): the last onboarding screen's answer about Parakeet,
/// the switch once it is ready, and what Home says.
final class ParakeetHandoffTests: XCTestCase {

    private var defaults: UserDefaults!
    private let suiteName = "ParakeetHandoffTests"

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

    private func decide(isPending: Bool = true, choice: SpeechEngineChoice = .apple, parakeetReady: Bool = true,
                        dictationActive: Bool = false,
                        voiceNotesRunning: Bool = false) -> ParakeetHandoff.SwitchDecision {
        ParakeetHandoff.decideSwitch(isPending: isPending, choice: choice, parakeetReady: parakeetReady,
                                     dictationActive: dictationActive, voiceNotesRunning: voiceNotesRunning)
    }

    // MARK: - The answer

    func testOfferAloneIsNoPromise() {
        ParakeetHandoff.markOffered(in: defaults)
        XCTAssertEqual(ParakeetHandoff.offer(in: defaults), .awaitingChoice)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
    }

    func testChoosingParakeetRecordsThePromiseAndClosesTheOffer() {
        ParakeetHandoff.markOffered(in: defaults)
        ParakeetHandoff.choose(.parakeet, in: defaults)
        XCTAssertTrue(ParakeetHandoff.isPending(in: defaults))
        XCTAssertNil(ParakeetHandoff.offer(in: defaults))
    }

    func testChoosingAppleRecordsTheRefusalAndNoPromise() {
        ParakeetHandoff.markOffered(in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
        XCTAssertEqual(ParakeetHandoff.offer(in: defaults), .declined)
    }

    func testModelsPageChoiceEndsOfferAndPromise() {
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.recordModelsPageChoice(.apple, in: defaults)
        XCTAssertNil(ParakeetHandoff.offer(in: defaults))
        ParakeetHandoff.choose(.parakeet, in: defaults)
        ParakeetHandoff.recordModelsPageChoice(.apple, in: defaults)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
    }

    // MARK: - The switch

    /// Choice Parakeet, Parakeet compiled, nothing running: switch.
    func testSwitchesOnceParakeetIsReady() {
        XCTAssertEqual(decide(), .switched)
    }

    func testWaitsForTheCompile() {
        XCTAssertEqual(decide(parakeetReady: false), .skipped(reason: "parakeetNotReady"))
    }

    /// Never during a dictation or a transcription, keyboard or app alike: both run in the app.
    func testDefersWhileDictating() {
        XCTAssertEqual(decide(dictationActive: true), .deferred(reason: "dictationActive"))
    }

    func testDefersWhileTheVoiceNoteQueueRuns() {
        XCTAssertEqual(decide(voiceNotesRunning: true), .deferred(reason: "voiceNoteQueueRunning"))
    }

    /// Choice Apple, or the user picked an engine on Models: no promise, nothing happens.
    func testNoPromiseNoSwitch() {
        XCTAssertEqual(decide(isPending: false), .skipped(reason: "noPromise"))
    }

    /// « Stay on Apple » with Parakeet already complete: kept and ready, but inactive. The
    /// refusal cleared the promise, so its compile ending never switches.
    func testStayingOnAppleNeverSwitchesEvenWithParakeetReady() {
        ParakeetHandoff.markOffered(in: defaults)
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertEqual(decide(isPending: ParakeetHandoff.isPending(in: defaults), parakeetReady: true),
                       .skipped(reason: "noPromise"))
    }

    func testAlreadyOnADownloadedModelNoSwitch() {
        XCTAssertEqual(decide(choice: .downloadedModel), .skipped(reason: "notOnApple"))
    }

    func testActiveStatusesAreTheOnesThatDefer() {
        let active = DictationStatus.allCases.filter(ParakeetHandoff.isDictationActive)
        XCTAssertEqual(Set(active), [.requested, .recording, .transcribing, .processing])
    }

    /// The switch keeps the promise and leaves one notice, taken once.
    func testSwitchLeavesOneNotice() {
        ParakeetHandoff.choose(.parakeet, in: defaults)
        XCTAssertFalse(ParakeetHandoff.takeSwitchNotice(in: defaults))
        ParakeetHandoff.recordSwitch(in: defaults)
        XCTAssertFalse(ParakeetHandoff.isPending(in: defaults))
        XCTAssertTrue(ParakeetHandoff.takeSwitchNotice(in: defaults))
        XCTAssertFalse(ParakeetHandoff.takeSwitchNotice(in: defaults))
    }

    // MARK: - Home's card

    func testTryParakeetCardOnlyAfterStayingOnApple() {
        XCTAssertFalse(ParakeetHandoff.showsTryParakeetCard(in: defaults, appleDictates: true))
        ParakeetHandoff.markOffered(in: defaults)
        XCTAssertFalse(ParakeetHandoff.showsTryParakeetCard(in: defaults, appleDictates: true))
        ParakeetHandoff.choose(.apple, in: defaults)
        XCTAssertTrue(ParakeetHandoff.showsTryParakeetCard(in: defaults, appleDictates: true))
        // Another engine dictates (picked on Models): the card has nothing left to offer.
        XCTAssertFalse(ParakeetHandoff.showsTryParakeetCard(in: defaults, appleDictates: false))
    }

    func testTryParakeetCardStaysClosed() {
        ParakeetHandoff.choose(.apple, in: defaults)
        ParakeetHandoff.dismissTryParakeetCard(in: defaults)
        XCTAssertFalse(ParakeetHandoff.showsTryParakeetCard(in: defaults, appleDictates: true))
    }
}
