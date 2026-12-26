// DictusAppTests/MicTapDuringReleaseTests.swift
// A keyboard mic tap that lands while DictusApp releases the microphone is not lost (#1381).
import Combine
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the release and the `idle` that follows it both run on
/// `DictationCoordinator`, in one main-thread turn. The tap comes from another process, so it
/// can land between the two. Here it is written from `dictusWarmStateReleased`, which
/// `releaseWarmState` posts synchronously once the session is down: inside the real release,
/// before the real `idle`.
@MainActor
final class MicTapDuringReleaseTests: XCTestCase {

    private let coordinator = DictationCoordinator.shared
    private let defaults = AppGroup.defaults
    private var published: [DictationStatus] = []
    private var savedDefaults: [String: Any] = [:]
    private var releaseObserver: NSObjectProtocol?
    private var statusObserver: AnyCancellable?

    private static let touchedKeys = [
        SharedKeys.warmEngineTimeout, SharedKeys.dictationStatus, SharedKeys.keyboardRequestID,
        SharedKeys.cancelledRequestID, SharedKeys.cancelRequested,
        // What `handOffToKeyboard` writes. No keyboard claims the text here, so nothing else
        // would remove it, and a later test or keyboard would read a made-up dictation.
        SharedKeys.lastTranscription, SharedKeys.lastTranscriptionTimestamp, SharedKeys.handoffToken,
        SharedKeys.lastTranscriptionPolicy, SharedKeys.lastTranscriptionEngineRaw,
        SharedKeys.lastTranscriptionDuration, SharedKeys.lastTranscriptionSmartMode,
        SharedKeys.lastTranscriptionSmartModeSkipped,
        // The keyboard's answer, recorded by `handOffA1` and cleared in `tearDown`.
        SharedKeys.lastPolishedTranscription, SharedKeys.lastPolishedWasInserted,
        SharedKeys.lastPolishedHandoffToken
    ]

    override func setUp() async throws {
        for key in Self.touchedKeys { savedDefaults[key] = defaults.object(forKey: key) }
        defaults.set(WarmEngineTimeoutOption.immediately.rawValue, forKey: SharedKeys.warmEngineTimeout)
        DictationCoordinator.sharedStatusPublished = { [weak self] status in
            MainActor.assumeIsolated { self?.published.append(status) }
        }
    }

    override func tearDown() async throws {
        if let releaseObserver { NotificationCenter.default.removeObserver(releaseObserver) }
        statusObserver = nil
        DictationCoordinator.sharedStatusPublished = nil
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.releaseWarmEngine(reason: "testEnded")
        coordinator.lastResult = nil
        coordinator.resetStatus()
        PolishedTextChannel.clear(in: defaults)
        coordinator.clearHandOffKeys()
        for key in Self.touchedKeys { defaults.set(savedDefaults[key], forKey: key) }
    }

    /// Dictation A1 handed to the keyboard with the audio session up, and the keyboard's
    /// `polishDidFinish` about to be handled. `duringRelease` runs inside the release.
    private func handOffA1(duringRelease: @escaping () -> Void) throws {
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        try coordinator.configureAudioSessionForWarmUp()
        coordinator.handOffToKeyboard(
            transcript: .corrected("rendez-vous demain"), languagePolicy: .snapshot(),
            smartMode: SmartModeStore.resolveArmedMode(), audioDuration: 2,
            session: coordinator.dictationGeneration)
        defaults.set(coordinator.polishHandoffToken, forKey: SharedKeys.lastPolishedHandoffToken)
        PolishedTextChannel.record(.inserted("Rendez-vous demain."), in: defaults)
        releaseObserver = NotificationCenter.default.addObserver(
            forName: .dictusWarmStateReleased, object: nil, queue: nil) { _ in duringRelease() }
        published = []
    }

    /// Runs `action` once DictusApp has decided what the hand-off leaves in the App Group and
    /// before it writes it: `$status` fires as `updateStatus(.idle)` sets the status, which comes
    /// after the decision and before the write.
    private func afterTheDecision(_ action: @escaping () -> Void) {
        statusObserver = coordinator.$status.dropFirst().first { $0 == .idle }.sink { _ in action() }
    }

    func testAMicTapDuringTheReleaseIsNotOverwrittenByIdle() throws {
        let defaults = defaults
        var released = 0
        try handOffA1 {
            released += 1
            KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2")
        }

        coordinator.polishHandoffFinished()

        XCTAssertEqual(released, 1, "the tap landed inside the real release")
        XCTAssertEqual(coordinator.status, .idle, "A1 is over for DictusApp")
        XCTAssertEqual(published, [], "A2's own `requested` is left as the keyboard wrote it")
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
    }

    func testATapTheKeyboardGaveUpOnStillEndsOnIdle() throws {
        let defaults = defaults
        try handOffA1 {
            KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2")
            defaults.set(DictationStatus.idle.rawValue, forKey: SharedKeys.dictationStatus)
        }

        coordinator.polishHandoffFinished()

        XCTAssertEqual(published, [.idle])
    }

    /// Mic, then ✕ at once, both during the release: `markCancelled` leaves the shared status on
    /// `requested`, so A2 still looks as if it were waiting.
    func testATapCancelledDuringTheReleaseEndsOnIdle() throws {
        let defaults = defaults
        try handOffA1 {
            KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2")
            KeyboardDictationRequest.markCancelled(in: defaults)
        }

        coordinator.polishHandoffFinished()

        XCTAssertEqual(published, [.idle], "a cancelled dictation must not come back")
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
    }

    /// The ✕ lands too late for the hand-off to see it. The Darwin cancel it posted runs next on
    /// the main queue, and that is what ends A2.
    func testACancelJustAfterTheDecisionStillEndsOnIdle() throws {
        let defaults = defaults
        var cancelled = 0
        try handOffA1 { KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2") }
        afterTheDecision {
            cancelled += 1
            KeyboardDictationRequest.markCancelled(in: defaults)
        }

        coordinator.polishHandoffFinished()
        coordinator.handleKeyboardCancel()

        XCTAssertEqual(cancelled, 1)
        XCTAssertEqual(published, [.idle])
        XCTAssertEqual(coordinator.status, .idle)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
        XCTAssertFalse(defaults.bool(forKey: SharedKeys.cancelRequested), "the cancel was handled")
    }

    /// The keyboard's watchdog gives up on A2 between DictusApp's read and its write.
    func testAnIdleTheKeyboardWritesAfterTheDecisionStands() throws {
        let defaults = defaults
        var gaveUp = 0
        try handOffA1 { KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2") }
        afterTheDecision {
            gaveUp += 1
            defaults.set(DictationStatus.idle.rawValue, forKey: SharedKeys.dictationStatus)
        }

        coordinator.polishHandoffFinished()

        XCTAssertEqual(gaveUp, 1)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
    }

    /// The keyboard claimed A1 and never answered: its text is offered (#933), and the tap that
    /// landed during the release still waits (#1381).
    func testAHandOffThatTimesOutOffersItsTextAndKeepsTheNewTap() throws {
        let defaults = defaults
        try handOffA1 { KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2") }
        PendingDictationChannel.store(PendingDictation(
            raw: "rendez-vous demain", policy: .snapshot(), recordingDuration: 2, documentIdentifier: nil))
        defer {
            PendingDictationChannel.clear()
            RecoveredTranscriptionChannel.clear()
        }

        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertNil(PendingDictationChannel.current)
        XCTAssertEqual(RecoveredTranscriptionChannel.current()?.contains("rendez-vous demain"), true)
        XCTAssertEqual(published, [])
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
    }

    func testWithoutATapTheReleaseStillEndsOnIdle() throws {
        try handOffA1 {}

        coordinator.polishHandoffFinished()

        XCTAssertEqual(published, [.idle])
    }
}
