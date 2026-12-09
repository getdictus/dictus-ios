// DictusAppTests/MediaServicesResetEndingTests.swift
// A media services reset during a dictation keeps the words or says it failed (#933).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the ending lives on `DictationCoordinator`, which hears the
/// reset as the engine's `dictusAudioSessionInterrupted` post, and what it must leave
/// behind is App Group state the keyboard reads on its next refresh.
///
/// Before #933 a reset failed every dictation with a bare `.failed` and nothing in
/// `DictationErrorChannel`: the keyboard took its overlay down with no text and no message.
@MainActor
final class MediaServicesResetEndingTests: XCTestCase {

    override func tearDown() async throws {
        DictationCoordinator.shared.resetStatus()
        DictationErrorChannel.clear()
    }

    private var appGroupStatus: String? {
        AppGroup.defaults.string(forKey: SharedKeys.dictationStatus)
    }

    /// The post `UnifiedAudioEngine.handleMediaServicesReset()` sends, after it has replaced the engine.
    private func postMediaServicesReset() {
        NotificationCenter.default.post(
            name: .dictusAudioSessionInterrupted, object: nil,
            userInfo: [UnifiedAudioEngine.interruptionCauseKey: DictationInterruptionCause.mediaServicesReset.rawValue]
        )
    }

    /// The coordinator handles the post in a main-actor Task: give it the turn.
    private func waitForStatus(_ expected: DictationStatus) async {
        for _ in 0..<100 where appGroupStatus != expected.rawValue {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
    }

    func testAResetWithNothingCapturedEndsOnAnErrorTheKeyboardCanShow() async {
        let coordinator = DictationCoordinator.shared
        DictationErrorChannel.clear()
        // The test host records nothing: the engine holds zero samples, as after a reset
        // that hit before the first buffer.
        coordinator.updateStatus(.recording)
        XCTAssertEqual(appGroupStatus, DictationStatus.recording.rawValue)

        postMediaServicesReset()
        await waitForStatus(.failed)

        XCTAssertEqual(appGroupStatus, DictationStatus.failed.rawValue)
        XCTAssertEqual(
            DictationErrorChannel.current, DictationFailureMessage.unexplainedFailure,
            "a bare .failed shows nothing in the keyboard"
        )
    }

    func testAResetDuringTranscriptionLetsItFinish() async {
        let coordinator = DictationCoordinator.shared
        DictationErrorChannel.clear()
        coordinator.enterTranscription(audioSeconds: 19)

        postMediaServicesReset()
        // Give the handler the same turn the failing case gets, then check it did nothing.
        for _ in 0..<20 { try? await Task.sleep(nanoseconds: 10_000_000) }

        XCTAssertEqual(appGroupStatus, DictationStatus.transcribing.rawValue, "the samples are already collected")
        XCTAssertNil(DictationErrorChannel.current)
    }
}
