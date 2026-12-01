// DictusCore/Tests/DictusCoreTests/VoiceNotes/VoiceNoteEngineRuleTests.swift
import XCTest
@testable import DictusCore

/// Which engine reads a shared voice note in the app (#1084): a downloaded model whenever
/// there is one, Apple's model only without one, and then the card says the language.
final class VoiceNoteEngineRuleTests: XCTestCase {

    // MARK: - Apple's model picked, a downloaded model on the device

    func testApplePickedWithParakeetDownloadedLoadsParakeet() {
        XCTAssertEqual(
            VoiceNoteEngineRule.downloadedModelToLoad(choice: .apple, modelReady: true,
                                                      activeModel: "parakeet-tdt-0.6b-v3"),
            "parakeet-tdt-0.6b-v3"
        )
    }

    func testApplePickedWithWhisperDownloadedLoadsWhisper() {
        XCTAssertEqual(
            VoiceNoteEngineRule.downloadedModelToLoad(choice: .apple, modelReady: true,
                                                      activeModel: "openai_whisper-small_216MB"),
            "openai_whisper-small_216MB"
        )
    }

    func testNoteReadByTheDownloadedModelIsNotAssumed() {
        // What the coordinator records once Parakeet read a note while Apple's model dictates.
        let policy = TranscriptionLanguagePolicy(mode: .autoDetect, keyboardLanguage: .french,
                                                 engine: .parakeet, modelIdentifier: "parakeet-tdt-0.6b-v3")
        let record = TranscriptionRecord(text: "Hola", policy: policy, duration: 4, source: .sharedFile)
        XCTAssertFalse(record.languageWasAssumed)
        XCTAssertEqual(record.sttProvider, "PK")
        XCTAssertEqual(record.language, TranscriptionRecord.autoDetectedCode)
    }

    // MARK: - Apple's model picked, nothing downloaded

    func testApplePickedWithoutDownloadedModelKeepsApple() {
        XCTAssertNil(VoiceNoteEngineRule.downloadedModelToLoad(choice: .apple, modelReady: false,
                                                               activeModel: "parakeet-tdt-0.6b-v3"))
    }

    func testApplePickedWithNoActiveModelKeepsApple() {
        XCTAssertNil(VoiceNoteEngineRule.downloadedModelToLoad(choice: .apple, modelReady: true, activeModel: nil))
        XCTAssertNil(VoiceNoteEngineRule.downloadedModelToLoad(choice: .apple, modelReady: true, activeModel: ""))
    }

    func testNoteReadByAppleUnderAutoDetectCarriesTheCardLine() {
        let policy = TranscriptionLanguagePolicy(mode: .autoDetect, keyboardLanguage: .french,
                                                 engine: .apple, modelIdentifier: AppleSpeechEngineIdentity.identifier)
        let record = TranscriptionRecord(text: "Bonjour", policy: policy, duration: 4, source: .sharedFile)
        XCTAssertTrue(record.languageWasAssumed)
        XCTAssertEqual(record.language, "fr")
        XCTAssertEqual(record.sttProvider, "AP")
    }

    // MARK: - A downloaded model picked: unchanged

    func testParakeetPickedKeepsTheDictationEngine() {
        XCTAssertNil(VoiceNoteEngineRule.downloadedModelToLoad(choice: .downloadedModel, modelReady: true,
                                                               activeModel: "parakeet-tdt-0.6b-v3"))
    }

    func testWhisperPickedKeepsTheDictationEngine() {
        XCTAssertNil(VoiceNoteEngineRule.downloadedModelToLoad(choice: .downloadedModel, modelReady: true,
                                                               activeModel: "openai_whisper-small_216MB"))
    }

    func testDownloadedModelPickedWithoutModelReadyChangesNothing() {
        // The queue's own "no model downloaded" gate decides this case, as before.
        XCTAssertNil(VoiceNoteEngineRule.downloadedModelToLoad(choice: .downloadedModel, modelReady: false,
                                                               activeModel: nil))
    }
}
