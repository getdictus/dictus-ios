// DictusAppTests/DictationFailureLogTests.swift
// The model and stage a lost dictation leaves in the exported log (#1247).
import UIKit
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test: `TranscriptionService` and `DictationCoordinator` are DictusApp's.
@MainActor
final class DictationFailureLogTests: XCTestCase {

    private let nano = CohereNanoModelRepository.catalogueIdentifier
    private let parakeet = "parakeet-tdt-0.6b-v3"

    override func setUp() async throws {
        PersistentLog.fileURLOverrideForTesting = FileManager.default.temporaryDirectory
            .appendingPathComponent("DictationFailureLogTests-\(UUID().uuidString).log")
    }

    override func tearDown() async throws {
        DictationCoordinator.shared.resetStatus()
        DictationErrorChannel.clear()
        PersistentLog.flush()
        if let url = PersistentLog.fileURLOverrideForTesting { try? FileManager.default.removeItem(at: url) }
        PersistentLog.fileURLOverrideForTesting = nil
    }

    private func lines(containing text: String) -> [String] {
        PersistentLog.flush()
        return PersistentLog.read().split(separator: "\n").map(String.init).filter { $0.contains(text) }
    }

    /// Fails like an empty Nano result, after running `beforeFailing`.
    private final class FailingEngine: SpeechModelProtocol {
        let engineName = "CohereNano"
        let isReady = true
        var beforeFailing: () -> Void = {}
        func prepare(modelIdentifier: String) async throws {}
        func runWarmInference() async throws {}
        func transcribe(audioSamples: [Float], language: String?) async throws -> SpeechTranscription {
            beforeFailing()
            throw TranscriptionError.noSpeechDetected(context: "test")
        }
    }

    /// A voice note keeps the policy it started with (Parakeet) while a later chunk runs on
    /// the model picked since (Nano), and another engine is installed during the decode.
    func testATranscriptionFailureNamesTheModelOfTheEngineThatThrew() async {
        let service = TranscriptionService()
        let engine = FailingEngine()
        engine.beforeFailing = { service.prepare(engine: FailingEngine(), modelIdentifier: "another-model") }
        service.prepare(engine: engine, modelIdentifier: nano)
        let policy = TranscriptionLanguagePolicy(
            mode: .autoDetect, keyboardLanguage: .french, engine: .parakeet, modelIdentifier: parakeet)

        do {
            _ = try await service.transcribe(audioSamples: [0], languagePolicy: policy)
            XCTFail("the engine throws")
        } catch {}

        let failures = lines(containing: "transcriptionFailed")
        XCTAssertEqual(failures.count, 1)
        XCTAssertTrue(failures.first?.contains("model=\(nano) engine=CohereNano") == true, "\(failures)")
    }

    /// Cancelled right after the stop: nothing throws, the recording is just gone.
    func testACancelAfterTheStopLogsItsModelAndStage() {
        let coordinator = DictationCoordinator.shared
        coordinator.stopDictation(playsStopSound: false)
        coordinator.cancelDictation()

        let abandoned = lines(containing: "dictationAbandoned")
        XCTAssertEqual(abandoned.count, 1, "\(abandoned)")
        XCTAssertTrue(abandoned.first?.contains("beforeTranscription") == true, "\(abandoned)")
        XCTAssertTrue(abandoned.first?.contains("reason=cancelled model=") == true, "\(abandoned)")

        coordinator.cancelDictation()
        XCTAssertEqual(lines(containing: "dictationAbandoned").count, 1, "nothing left to abandon")
    }

    /// Cancelled before its load, with another model in place by then: the line names the model
    /// selected at the stop.
    func testACancelBeforeTheLoadNamesTheModelSelectedAtTheStop() {
        let defaults = AppGroup.defaults
        let previous = defaults.object(forKey: SharedKeys.activeModel)
        let previousChoice = defaults.object(forKey: SharedKeys.speechEngineChoice)
        defer {
            defaults.set(previous, forKey: SharedKeys.activeModel)
            defaults.set(previousChoice, forKey: SharedKeys.speechEngineChoice)
        }
        defaults.removeObject(forKey: SharedKeys.speechEngineChoice)
        let coordinator = DictationCoordinator.shared

        defaults.set(nano, forKey: SharedKeys.activeModel)
        coordinator.stopDictation(playsStopSound: false)
        defaults.set(parakeet, forKey: SharedKeys.activeModel)
        coordinator.cancelDictation()

        let abandoned = lines(containing: "dictationAbandoned")
        XCTAssertTrue(abandoned.first?.contains("model=\(nano)") == true, "\(abandoned)")
    }

    /// `DictusApp.init` listens for iOS's warnings: posted here as UIKit posts it.
    func testAMemoryWarningIsLoggedWithTheModelAtWork() {
        let work = InFlightModelWork.shared.begin(model: nano, stage: .decode)
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
        InFlightModelWork.shared.end(work)

        let warnings = lines(containing: "memoryWarning")
        XCTAssertEqual(warnings.count, 1, "\(warnings)")
        XCTAssertTrue(warnings.first?.contains(nano) == true && warnings.first?.contains("stage=decode") == true, "\(warnings)")
    }
}
