// DictusAppTests/FailedRecordingRetryTests.swift
// A dictation that fails leaves its audio and a message, and a retry never loses either (#933).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: what is kept, and when, is decided by `DictationCoordinator`. The
/// host has no speech model, so a retry here always fails, which is the case that matters:
/// the same broken model asked again.
@MainActor
final class FailedRecordingRetryTests: XCTestCase {

    private let coordinator = DictationCoordinator.shared
    private let store = FailedRecordingStore.shared
    private let speech = [Float](repeating: 0.1, count: 16_000 * 3)

    override func setUp() async throws {
        store.deleteAll()
        DictationErrorChannel.clear()
    }

    override func tearDown() async throws {
        coordinator.resetStatus()
        coordinator.dictationRun = nil
        DictationErrorChannel.clear()
        store.deleteAll()
    }

    private func startTranscribing(_ samples: [Float]) {
        let run = DictationRun()
        run.samples = samples
        coordinator.dictationRun = run
        coordinator.enterTranscription(audioSeconds: Double(samples.count) / 16_000)
    }

    private func waitForFailure() async {
        for _ in 0..<500 where coordinator.status != .failed {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(coordinator.status, .failed)
    }

    func testAStuckTranscriptionKeepsTheRecordingAndSaysSo() {
        startTranscribing(speech)
        coordinator.endStuckStage()

        XCTAssertEqual(store.recordings.map(\.durationSeconds), [3])
        XCTAssertEqual(DictationErrorChannel.current, DictationFailureMessage.recordingKept)
        XCTAssertEqual(coordinator.retryableRecording, store.recordings.first)
    }

    func testAnEngineErrorKeepsTheRecordingAndNoWordsDoesNot() {
        let run = DictationRun()
        run.samples = speech

        XCTAssertEqual(coordinator.failureMessage(for: TranscriptionError.noSpeechDetected(context: "test"), of: run),
                       DictationFailureMessage.noWordsDetected)
        XCTAssertTrue(store.recordings.isEmpty)

        XCTAssertEqual(coordinator.failureMessage(for: NSError(domain: "com.apple.CoreML", code: 0), of: run),
                       DictationFailureMessage.recordingKept)
        XCTAssertEqual(store.recordings.count, 1)
    }

    /// The sentence that names the remedy wins over the one that says the audio is safe.
    func testAMissingModelKeepsTheRecordingAndItsOwnSentence() {
        let run = DictationRun()
        run.samples = speech
        let error = SpeechModelError.modelNotInstalled(identifier: "x")

        XCTAssertEqual(coordinator.failureMessage(for: error, of: run), error.errorDescription)
        XCTAssertEqual(store.recordings.count, 1)
    }

    func testACancelledDictationKeepsNothing() {
        startTranscribing(speech)
        coordinator.cancelDictation()

        XCTAssertTrue(store.recordings.isEmpty)
        XCTAssertNil(coordinator.retryableRecording)
    }

    func testARetryThatFailsKeepsTheOneRecordingAndSaysItFailed() async throws {
        let recording = try XCTUnwrap(store.keep(speech))
        coordinator.retryFailedRecording(recording)
        XCTAssertEqual(coordinator.status, .transcribing)

        await waitForFailure()

        XCTAssertEqual(store.recordings, [recording])
        XCTAssertNotNil(DictationErrorChannel.current)
        XCTAssertEqual(coordinator.retryableRecording, recording)
    }

    func testCancellingARetryKeepsTheRecording() throws {
        let recording = try XCTUnwrap(store.keep(speech))
        coordinator.retryFailedRecording(recording)
        coordinator.cancelDictation()

        XCTAssertEqual(coordinator.status, .idle)
        XCTAssertEqual(store.recordings, [recording])
    }

    func testARecordingThatCannotBeReadEndsOnAMessageAndLeavesTheList() throws {
        let recording = try XCTUnwrap(store.keep(speech))
        let folder = try XCTUnwrap(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first)
        try FileManager.default.removeItem(at: folder.appendingPathComponent("FailedRecordings/\(recording.id)"))

        coordinator.retryFailedRecording(recording)

        XCTAssertEqual(coordinator.status, .failed)
        XCTAssertEqual(DictationErrorChannel.current, DictationFailureMessage.unexplainedFailure)
        XCTAssertTrue(store.recordings.isEmpty)
    }

    /// A keyboard on screen types whatever `lastTranscription` holds, into the field open now.
    func testTheTextOfARetryStaysInTheApp() {
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
        for (run, inAppGroup) in [(DictationRun(retrying: "a.wav"), nil), (DictationRun(), "Bonjour.")] {
            coordinator.dictationRun = run
            coordinator.finishInApp(
                outcome: PolishOutcome(text: "Bonjour."),
                transcript: DictationTranscript(engine: "Bonjour.", corrected: "Bonjour."),
                languagePolicy: TranscriptionLanguagePolicy(
                    mode: .explicit(.french), keyboardLanguage: .french,
                    engine: .parakeet, modelIdentifier: "parakeet-tdt-0.6b-v3"
                ),
                audioDuration: 3,
                session: coordinator.dictationGeneration
            )
            XCTAssertEqual(coordinator.lastResult?.trimmingCharacters(in: .whitespaces), "Bonjour.")
            XCTAssertEqual(AppGroup.defaults.string(forKey: SharedKeys.lastTranscription)?
                .trimmingCharacters(in: .whitespaces), inAppGroup)
        }
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
    }
}
