// DictusAppTests/MicTapDuringReleaseTests.swift
// A keyboard mic tap that lands while DictusApp releases the microphone is not lost (#1381).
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

    private static let touchedKeys = [
        SharedKeys.warmEngineTimeout, SharedKeys.dictationStatus, SharedKeys.keyboardRequestID,
        SharedKeys.cancelledRequestID, SharedKeys.cancelRequested, SharedKeys.lastPolishedHandoffToken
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
        XCTAssertEqual(published, [.requested], "never idle: the keyboard would drop A2")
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

    func testWithoutATapTheReleaseStillEndsOnIdle() throws {
        try handOffA1 {}

        coordinator.polishHandoffFinished()

        XCTAssertEqual(published, [.idle])
    }
}
