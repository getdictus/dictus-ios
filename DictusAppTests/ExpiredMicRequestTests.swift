// DictusAppTests/ExpiredMicRequestTests.swift
// A keyboard mic request that is over must not be taken up again (#1393).
import Combine
import UIKit
import XCTest
import DictusCore
@testable import DictusApp

/// WHY this target compiles the keyboard's own `KeyboardState`: the defect is in what the
/// keyboard does with a `requested` it finds in the App Group, and the extension has no test
/// target. DictusApp's side is the real `DictationCoordinator`.
///
/// Nothing here waits. The keyboard's 500 ms callback is not run: it is a closure inside
/// `startRecording`, and that method also posts a real start to DictusApp. Its only condition
/// is `dictationStatus == .requested`, which is what these tests read. The refresh a
/// `statusChanged` triggers is called by hand, because Darwin notifications arrive later.
@MainActor
final class ExpiredMicRequestTests: XCTestCase {

    private let coordinator = DictationCoordinator.shared
    private let defaults = AppGroup.defaults
    private let keyboard = ExpiredMicRequestTests.quietKeyboard
    private var savedDefaults: [String: Any] = [:]
    private var openedURLs: [URL] = []
    private var releaseObserver: NSObjectProtocol?
    private var statusObserver: AnyCancellable?

    /// The process-wide keyboard, without its Darwin observers: they would make it react to
    /// what every other test of this target publishes. DictusApp observes none of the three.
    private static let quietKeyboard: KeyboardState = {
        let keyboard = KeyboardState.shared
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.statusChanged)
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.transcriptionReady)
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.waveformUpdate)
        return keyboard
    }()

    private static let touchedKeys = [
        SharedKeys.modelReady, SharedKeys.hasCompletedOnboarding, SharedKeys.coldStartActive,
        SharedKeys.warmEngineTimeout, SharedKeys.dictationStatus, SharedKeys.keyboardRequestID,
        SharedKeys.cancelledRequestID, SharedKeys.cancelRequested,
        // What `handOffToKeyboard` writes, and the keyboard's answer.
        SharedKeys.lastTranscription, SharedKeys.lastTranscriptionTimestamp, SharedKeys.handoffToken,
        SharedKeys.lastTranscriptionPolicy, SharedKeys.lastTranscriptionEngineRaw,
        SharedKeys.lastTranscriptionDuration, SharedKeys.lastTranscriptionSmartMode,
        SharedKeys.lastTranscriptionSmartModeSkipped, SharedKeys.lastPolishedTranscription,
        SharedKeys.lastPolishedWasInserted, SharedKeys.lastPolishedHandoffToken
    ]

    override func setUp() async throws {
        for key in Self.touchedKeys { savedDefaults[key] = defaults.object(forKey: key) }
        defaults.set(false, forKey: SharedKeys.coldStartActive)
        coordinator.clearHandOffKeys()
        keyboard.forceResetToIdle()
        keyboard.openURL = { [weak self] in self?.openedURLs.append($0) }
    }

    override func tearDown() async throws {
        if let releaseObserver { NotificationCenter.default.removeObserver(releaseObserver) }
        statusObserver = nil
        keyboard.openURL = nil
        keyboard.registerControllerDisappearance(controllerID: "reopened")
        keyboard.forceResetToIdle()
        DictationCoordinator.applicationState = { UIApplication.shared.applicationState }
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.releaseWarmEngine(reason: "testEnded")
        coordinator.lastResult = nil
        coordinator.resetStatus()
        PolishedTextChannel.clear(in: defaults)
        coordinator.clearHandOffKeys()
        for key in Self.touchedKeys { defaults.set(savedDefaults[key], forKey: key) }
    }

    // MARK: - A keyboard closed before it opened Dictus

    /// What a mic tap made `age` seconds ago leaves behind when iOS ends the keyboard before its
    /// 500 ms callback: the App Group writes of `KeyboardState.markRequested`, and no callback.
    ///
    /// `age` has nowhere to go today: the request carries an id and no date, so a request made
    /// an hour ago and one made just now are the same bytes. This is the line that passes the
    /// date on once a request has one.
    private func leaveRequestBehind(age: TimeInterval) {
        _ = Date().addingTimeInterval(-age)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
    }

    func testAKeyboardReopenedAnHourLaterShowsTheKeys() {
        leaveRequestBehind(age: 3600)

        keyboard.registerControllerAppearance(controllerID: "reopened")

        XCTAssertEqual(keyboard.dictationStatus, .idle, "« Démarrage… » for a tap made an hour ago")
        XCTAssertEqual(keyboard.areaMode, .keys, "the overlay hides the keys")
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
        XCTAssertEqual(openedURLs, [], "nothing is opening Dictus")
    }

    func testAKeyboardBackBeforeTheDeadlineStillStarts() {
        leaveRequestBehind(age: 0.3)

        keyboard.registerControllerAppearance(controllerID: "reopened")

        XCTAssertEqual(keyboard.dictationStatus, .requested)
        XCTAssertEqual(keyboard.areaMode, .recording)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
        XCTAssertEqual(KeyboardDictationRequest.latestRequestID(in: defaults), "A1")
    }

    // MARK: - A ✕ just after DictusApp decided

    /// Dictation A1 is over, its microphone being released. The user taps the mic (A2) during the
    /// release, DictusApp decides to keep A2, and the user taps ✕ before DictusApp handles it.
    func testACancelledRequestIsNotTakenUpAgainByTheKeyboard() throws {
        let keyboard = keyboard
        try handOffA1 { keyboard.markRequested() }
        var afterTheCancel: DictationStatus?
        // `$status` fires after DictusApp's decision and before it posts `statusChanged`.
        statusObserver = coordinator.$status.dropFirst().first { $0 == .idle }.sink { _ in
            keyboard.requestCancel()
            afterTheCancel = keyboard.dictationStatus
        }

        coordinator.polishHandoffFinished()
        XCTAssertEqual(afterTheCancel, .idle, "the ✕ landed after the decision and closed the overlay")
        XCTAssertEqual(KeyboardDictationRequest.cancelledRequestID(in: defaults),
                       KeyboardDictationRequest.latestRequestID(in: defaults))

        // DictusApp's `statusChanged` reaches the keyboard before the ✕ reaches DictusApp.
        keyboard.refreshFromDefaults()

        XCTAssertEqual(keyboard.dictationStatus, .idle,
                       "back on « Démarrage… » for the cancelled tap: its 500 ms callback would open Dictus")
        XCTAssertEqual(keyboard.areaMode, .keys)

        coordinator.handleKeyboardCancel()
        keyboard.refreshFromDefaults()
        XCTAssertEqual(keyboard.dictationStatus, .idle, "DictusApp has handled the ✕")
    }

    /// Same setup as `MicTapDuringReleaseTests`: `duringRelease` runs inside the real release.
    private func handOffA1(duringRelease: @escaping () -> Void) throws {
        defaults.set(WarmEngineTimeoutOption.immediately.rawValue, forKey: SharedKeys.warmEngineTimeout)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        try coordinator.configureAudioSessionForWarmUp()
        coordinator.handOffToKeyboard(
            transcript: .corrected("rendez-vous demain"), languagePolicy: .snapshot(),
            smartMode: SmartModeStore.resolveArmedMode(), audioDuration: 2,
            session: coordinator.dictationGeneration)
        // The keyboard typed the text: nothing is waiting for it any more.
        coordinator.clearHandOffKeys()
        defaults.set(coordinator.polishHandoffToken, forKey: SharedKeys.lastPolishedHandoffToken)
        PolishedTextChannel.record(.inserted("Rendez-vous demain."), in: defaults)
        releaseObserver = NotificationCenter.default.addObserver(
            forName: .dictusWarmStateReleased, object: nil, queue: nil) { _ in duringRelease() }
    }

    // MARK: - The cold start

    /// The tap's URL opens DictusApp, which parks the start until it is active. The keyboard
    /// that iOS shows again meanwhile keeps waiting, and the start runs.
    func testAColdStartStillRunsAndTheKeyboardKeepsWaiting() {
        defaults.set(true, forKey: SharedKeys.modelReady)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        coordinator.releaseWarmEngine(reason: "idleTimeout")
        var starts = 0
        var releases = 0

        keyboard.markRequested()
        DictationCoordinator.applicationState = { .inactive }
        coordinator.startDictation(fromURL: true, origin: .keyboard)
        XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration)
        keyboard.registerControllerAppearance(controllerID: "reopened")
        XCTAssertEqual(keyboard.dictationStatus, .requested)

        DictationCoordinator.applicationState = { .active }
        coordinator.runParkedStartOnActivation(release: { releases += 1 }, start: { starts += 1 })

        XCTAssertEqual(starts, 1)
        XCTAssertEqual(releases, 0)
        XCTAssertEqual(keyboard.dictationStatus, .requested)
    }
}

// MARK: - What the keyboard's sources need and this target does not compile

/// The real one reads UIKit's private keyboard arbiter, and its Objective-C half activates that
/// arbiter as soon as it is loaded. Only a mic tap with a controller asks, which no test does.
enum HostAppResolver {
    struct Resolution {
        let hostId: String?
        let reason: String
    }

    static func currentHost(for controller: UIInputViewController) -> Resolution {
        Resolution(hostId: nil, reason: "test")
    }
}

/// From `KeyboardLifecycleProbe.swift`, which also needs the whole `KeyboardViewController`.
extension UIInputViewController {
    var isAttachedToWindow: Bool { viewIfLoaded?.window != nil || inputView?.window != nil }
}
