// DictusAppTests/LateKeyboardCancelTests.swift
// A late keyboard cancel ends its own dictation and never publishes `idle` over a newer tap (#899).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the cancel runs on `DictationCoordinator`, which is DictusApp's, and
/// what matters is every value of the App Group status it publishes, since the keyboard reads
/// the shared status at each `statusChanged`. A DictusCore test can only model those writes
/// (CodeRabbit on PR #1325); this one runs `handleKeyboardCancel`, the Darwin observer's body,
/// and records each status `updateStatus` publishes (`sharedStatusPublished`).
@MainActor
final class LateKeyboardCancelTests: XCTestCase {

    private var published: [DictationStatus] = []

    override func setUp() async throws {
        DictationCoordinator.sharedStatusPublished = { [weak self] status in
            MainActor.assumeIsolated { self?.published.append(status) }
        }
    }

    override func tearDown() async throws {
        DictationCoordinator.sharedStatusPublished = nil
        DictationCoordinator.shared.resetStatus()
        for key in [SharedKeys.keyboardRequestID, SharedKeys.cancelledRequestID] {
            AppGroup.defaults.removeObject(forKey: key)
        }
        AppGroup.defaults.set(false, forKey: SharedKeys.cancelRequested)
    }

    /// Dictation A1 transcribing for keyboard request A1, then ✕ on A1 and a mic tap A2,
    /// all handled late: the stop first, the cancel after the new tap was written.
    private func transcribeA1ThenCancelAndTapA2() {
        let coordinator = DictationCoordinator.shared
        let defaults = AppGroup.defaults
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        coordinator.enterTranscription(audioSeconds: 5)
        KeyboardDictationRequest.markCancelled(in: defaults)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2")
        published = []
    }

    func testALateCancelEndsA1AndPublishesOnlyRequestedForA2() {
        transcribeA1ThenCancelAndTapA2()
        let coordinator = DictationCoordinator.shared

        coordinator.handleKeyboardCancel()

        XCTAssertEqual(coordinator.status, .idle, "A1's transcription is cancelled")
        XCTAssertEqual(published, [.requested],
                       "one publish, never idle: the keyboard could read idle and drop A2")
        XCTAssertEqual(AppGroup.defaults.string(forKey: SharedKeys.dictationStatus),
                       DictationStatus.requested.rawValue)
    }

    func testACancelOnTheLatestRequestPublishesIdle() {
        let coordinator = DictationCoordinator.shared
        let defaults = AppGroup.defaults
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        coordinator.enterTranscription(audioSeconds: 5)
        KeyboardDictationRequest.markCancelled(in: defaults)
        published = []

        coordinator.handleKeyboardCancel()

        XCTAssertEqual(coordinator.status, .idle)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
        XCTAssertEqual(published, [.idle])
    }
}
