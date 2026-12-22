// DictusAppTests/TapDuringMicrophoneReleaseTests.swift
// A mic tap made while a dictation gives the Bluetooth microphone back is not lost, and a
// microphone picked while the engine is in use reaches it later (#1327).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the defect was in what `DictationCoordinator` published after the
/// release, over the tap's own `requested`. The release needs a headset, so the tap is written
/// from the Island call that runs between it and that publish: the same order as on a device.
@MainActor
final class TapDuringMicrophoneReleaseTests: XCTestCase {

    private let token = "1327-tap-token"
    private var coordinator: DictationCoordinator { .shared }
    private var defaults: UserDefaults { AppGroup.defaults }
    private var published: [DictationStatus] = []
    private var island = TappingIsland()

    override func setUp() async throws {
        PolishedTextChannel.clear(in: defaults)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        coordinator.updateStatus(.ready)
        coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: "bonjour")
        coordinator.polishHandoffToken = token
        defaults.set(token, forKey: SharedKeys.lastPolishedHandoffToken)
        PolishedTextChannel.record(.inserted("Bonjour."), in: defaults)
        island = TappingIsland()
        coordinator.handoffIsland = island
        published = []
        DictationCoordinator.sharedStatusPublished = { [weak self] status in
            MainActor.assumeIsolated { self?.published.append(status) }
        }
    }

    override func tearDown() async throws {
        DictationCoordinator.sharedStatusPublished = nil
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.handoffIsland = LiveActivityManager.shared
        PolishedTextChannel.clear(in: defaults)
        coordinator.lastResult = nil
        coordinator.resetStatus()
        for key in [
            SharedKeys.keyboardRequestID, SharedKeys.cancelledRequestID, SharedKeys.lastPolishedHandoffToken,
            SharedKeys.microphoneSwitchRequestID, SharedKeys.microphoneReleaseUntil
        ] {
            defaults.removeObject(forKey: key)
        }
        defaults.set(false, forKey: SharedKeys.cancelRequested)
    }

    private var storedStatus: String? { defaults.string(forKey: SharedKeys.dictationStatus) }

    func testATapDuringTheReleaseSurvivesARefusedSwitch() {
        island.onEnding = { KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: "A2") }

        coordinator.polishHandoffFinished()

        XCTAssertEqual(coordinator.status, .idle, "the finished dictation is over")
        XCTAssertEqual(published, [.requested], "never idle: the keyboard would drop A2")
        XCTAssertEqual(storedStatus, DictationStatus.requested.rawValue)

        // iOS then refuses the switch for A2: the keyboard still waits and opens DictusApp.
        MicrophoneSwitchClaim.claim(in: defaults)
        XCTAssertEqual(MicrophoneSwitchClaim.keyboardStep(in: defaults, elapsed: 1), .wait)
        MicrophoneSwitchClaim.end(in: defaults)
        XCTAssertEqual(MicrophoneSwitchClaim.keyboardStep(in: defaults, elapsed: 1.25), .openApp)
        XCTAssertEqual(storedStatus, DictationStatus.requested.rawValue)
    }

    func testWithoutANewTapTheHandoffStillEndsIdle() {
        coordinator.polishHandoffFinished()

        XCTAssertEqual(published, [.idle])
        XCTAssertEqual(storedStatus, DictationStatus.idle.rawValue)
    }

    func testAMicrophonePickedDuringADictationIsKeptForLater() {
        coordinator.updateStatus(.idle)
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.enterTranscription(audioSeconds: 5)

        coordinator.microphoneChoiceDidChange()
        XCTAssertTrue(DictationCoordinator.pendingMicrophoneChange.isWaiting, "the engine is in use")

        coordinator.resetStatus()
        coordinator.applyPendingMicrophoneChoice()
        XCTAssertEqual(
            DictationCoordinator.pendingMicrophoneChange.isWaiting,
            UIApplication.shared.applicationState != .active,
            "applied as soon as the engine is free, in the foreground")
    }
}

/// Stands in for the Live Activity, and runs `onEnding` when the hand-off shows its ending.
@MainActor
private final class TappingIsland: PolishHandoffIsland {
    var onEnding: (() -> Void)?

    // Nonisolated so the test case can hold one as a stored default.
    nonisolated init() {}

    func parkAwaitingOutcome() {}
    func endParking(firePendingAlert: Bool) {}
    func endWithResult(preview: String?, ending: LiveActivityReadyEnding, afterParking: Bool) { onEnding?() }
}
