// DictusCore/Tests/DictusCoreTests/CohereNanoTests.swift
// Cohere Transcribe 2 Nano (#1164): catalogue entry, device floor, language, model library (#1247), files.
import XCTest
@testable import DictusCore

final class CohereNanoTests: XCTestCase {

    private let identifier = "cohere-transcribe-2-nano-q8"

    private func nano() throws -> ModelInfo {
        try XCTUnwrap(ModelInfo.forIdentifier(identifier), "Cohere Nano missing from the catalogue")
    }

    private func device(_ model: String, ramGB: Int) -> DeviceCapabilities {
        DeviceCapabilities(physicalMemoryGB: ramGB, availableMemoryMB: 3000,
                           deviceModelIdentifier: model, thermalState: .nominal)
    }

    // MARK: - Catalogue

    func testEntryCarriesTheMeasuredMetadata() throws {
        let model = try nano()
        XCTAssertEqual(model.engine, .cohere)
        XCTAssertEqual(model.displayName, "Cohere Nano")
        XCTAssertEqual(model.sizeBytes, 529_794_507, "encoder + v3 decoder + vocab.json, tree read 2026-12-09")
        XCTAssertEqual(model.sizeLabel(locale: Locale(identifier: "en_US")), "~529 MB")
        XCTAssertEqual(model.visibility, .available)
        XCTAssertEqual(model.prewarmTimeoutSeconds, 300)
        XCTAssertNil(model.firstPreparationSeconds, "no device reading yet (#432)")
    }

    func testEngineRawValueAndName() {
        XCTAssertEqual(SpeechEngine.cohere.rawValue, "CO")
        XCTAssertEqual(SpeechEngine(rawValue: "CO"), .cohere)
        XCTAssertEqual(SpeechEngine.cohere.displayName, "Cohere")
    }

    func testNeverRecommended() {
        let devices = [
            device("iPhone16,2", ramGB: 8), device("iPhone14,2", ramGB: 6),
            device("iPhone14,5", ramGB: 4), device("iPhone12,1", ramGB: 4)
        ]
        for capabilities in devices {
            XCTAssertNotEqual(ModelInfo.recommendedIdentifier(for: capabilities), identifier)
            for language in ["fr", "en", "ja", "ru"] {
                XCTAssertNotEqual(
                    ModelInfo.recommendedIdentifier(forSpokenLanguage: language, on: capabilities), identifier)
            }
        }
    }

    // MARK: - Device floor: A15 or later, 6 GB or more

    func testOfferedOnA15WithSixGigabytesAndLater() throws {
        let model = try nano()
        XCTAssertNil(model.incompatibilityReason(on: device("iPhone14,2", ramGB: 6)), "iPhone 13 Pro")
        XCTAssertNil(model.incompatibilityReason(on: device("iPhone14,7", ramGB: 6)), "iPhone 14")
        XCTAssertNil(model.incompatibilityReason(on: device("iPhone16,2", ramGB: 8)), "iPhone 15 Pro Max")
    }

    func testRefusedOnFourGigabyteA15() throws {
        XCTAssertEqual(try nano().incompatibilityReason(on: device("iPhone14,5", ramGB: 4)),
                       .insufficientMemory(requiredGB: 6), "iPhone 13")
    }

    func testRefusedBeforeA15WhateverTheMemory() throws {
        XCTAssertEqual(try nano().incompatibilityReason(on: device("iPhone13,4", ramGB: 6)),
                       .hardwareGeneration, "iPhone 12 Pro Max, A14")
        XCTAssertEqual(try nano().incompatibilityReason(on: device("iPhone12,1", ramGB: 4)),
                       .hardwareGeneration, "iPhone 11, A13")
    }

    // MARK: - Language

    func testDictationLanguageIsForced() {
        XCTAssertEqual(CohereNanoLanguage.code(forSTTLanguageCode: "fr"), "fr")
        XCTAssertEqual(CohereNanoLanguage.code(forSTTLanguageCode: "en"), "en")
    }

    func testOnlyAutoDetectLetsTheModelDetect() {
        XCTAssertNil(CohereNanoLanguage.code(forSTTLanguageCode: nil))
        XCTAssertNil(CohereNanoLanguage.code(forSTTLanguageCode: ""))
    }

    func testALanguageNanoDoesNotTranscribeCannotBeForced() {
        XCTAssertNil(CohereNanoLanguage.code(forSTTLanguageCode: "ru"))
        XCTAssertFalse(CohereNanoLanguage.isSupported("ru"))
    }

    func testTheFourteenLanguagesOfTheModelCard() {
        XCTAssertEqual(CohereNanoLanguage.supportedCodes,
                       ["en", "fr", "de", "es", "it", "pt", "nl", "pl", "el", "ar", "ja", "zh", "ko", "vi"])
    }

    /// The policy hands Nano what it hands Whisper and Nemotron: the keyboard language in
    /// `.followKeyboard`, the chosen one in `.explicit`, `nil` in `.autoDetect` only.
    func testPolicyForcesTheLanguageExceptInAutoDetect() {
        func policy(_ mode: TranscriptionLanguageMode, keyboard: SupportedLanguage = .french) -> TranscriptionLanguagePolicy {
            TranscriptionLanguagePolicy(mode: mode, keyboardLanguage: keyboard, engine: .cohere, modelIdentifier: identifier)
        }
        XCTAssertTrue(policy(.followKeyboard).sttLanguageIsEffective)
        XCTAssertEqual(policy(.followKeyboard).sttLanguageCode, "fr")
        XCTAssertEqual(policy(.followKeyboard, keyboard: .english).sttLanguageCode, "en")
        XCTAssertEqual(policy(.explicit(.english)).sttLanguageCode, "en")
        XCTAssertNil(policy(.autoDetect).sttLanguageCode)
        XCTAssertTrue(policy(.autoDetect).insertsTranscriptionAsIs, "detected language is unknown, as with Nemotron")
    }

    func testPolishRunsNaturalAsForOtherForcedEngines() {
        XCTAssertEqual(PolishPipeline.mode(sttEngine: .cohere, detected: .english, target: .french), .natural)
    }

    func testLanguageSheetListsTheFourteenLanguages() throws {
        let support = try nano().languageSupport
        XCTAssertEqual(support.coverage, .cohereNano)
        let codes = Set(support.highlights.map(\.code) + support.additionalCodes)
        XCTAssertEqual(codes, CohereNanoLanguage.supportedCodes)
        XCTAssertEqual(support.highlights.count + support.additionalCodes.count, 14, "no code listed twice")
    }

    // MARK: - Model library (#1247)

    private func store() throws -> UserDefaults {
        let name = "CohereNanoTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    /// The Models screen lists every model of `available(on:)`; Nano is one of them on every
    /// device, disabled with a reason where its floor refuses it (#369's rule).
    func testListedInTheLibraryOnEveryDevice() {
        for capabilities in [device("iPhone16,2", ramGB: 8), device("iPhone14,5", ramGB: 4), device("iPhone12,1", ramGB: 4)] {
            XCTAssertTrue(ModelInfo.available(on: capabilities).contains { $0.identifier == identifier },
                          capabilities.deviceModelIdentifier)
        }
    }

    /// The Experiments page no longer lists the switch, in any build.
    func testSwitchIsGoneFromEveryBuild() {
        XCTAssertFalse(CohereNanoExperiment.isSwitchAvailable(on: .testBuild))
        XCTAssertFalse(CohereNanoExperiment.isSwitchAvailable(on: .appStore))
    }

    /// MIGRATION. A tester who turned the switch on, downloaded Nano and selected it finds
    /// it after the update: same catalogue identifier (the `activeModel` and
    /// `downloadedModels` App Group values name it), same files on disk, and nothing reads
    /// the stored switch any more, so its value, on or off, changes nothing.
    func testATesterWhoTurnedTheSwitchOnKeepsTheModel() throws {
        XCTAssertEqual(CohereNanoModelRepository.catalogueIdentifier, identifier, "the stored selection names it")
        XCTAssertEqual(CohereNanoModelRepository.repositoryID, "FluidInference/cohere-transcribe-2.0-nano-coreml")
        XCTAssertEqual(CohereNanoModelRepository.variantDirectory, "q8", "the downloaded files' directory")

        let defaults = try store()
        defaults.set(true, forKey: CohereNanoExperiment.switchKey)
        defaults.set(identifier, forKey: SharedKeys.activeModel)
        XCTAssertEqual(ModelInfo.forIdentifier(try XCTUnwrap(defaults.string(forKey: SharedKeys.activeModel)))?.engine, .cohere)
        XCTAssertTrue(ModelInfo.available(on: device("iPhone16,2", ramGB: 8)).contains { $0.identifier == identifier })
        XCTAssertEqual(defaults.object(forKey: CohereNanoExperiment.switchKey) as? Bool, true, "left in place, unread")
    }

    // MARK: - Files

    private let bundles: Set<String> = ["cohere_encoder.mlmodelc", "cohere_decoder_cache_external_v3.mlmodelc"]

    func testDownloadTakesTheTwoBundlesAndTheVocabularyOnly() {
        XCTAssertEqual(CohereNanoModelRepository.downloadPrefixes(requiredModelBundles: bundles), [
            "q8/cohere_decoder_cache_external_v3.mlmodelc/",
            "q8/cohere_encoder.mlmodelc/",
            "q8/vocab.json"
        ])
        // The trailing slash keeps the later exports out.
        let prefixes = CohereNanoModelRepository.downloadPrefixes(requiredModelBundles: bundles)
        XCTAssertFalse(prefixes.contains { "q8/cohere_encoder_v2.mlmodelc/weights/weight.bin".hasPrefix($0) })
        XCTAssertFalse(prefixes.contains { "q8/cohere_encoder.mlpackage/Manifest.json".hasPrefix($0) })
    }

    func testRequiredPathsAreLeafFiles() {
        XCTAssertEqual(CohereNanoModelRepository.requiredDownloadPaths(requiredModelBundles: bundles), [
            "q8/cohere_decoder_cache_external_v3.mlmodelc/coremldata.bin",
            "q8/cohere_decoder_cache_external_v3.mlmodelc/model.mil",
            "q8/cohere_decoder_cache_external_v3.mlmodelc/weights/weight.bin",
            "q8/cohere_encoder.mlmodelc/coremldata.bin",
            "q8/cohere_encoder.mlmodelc/model.mil",
            "q8/cohere_encoder.mlmodelc/weights/weight.bin",
            "q8/vocab.json"
        ])
    }

    func testInstalledOnlyWhenEveryFileIsThere() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("CohereNanoTests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }

        XCTAssertNil(CohereNanoModelRepository.installedModelDirectory(directory, requiredModelBundles: bundles))
        for bundle in bundles {
            let url = directory.appendingPathComponent(bundle, isDirectory: true)
            try FileManager.default.createDirectory(
                at: url.appendingPathComponent("weights", isDirectory: true), withIntermediateDirectories: true)
            for entry in ["coremldata.bin", "model.mil", "weights/weight.bin"] {
                try Data([0]).write(to: url.appendingPathComponent(entry))
            }
        }
        XCTAssertEqual(CohereNanoModelRepository.missingEntries(in: directory, requiredModelBundles: bundles),
                       ["vocab.json"])
        XCTAssertNil(CohereNanoModelRepository.installedModelDirectory(directory, requiredModelBundles: bundles))

        try Data("{}".utf8).write(to: directory.appendingPathComponent("vocab.json"))
        XCTAssertEqual(CohereNanoModelRepository.installedModelDirectory(directory, requiredModelBundles: bundles),
                       directory)
    }
}
