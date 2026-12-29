// DictusAppTests/ParkedStartAfterIdleReleaseTests.swift
// The first keyboard dictation after the idle timeout released the engine starts on the first tap (#1342).
import UIKit
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the parked start, the session numbers and the two ways a keyboard tap
/// reaches DictusApp all live on `DictationCoordinator`. The tests use its real entry points;
/// only the app state and the final start are replaced (`runParkedStartOnActivation`).
@MainActor
final class ParkedStartAfterIdleReleaseTests: XCTestCase {

    private let coordinator = DictationCoordinator.shared
    private let defaults = AppGroup.defaults
    private var savedDefaults: [String: Any] = [:]
    private var starts = 0
    private var releases = 0

    private static let touchedKeys = [
        SharedKeys.modelReady, SharedKeys.hasCompletedOnboarding, SharedKeys.dictationStatus,
        SharedKeys.keyboardRequestID, SharedKeys.keyboardRequestedAt, SharedKeys.cancelledRequestID,
        SharedKeys.cancelRequested
    ]

    override func setUp() async throws {
        for key in Self.touchedKeys { savedDefaults[key] = defaults.object(forKey: key) }
        defaults.set(true, forKey: SharedKeys.modelReady)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        DictationCoordinator.applicationState = { .inactive }
        coordinator.releaseWarmEngine(reason: "idleTimeout")
        XCTAssertFalse(coordinator.isEngineRunning)
    }

    override func tearDown() async throws {
        DictationCoordinator.applicationState = { UIApplication.shared.applicationState }
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.releaseWarmEngine(reason: "testEnded")
        coordinator.resetStatus()
        for key in Self.touchedKeys { defaults.set(savedDefaults[key], forKey: key) }
    }

    /// The mic tap whose URL brings DictusApp forward: the start is parked until it is active.
    private func tapMicAndOpenDictus() throws {
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.startDictation(fromURL: true, origin: .keyboard)
        XCTAssertEqual(try XCTUnwrap(coordinator.pendingColdStartDictation), coordinator.dictationGeneration)
    }

    /// The same tap's Darwin notification, held by iOS while DictusApp was suspended.
    private func deliverTheTapsDarwinNotification() {
        coordinator.startKeyboardDictationUnlessBeforeOnboarding(appState: .inactive)
    }

    private func becomeActive() {
        DictationCoordinator.applicationState = { .active }
        coordinator.runParkedStartOnActivation(
            release: { self.releases += 1 }, start: { self.starts += 1 })
    }

    func testTheFirstTapAfterTheIdleReleaseRecords() throws {
        try tapMicAndOpenDictus()
        deliverTheTapsDarwinNotification()
        becomeActive()

        XCTAssertEqual(starts, 1, "the parked start runs on the first tap")
        XCTAssertEqual(releases, 0, "the audio session it configured is not released")
        XCTAssertNil(coordinator.pendingColdStartDictation)
    }

    /// The retry itself waits for the microphone before it records, and the auto-return can
    /// already have put DictusApp behind the host app when the notification lands.
    func testTheLateNotificationDoesNotAbandonAStartWaitingForItsMicrophone() throws {
        try tapMicAndOpenDictus()
        coordinator.pendingColdStartDictation = nil
        let session = coordinator.dictationGeneration

        deliverTheTapsDarwinNotification()

        XCTAssertEqual(coordinator.dictationGeneration, session)
    }

    func testACancelledParkedStartIsStillDropped() throws {
        try tapMicAndOpenDictus()
        deliverTheTapsDarwinNotification()
        KeyboardDictationRequest.markCancelled(in: defaults)
        coordinator.handleKeyboardCancel()
        becomeActive()

        XCTAssertEqual(starts, 0)
        XCTAssertEqual(releases, 1)
    }

    func testAParkedStartTheKeyboardStoppedWaitingForIsStillDropped() throws {
        try tapMicAndOpenDictus()
        deliverTheTapsDarwinNotification()
        defaults.set(DictationStatus.idle.rawValue, forKey: SharedKeys.dictationStatus)
        becomeActive()

        XCTAssertEqual(starts, 0)
        XCTAssertEqual(releases, 1)
    }

    /// Tap B is written while A's start waits, and B's notification lands after the activation.
    /// The retry is the real `startDictation`, which parks again because the app state stays
    /// inactive here: nothing asks for the microphone.
    func testANewerTapWrittenBeforeTheActivationGetsTheOneDictation() throws {
        try tapMicAndOpenDictus()
        XCTAssertEqual(coordinator.liveKeyboardRequestID, "A1")
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "B1")

        coordinator.runParkedStartOnActivation(release: { self.releases += 1 }, start: {
            self.starts += 1
            self.coordinator.startDictation(fromURL: true, origin: .keyboard)
        })
        XCTAssertEqual(coordinator.liveKeyboardRequestID, "B1", "the dictation serves the newer tap")
        let session = coordinator.dictationGeneration

        deliverTheTapsDarwinNotification()

        XCTAssertEqual(starts, 1)
        XCTAssertEqual(releases, 0)
        XCTAssertEqual(coordinator.dictationGeneration, session, "B's notification begins nothing more")
        XCTAssertEqual(coordinator.liveKeyboardRequestID, "B1")
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
    }

    /// With no start waiting, a tap still supersedes the previous dictation, so that one's
    /// delayed reset to idle cannot land on the new request (#60).
    func testANotificationWithNoStartWaitingStillBeginsASession() {
        let session = coordinator.dictationGeneration
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")

        deliverTheTapsDarwinNotification()

        XCTAssertEqual(coordinator.dictationGeneration, session + 1)
        XCTAssertNil(coordinator.pendingColdStartDictation)
    }
}
