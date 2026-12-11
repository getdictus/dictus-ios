// DictusCore/Tests/DictusCoreTests/ModelInfoTests.swift
import XCTest
@testable import DictusCore

final class ModelInfoTests: XCTestCase {

    // MARK: - Catalog visibility

    func testAllContainsOnlyAvailableModels() {
        // ModelInfo.all should contain 7 available models (4 WhisperKit + 1 Parakeet
        // + 1 Nemotron, #558, + 1 Cohere Nano, #1164, offered by the Models screen only
        // behind `CohereNanoExperiment`).
        // Phase 37 (issue #104) re-introduced Whisper Turbo to the catalog with per-device
        // gating — it is present here regardless of device; UI filtering happens via
        // `available(on:)` using `isSupported(on:)` in the view layer.
        XCTAssertEqual(ModelInfo.all.count, 7)
        let ids = Set(ModelInfo.all.map(\.identifier))
        XCTAssertTrue(ids.contains("openai_whisper-small"))
        XCTAssertTrue(ids.contains("openai_whisper-small_216MB"))
        XCTAssertTrue(ids.contains("openai_whisper-medium"))
        XCTAssertTrue(ids.contains("parakeet-tdt-0.6b-v3"))
        XCTAssertTrue(ids.contains("nemotron-3.5-asr-multilingual-2240ms"))
        XCTAssertTrue(ids.contains("cohere-transcribe-2-nano-q8"))
        XCTAssertTrue(ids.contains("openai_whisper-large-v3-v20240930_turbo_632MB"))
        XCTAssertFalse(ids.contains("openai_whisper-tiny"))
        XCTAssertFalse(ids.contains("openai_whisper-base"))
        // Issue #408 superseded the `_954MB` Turbo: still resolvable, no longer offered.
        XCTAssertFalse(ids.contains("openai_whisper-large-v3_turbo_954MB"))
    }

    func testAllIncludingDeprecatedContainsTen() {
        // allIncludingDeprecated should contain all 10 models (3 deprecated + 7 available):
        // Tiny, Base, and the `_954MB` Turbo superseded by issue #408.
        XCTAssertEqual(ModelInfo.allIncludingDeprecated.count, 10)
        let deprecated = ModelInfo.allIncludingDeprecated.filter { $0.visibility == .deprecated }
        XCTAssertEqual(deprecated.count, 3)
        let available = ModelInfo.allIncludingDeprecated.filter { $0.visibility == .available }
        XCTAssertEqual(available.count, 7)
    }

    func testDeprecatedModelStillResolvable() {
        // Tiny and Base must still be found by forIdentifier (backward compat)
        XCTAssertNotNil(ModelInfo.forIdentifier("openai_whisper-tiny"))
        XCTAssertNotNil(ModelInfo.forIdentifier("openai_whisper-base"))
        XCTAssertEqual(ModelInfo.forIdentifier("openai_whisper-tiny")?.visibility, .deprecated)
    }

    // MARK: - Gauge scores

    func testGaugeScoresInValidRange() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertTrue((0.0...1.0).contains(model.accuracyScore),
                          "\(model.identifier) accuracyScore \(model.accuracyScore) out of range")
            XCTAssertTrue((0.0...1.0).contains(model.speedScore),
                          "\(model.identifier) speedScore \(model.speedScore) out of range")
        }
    }

    func testAllModelsHaveNonEmptyDescription() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertFalse(model.description.isEmpty, "\(model.identifier) has empty description")
        }
    }

    // MARK: - SpeechEngine

    func testSpeechEngineRawValues() {
        XCTAssertEqual(SpeechEngine.whisperKit.rawValue, "WK")
        XCTAssertEqual(SpeechEngine.parakeet.rawValue, "PK")
        // Persisted in history records and in the policy the keyboard decodes (#558):
        // the marker is a storage format, not a label.
        XCTAssertEqual(SpeechEngine.nemotron.rawValue, "NM")
    }

    func testSpeechEngineDisplayNames() {
        XCTAssertEqual(SpeechEngine.whisperKit.displayName, "WhisperKit")
        XCTAssertEqual(SpeechEngine.parakeet.displayName, "Parakeet")
        XCTAssertEqual(SpeechEngine.nemotron.displayName, "Nemotron")
    }

    func testEngineAssignment() {
        let whisperKitModels = ModelInfo.allIncludingDeprecated.filter { $0.engine == .whisperKit }
        let parakeetModels = ModelInfo.allIncludingDeprecated.filter { $0.engine == .parakeet }
        XCTAssertEqual(whisperKitModels.count, 7, "Should have 7 WhisperKit models (incl. both Turbo variants)")
        XCTAssertEqual(parakeetModels.count, 1, "Should have 1 Parakeet model")
        XCTAssertEqual(parakeetModels.first?.identifier, "parakeet-tdt-0.6b-v3")
        let nemotronModels = ModelInfo.allIncludingDeprecated.filter { $0.engine == .nemotron }
        XCTAssertEqual(nemotronModels.map(\.identifier), ["nemotron-3.5-asr-multilingual-2240ms"])
    }

    // MARK: - Nemotron 3.5 (#558)

    /// The entry the brief specifies, field by field: the multilingual ship at the 2240 ms
    /// tier, its measured size, the Turbo budget, and no preparation time nobody watched.
    func testNemotronEntryCarriesTheSpecifiedMetadata() {
        guard let nemotron = ModelInfo.forIdentifier("nemotron-3.5-asr-multilingual-2240ms") else {
            XCTFail("the Nemotron entry is missing from the catalogue")
            return
        }
        XCTAssertEqual(nemotron.engine, .nemotron)
        XCTAssertEqual(nemotron.sizeBytes, 664_846_846, "measured 2026-09-14 from multilingual/2240ms/")
        XCTAssertEqual(nemotron.sizeLabel(locale: Self.english), "~664 MB")
        XCTAssertEqual(nemotron.visibility, .available)
        XCTAssertEqual(nemotron.prewarmTimeoutSeconds, 300,
                       "the 120 s default would cut off the cold compile #558 exists to measure")
        XCTAssertEqual(ModelInfo.preloadDeadlineSeconds(for: nemotron.identifier), 300)
        XCTAssertNil(nemotron.firstPreparationSeconds, "no device reading yet")
        XCTAssertEqual(NemotronModelRepository.repositoryID,
                       "FluidInference/Nemotron-3.5-ASR-Streaming-Multilingual-0.6b-CoreML")
        XCTAssertEqual(NemotronModelRepository.variantDirectory, "multilingual/2240ms",
                       "the multilingual ship, never latin/")
        XCTAssertEqual(nemotron.languageSupport.coverage, .nemotronMultilingual)
    }

    /// An added option, never a replacement: no device, on any tier, is told to install it.
    func testNemotronIsNeverRecommended() {
        let devices = [
            makeCapabilities(ramGB: 4, model: "iPhone12,1"),
            makeCapabilities(ramGB: 4, model: "iPhone13,2"),
            makeCapabilities(ramGB: 6, model: "iPhone15,4"),
            makeCapabilities(ramGB: 8, model: "iPhone16,2"),
            makeCapabilities(ramGB: 12, model: "iPhone18,1")
        ]
        for device in devices {
            XCTAssertNotEqual(ModelInfo.recommendedIdentifier(for: device),
                              "nemotron-3.5-asr-multilingual-2240ms",
                              "Nemotron recommended on \(device.deviceModelIdentifier)")
        }
    }

    /// Parakeet's device gate from A14 on, and no memory rule of its own. Before A14
    /// Parakeet is the one model offered (#963), so Nemotron is greyed there.
    func testNemotronTakesParakeetsDeviceGate() {
        guard let nemotron = ModelInfo.forIdentifier("nemotron-3.5-asr-multilingual-2240ms"),
              let parakeet = ModelInfo.forIdentifier("parakeet-tdt-0.6b-v3") else {
            XCTFail("a FluidAudio entry is missing from the catalogue")
            return
        }
        for device in [makeCapabilities(ramGB: 4, model: "iPhone13,2"),
                       makeCapabilities(ramGB: 8, model: "iPhone16,2")] {
            XCTAssertEqual(nemotron.incompatibilityReason(on: device),
                           parakeet.incompatibilityReason(on: device),
                           "on \(device.deviceModelIdentifier)")
        }
        let iphone11 = makeCapabilities(ramGB: 4, model: "iPhone12,1")
        XCTAssertEqual(nemotron.incompatibilityReason(on: iphone11), .hardwareGeneration)
        XCTAssertNil(parakeet.incompatibilityReason(on: iphone11))
    }

    // MARK: - Phase 37: per-device gating (issue #104)

    /// Helper to build a synthetic capability snapshot for gating tests.
    /// Values other than `physicalMemoryGB` are not currently consulted by the gating
    /// rule but are supplied with plausible defaults so future rule extensions do not
    /// force this helper to be updated everywhere at once.
    private func makeCapabilities(
        ramGB: Int,
        availableMB: Int = 3000,
        model: String = "iPhoneTest,1",
        thermal: ProcessInfo.ThermalState = .nominal
    ) -> DeviceCapabilities {
        DeviceCapabilities(
            physicalMemoryGB: ramGB,
            availableMemoryMB: availableMB,
            deviceModelIdentifier: model,
            thermalState: thermal
        )
    }

    func testTurboGatedOutOnLowRamDevices() {
        // iPhone SE 3rd gen: an A15 with 4 GB RAM — Turbo must not be runnable.
        // Issue #369: it stays LISTED, disabled with a reason, instead of vanishing.
        let iphoneSE3 = makeCapabilities(ramGB: 4, model: "iPhone14,6")
        guard let turbo = ModelInfo.forIdentifier("openai_whisper-large-v3-v20240930_turbo_632MB") else {
            XCTFail("openai_whisper-large-v3-v20240930_turbo_632MB is missing from the catalogue")
            return
        }
        XCTAssertFalse(turbo.isSupported(on: iphoneSE3))
        XCTAssertEqual(turbo.incompatibilityReason(on: iphoneSE3), .insufficientMemory(requiredGB: 6))
        XCTAssertTrue(ModelInfo.available(on: iphoneSE3).map(\.identifier).contains("openai_whisper-large-v3-v20240930_turbo_632MB"))
    }

    func testTurboAvailableOnSixGBPlusDevices() {
        // iPhone 14 Pro / iPhone 15 tier: 6 GB — passes the quantized Turbo gate.
        // Argmax lists iPhone14/15/16/17 families as supported for `_954MB`.
        let iphone15 = makeCapabilities(ramGB: 6, model: "iPhone15,4")
        guard let turbo = ModelInfo.forIdentifier("openai_whisper-large-v3-v20240930_turbo_632MB") else {
            XCTFail("openai_whisper-large-v3-v20240930_turbo_632MB is missing from the catalogue")
            return
        }
        XCTAssertTrue(turbo.isSupported(on: iphone15))
    }

    func testTurboAvailableOnEightGBDevices() {
        // iPhone 15 Pro Max / iPhone 16: 8 GB — well above the bar.
        let iphone15ProMax = makeCapabilities(ramGB: 8, model: "iPhone16,2")
        guard let turbo = ModelInfo.forIdentifier("openai_whisper-large-v3-v20240930_turbo_632MB") else {
            XCTFail("openai_whisper-large-v3-v20240930_turbo_632MB is missing from the catalogue")
            return
        }
        XCTAssertTrue(turbo.isSupported(on: iphone15ProMax))
        XCTAssertTrue(ModelInfo.available(on: iphone15ProMax).map(\.identifier).contains("openai_whisper-large-v3-v20240930_turbo_632MB"))

        let iphone17Pro = makeCapabilities(ramGB: 12, model: "iPhone18,1")
        XCTAssertTrue(turbo.isSupported(on: iphone17Pro))
    }

    func testNonTurboModelsNotGated() {
        // Every non-Turbo model must remain visible regardless of RAM tier — Phase 37
        // must not silently shrink the catalog for existing users. Cohere Nano (#1164) is
        // gated by design, on Turbo's floor: it is new, so no existing user loses it.
        let lowRam = makeCapabilities(ramGB: 4)
        let gated: Set<String> = ["openai_whisper-large-v3-v20240930_turbo_632MB", "cohere-transcribe-2-nano-q8"]
        for model in ModelInfo.all where !gated.contains(model.identifier) {
            XCTAssertTrue(model.isSupported(on: lowRam),
                          "\(model.identifier) must not be gated on low-RAM devices")
        }
    }

    func testRecommendedIdentifierNeverReturnsTurbo() {
        // Turbo is intentionally never recommended by default during Phase 37.
        // Verify across the full RAM spectrum to catch any future rule drift.
        for ram in [4, 6, 8, 12, 16] {
            let caps = makeCapabilities(ramGB: ram)
            XCTAssertNotEqual(ModelInfo.recommendedIdentifier(for: caps),
                              "openai_whisper-large-v3-v20240930_turbo_632MB",
                              "Turbo must not be recommended at \(ram) GB")
        }
    }

    func testRecommendedIdentifierRespectsRamThreshold() {
        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 4)),
                       "openai_whisper-small")
        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 6)),
                       "parakeet-tdt-0.6b-v3")
        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 8)),
                       "parakeet-tdt-0.6b-v3")
    }

    /// #963: Parakeet on the CPU is the one model A12/A13 iPhones are offered.
    func testRecommendedIdentifierUsesParakeetOnA12AndA13IPhones() {
        for identifier in ["iPhone11,2", "iPhone11,8", "iPhone12,1", "iPhone12,8"] {
            for ram in [3, 4] {
                let device = makeCapabilities(ramGB: ram, model: identifier)
                XCTAssertEqual(ModelInfo.recommendedIdentifier(for: device), "parakeet-tdt-0.6b-v3",
                               "\(identifier) at \(ram) GB")
            }
        }
    }

    func testRecommendedIdentifierKeepsSmallOnA14FourGBIPhone() {
        let iphone12 = makeCapabilities(ramGB: 4, model: "iPhone13,2")

        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: iphone12),
                       "openai_whisper-small")
    }

    /// #921: Parakeet ran a 126 s dictation on an iPhone 13 (A15, 4 GB) in 14.5 s, so the
    /// 4 GB A15 recommends it. The 4 GB A14 was not measured and keeps Small.
    func testRecommendedIdentifierIsParakeetOnA15FourGBIPhone() {
        for identifier in ["iPhone14,4", "iPhone14,5"] {
            XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 4, model: identifier)),
                           "parakeet-tdt-0.6b-v3", identifier)
        }
        for identifier in ["iPhone13,1", "iPhone13,2"] {
            XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 4, model: identifier)),
                           "openai_whisper-small", identifier)
        }
        for identifier in ["iPhone13,3", "iPhone14,2", "iPhone16,2"] {
            XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 6, model: identifier)),
                           "parakeet-tdt-0.6b-v3", identifier)
        }
    }

    // MARK: - Issue #362: A12/A13 catalog gating

    /// On an iPhone 11 only Parakeet may be RUNNABLE (#963). Before #362,
    /// Small/Medium were downloadable and picking either reproduced the Core ML
    /// optimization hang.
    ///
    /// Issue #369: they must still be LISTED. The row is what tells the user their
    /// phone is the limit; an empty section reads as Dictus being thin.
    func testA12A13IPhonesCanRunOnlyParakeet() {
        for identifier in ["iPhone11,2", "iPhone11,8", "iPhone12,1", "iPhone12,8"] {
            let device = makeCapabilities(ramGB: 4, model: identifier)
            let rows = ModelInfo.available(on: device)
            let runnable = Set(rows.filter { $0.isSupported(on: device) }.map(\.identifier))

            XCTAssertTrue(runnable.isSubset(of: ModelInfo.preA14SelectableIdentifiers),
                          "\(identifier) can run \(runnable.subtracting(ModelInfo.preA14SelectableIdentifiers))")
            XCTAssertEqual(runnable, ["parakeet-tdt-0.6b-v3"], identifier)
            for unsupported in ["openai_whisper-small",
                                "openai_whisper-small_216MB",
                                "openai_whisper-medium",
                                "nemotron-3.5-asr-multilingual-2240ms",
                                "openai_whisper-large-v3-v20240930_turbo_632MB"] {
                XCTAssertFalse(runnable.contains(unsupported),
                               "\(identifier) must not be able to run \(unsupported)")
                XCTAssertTrue(rows.map(\.identifier).contains(unsupported),
                              "\(identifier) must still LIST \(unsupported) (issue #369)")
            }
        }
    }

    /// Issue #369's headline: the section an iPhone 11 owner opens is the full
    /// catalogue with one usable entry, not a one-line list.
    func testA12A13AvailableSectionKeepsTheWholeCatalogue() {
        let iphone11 = makeCapabilities(ramGB: 4, model: "iPhone12,1")
        let rows = ModelInfo.available(on: iphone11)
        let identifiers = Set(rows.map(\.identifier))

        // Everything visible. Since #963 the recommendation is Parakeet, which is
        // visible anyway, so the #362 exception adds nothing.
        XCTAssertEqual(identifiers, Set(ModelInfo.all.map(\.identifier)))
        XCTAssertEqual(rows.filter { $0.isSupported(on: iphone11) }.map(\.identifier),
                       ["parakeet-tdt-0.6b-v3"])
        // Tiny and Base are deprecated AND not recommended: they stay out.
        XCTAssertFalse(identifiers.contains("openai_whisper-tiny"))
        XCTAssertFalse(identifiers.contains("openai_whisper-base"))
    }

    /// Every disabled row must be able to say why. A row greyed with no sentence is
    /// the failure mode issue #369 exists to remove.
    func testEveryUnrunnableRowCarriesAReason() {
        let devices = [
            makeCapabilities(ramGB: 4, model: "iPhone12,1"),
            makeCapabilities(ramGB: 4, model: "iPhone13,2"),
            makeCapabilities(ramGB: 8, model: "iPhone16,2")
        ]
        for device in devices {
            for model in ModelInfo.available(on: device) {
                XCTAssertEqual(model.incompatibilityReason(on: device) == nil,
                               model.isSupported(on: device),
                               "\(model.identifier) on \(device.deviceModelIdentifier): reason and gate disagree")
            }
        }
    }

    func testIncompatibilityReasonNamesTheRightConstraint() {
        let iphone11 = makeCapabilities(ramGB: 4, model: "iPhone12,1")
        let a14 = makeCapabilities(ramGB: 4, model: "iPhone13,2")
        let a15 = makeCapabilities(ramGB: 4, model: "iPhone14,6")
        guard let small = ModelInfo.forIdentifier("openai_whisper-small") else {
            XCTFail("openai_whisper-small is missing from the catalogue")
            return
        }
        guard let turbo = ModelInfo.forIdentifier("openai_whisper-large-v3-v20240930_turbo_632MB") else {
            XCTFail("openai_whisper-large-v3-v20240930_turbo_632MB is missing from the catalogue")
            return
        }

        // Old chip, not memory: an iPhone 11 has the RAM, it lacks the generation.
        XCTAssertEqual(small.incompatibilityReason(on: iphone11), .hardwareGeneration)
        XCTAssertEqual(turbo.incompatibilityReason(on: iphone11), .hardwareGeneration)
        // Old chip for Turbo, not memory (#660): the A14 is below the line Argmax draws.
        XCTAssertEqual(turbo.incompatibilityReason(on: a14), .hardwareGeneration)
        XCTAssertNil(small.incompatibilityReason(on: a14))
        // Right generation, not enough memory.
        XCTAssertEqual(turbo.incompatibilityReason(on: a15), .insufficientMemory(requiredGB: 6))
    }

    func testIsSupportedOnA12A13AcceptsOnlyParakeet() {
        let iphone11 = makeCapabilities(ramGB: 4, model: "iPhone12,1")
        for model in ModelInfo.allIncludingDeprecated {
            let expected = ModelInfo.preA14SelectableIdentifiers.contains(model.identifier)
            XCTAssertEqual(model.isSupported(on: iphone11), expected,
                           "\(model.identifier) gating on iPhone 11")
        }
    }

    /// The dead-end guard (#362). Until #963 an iPhone 11 was recommended Base, which is
    /// `.deprecated` and absent from `all`, and only the exception in `available(on:)`
    /// let a user who deleted it reinstall it. Its recommendation is now Parakeet, visible
    /// in `all`, so a deleted model can always be reinstalled without the exception.
    func testPreA14RecommendationIsReinstallableWithoutTheDeprecationException() {
        let iphone11 = makeCapabilities(ramGB: 4, model: "iPhone12,1")

        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: iphone11), "parakeet-tdt-0.6b-v3")
        XCTAssertTrue(ModelInfo.all.map(\.identifier).contains("parakeet-tdt-0.6b-v3"))
        XCTAssertTrue(ModelInfo.available(on: iphone11).map(\.identifier).contains("parakeet-tdt-0.6b-v3"))
        XCTAssertFalse(ModelInfo.available(on: iphone11).map(\.identifier).contains("openai_whisper-base"))
    }

    /// The same invariant stated once for every tier: whatever the app tells a device
    /// to install must be reachable from the Settings "Available" list on that device.
    func testEveryTierCanReachItsOwnRecommendation() {
        let devices = [
            makeCapabilities(ramGB: 4, model: "iPhone11,2"),
            makeCapabilities(ramGB: 4, model: "iPhone12,1"),
            makeCapabilities(ramGB: 4, model: "iPhone13,2"),
            makeCapabilities(ramGB: 6, model: "iPhone15,4"),
            makeCapabilities(ramGB: 8, model: "iPhone16,2"),
            makeCapabilities(ramGB: 12, model: "iPhone18,1")
        ]
        for device in devices {
            let recommended = ModelInfo.recommendedIdentifier(for: device)
            XCTAssertTrue(ModelInfo.available(on: device).map(\.identifier).contains(recommended),
                          "\(device.deviceModelIdentifier) recommends \(recommended) but cannot install it")
        }
    }

    /// The deprecation exception must not leak: an A14 iPhone still sees Small, and
    /// Base stays hidden there because Small is the better model on that hardware.
    func testDeprecationExceptionDoesNotLeakToA14Devices() {
        let iphone12 = makeCapabilities(ramGB: 4, model: "iPhone13,2")
        let offered = ModelInfo.available(on: iphone12).map(\.identifier)

        XCTAssertTrue(offered.contains("openai_whisper-small"))
        XCTAssertFalse(offered.contains("openai_whisper-base"))
        XCTAssertFalse(offered.contains("openai_whisper-tiny"))
        // Issue #369: Turbo is present but disabled here, not absent.
        XCTAssertTrue(offered.contains("openai_whisper-large-v3-v20240930_turbo_632MB"))
    }

    /// Guards the >= 6 GB path against collateral damage from the A12/A13 branch.
    func testSixGBDeviceCatalogUnchanged() {
        let iphone15 = makeCapabilities(ramGB: 6, model: "iPhone15,4")
        let offered = Set(ModelInfo.available(on: iphone15).map(\.identifier))

        XCTAssertEqual(offered, Set(ModelInfo.all.map(\.identifier)))
        XCTAssertTrue(offered.contains("parakeet-tdt-0.6b-v3"))
        XCTAssertTrue(offered.contains("openai_whisper-large-v3-v20240930_turbo_632MB"))
    }

    /// Issue #369 criterion: on a 8 GB+ device nothing is disabled and the section
    /// looks exactly as it does today.
    func testNothingIsDisabledOnEightGBDevices() {
        let iphone15ProMax = makeCapabilities(ramGB: 8, model: "iPhone16,2")
        let rows = ModelInfo.available(on: iphone15ProMax)

        XCTAssertEqual(rows.map(\.identifier), ModelInfo.all.map(\.identifier))
        XCTAssertTrue(rows.allSatisfy { $0.isSupported(on: iphone15ProMax) })
    }

    // MARK: - Issue #612: pre-A14 iPads

    /// The reported device: an iPad Pro 11" 2018 (A12X). At 4 GB the RAM rule handed
    /// it Small (#612). Since #963 every A12X/A12Z iPad Pro, 4 or 6 GB, gets Parakeet on
    /// the CPU, the chip rule and not the RAM one.
    func testA12XAndA12ZIPadProsAreRecommendedParakeetNotSmall() {
        let devices = [
            makeCapabilities(ramGB: 4, model: "iPad8,1"),
            makeCapabilities(ramGB: 6, model: "iPad8,3"),
            makeCapabilities(ramGB: 6, model: "iPad8,9"),
            makeCapabilities(ramGB: 6, model: "iPad8,11")
        ]
        for device in devices {
            XCTAssertEqual(ModelInfo.recommendedIdentifier(for: device), "parakeet-tdt-0.6b-v3",
                           "\(device.deviceModelIdentifier) at \(device.physicalMemoryGB) GB")
        }
    }

    func testA12AndA13IPadsAreRecommendedParakeet() {
        // iPad11,3 = iPad Air 3 (A12), iPad12,1 = iPad 9th gen (A13), iPad7,5 = iPad
        // 6th gen (A10), the oldest iPad iPadOS 17 still installs on.
        for identifier in ["iPad11,1", "iPad11,3", "iPad11,6", "iPad12,1", "iPad12,2", "iPad7,5"] {
            let device = makeCapabilities(ramGB: 3, model: identifier)
            XCTAssertEqual(ModelInfo.recommendedIdentifier(for: device), "parakeet-tdt-0.6b-v3", identifier)
        }
    }

    /// The floor stops at A14: the iPad Air 4 and iPad 10th gen keep Small at 4 GB,
    /// the M1 iPad Pro keeps Parakeet.
    func testA14AndM1IPadsAreUnchanged() {
        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 4, model: "iPad13,1")),
                       "openai_whisper-small")
        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 4, model: "iPad13,18")),
                       "openai_whisper-small")
        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 8, model: "iPad13,4")),
                       "parakeet-tdt-0.6b-v3")

        let m1 = makeCapabilities(ramGB: 8, model: "iPad13,4")
        XCTAssertEqual(ModelInfo.available(on: m1).map(\.identifier), ModelInfo.all.map(\.identifier))
        // #660: Argmax's M1 entry omits Turbo, so that row is listed disabled. Cohere Nano
        // (#1164) asks for an A15 or later, which an M1 is not in `DeviceCapabilities`' reading.
        for model in ModelInfo.available(on: m1) {
            let expected: ModelInfo.IncompatibilityReason? =
                [turbo632, "cohere-transcribe-2-nano-q8"].contains(model.identifier) ? .hardwareGeneration : nil
            XCTAssertEqual(model.incompatibilityReason(on: m1), expected, model.identifier)
        }
    }

    /// The iPhone side of the same rule: A12/A13 get Parakeet (#963), A14 keeps
    /// Small at 4 GB and Parakeet at 6 GB (the iPhone 12 Pro / Pro Max).
    func testIPhoneRecommendationsAreUnchangedByTheFloor() {
        XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 4, model: "iPhone12,1")),
                       "parakeet-tdt-0.6b-v3")
        for identifier in ["iPhone13,1", "iPhone13,2"] {
            XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 4, model: identifier)),
                           "openai_whisper-small", identifier)
        }
        for identifier in ["iPhone13,3", "iPhone13,4"] {
            XCTAssertEqual(ModelInfo.recommendedIdentifier(for: makeCapabilities(ramGB: 6, model: identifier)),
                           "parakeet-tdt-0.6b-v3", identifier)
        }
    }

    /// Settings on a pre-A14 iPad: the whole catalogue is listed (issue #369), only
    /// Parakeet can run (#963), and every other row says it is the hardware generation —
    /// not memory, even on a 6 GB iPad Pro where the RAM rule alone would pass.
    func testPreA14IPadsGateEverythingButParakeet() {
        for device in [makeCapabilities(ramGB: 4, model: "iPad8,1"),
                       makeCapabilities(ramGB: 6, model: "iPad8,3"),
                       makeCapabilities(ramGB: 3, model: "iPad11,3"),
                       makeCapabilities(ramGB: 3, model: "iPad12,1")] {
            let name = "\(device.deviceModelIdentifier) at \(device.physicalMemoryGB) GB"
            for model in ModelInfo.allIncludingDeprecated {
                let expected: ModelInfo.IncompatibilityReason? =
                    ModelInfo.preA14SelectableIdentifiers.contains(model.identifier) ? nil : .hardwareGeneration
                XCTAssertEqual(model.incompatibilityReason(on: device), expected, "\(model.identifier) on \(name)")
            }

            let rows = ModelInfo.available(on: device)
            XCTAssertEqual(Set(rows.map(\.identifier)), Set(ModelInfo.all.map(\.identifier)), name)
            XCTAssertEqual(rows.filter { $0.isSupported(on: device) }.map(\.identifier),
                           ["parakeet-tdt-0.6b-v3"], name)
        }
    }

    // MARK: - Supported identifiers

    func testSupportedIdentifiersMatchesAllIncludingDeprecated() {
        let ids = ModelInfo.supportedIdentifiers
        XCTAssertEqual(ids.count, ModelInfo.allIncludingDeprecated.count)
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertTrue(ids.contains(model.identifier))
        }
    }

    // MARK: - Labels backward compat

    func testEachModelHasNonEmptyLabels() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertFalse(model.displayName.isEmpty, "\(model.identifier) has empty displayName")
            XCTAssertFalse(model.sizeLabel.isEmpty, "\(model.identifier) has empty sizeLabel")
        }
    }

    // MARK: - Announced size (issue #372)

    /// The label and the byte count can no longer disagree, because there is only
    /// one number. This pins the rendering so the card keeps printing the same MB
    /// figure the download progress counts down from.
    func testSizeLabelIsDerivedFromSizeBytes() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertEqual(model.sizeLabel(locale: Self.english), "~\(model.sizeBytes / 1_000_000) MB",
                           "\(model.identifier) label and byte count disagree")
        }
        XCTAssertEqual(ModelInfo.forIdentifier("openai_whisper-small")?.sizeLabel(locale: Self.english), "~486 MB")
    }

    // MARK: - Localized size unit (issue #661)

    /// Pinned because `sizeLabel` follows the current locale, and `swift test`
    /// inherits the Mac's: on a French Mac the English assertions would read "Mo".
    static let english = Locale(identifier: "en_US")
    static let french = Locale(identifier: "fr_FR")

    /// A French iPhone read "~217 MB" on every model card. The unit is "Mo" there,
    /// and the figure must stay the same truncated megabyte count as in English.
    func testSizeLabelUsesTheFrenchUnitInFrench() throws {
        let compact = try XCTUnwrap(ModelInfo.forIdentifier("openai_whisper-small_216MB"))
        let figure = compact.sizeBytes / 1_000_000
        let label = compact.sizeLabel(locale: Self.french)
        // The separator is a narrow no-break space from ICU; its exact code point is
        // ICU's to choose, so the assertion checks the figure and the unit around it.
        XCTAssertTrue(label.hasPrefix("~\(figure)"), label)
        XCTAssertTrue(label.hasSuffix("Mo"), label)
        XCTAssertFalse(label.contains("MB"), label)
    }

    /// The formatter must not round the figure up, nor switch a large model to GB,
    /// nor group its digits: the card has to print what the download counter prints.
    func testSizeLabelKeepsTheTruncatedMegabyteFigure() {
        for model in ModelInfo.allIncludingDeprecated {
            let figure = model.sizeBytes / 1_000_000
            XCTAssertTrue(model.sizeLabel(locale: Self.french).hasPrefix("~\(figure)"),
                          "\(model.identifier): \(model.sizeLabel(locale: Self.french))")
        }
    }

    /// The property is the current-locale rendering, nothing else.
    func testSizeLabelPropertyFollowsTheCurrentLocale() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertEqual(model.sizeLabel, model.sizeLabel(locale: .autoupdatingCurrent))
        }
    }

    /// A zero or negative size would render as "~0 MB" on the card and would make
    /// the download-time reconciliation in `ModelRepoDownloader` skip the entry.
    func testEveryCatalogueEntryDeclaresAPositiveSize() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertGreaterThan(model.sizeBytes, 0, "\(model.identifier) declares no size")
        }
    }

    // MARK: - Issue #660: Turbo needs an A15, whatever the RAM

    private let turboVariants = ["openai_whisper-large-v3-v20240930_turbo_632MB",
                                 "openai_whisper-large-v3_turbo_954MB"]

    /// The A14 iPhones and the A14/M1 iPads, at the RAM they ship with: Argmax lists
    /// neither Turbo variant for any of them, so 6 GB and more does not help.
    func testTurboRefusedOnA14AndOlderWhateverTheRam() {
        let devices = [
            makeCapabilities(ramGB: 4, model: "iPhone13,1"),   // iPhone 12 mini
            makeCapabilities(ramGB: 4, model: "iPhone13,2"),   // iPhone 12
            makeCapabilities(ramGB: 6, model: "iPhone13,3"),   // iPhone 12 Pro
            makeCapabilities(ramGB: 6, model: "iPhone13,4"),   // iPhone 12 Pro Max
            makeCapabilities(ramGB: 4, model: "iPad13,2"),     // iPad Air 4 (A14)
            makeCapabilities(ramGB: 8, model: "iPad13,8"),     // iPad Pro 12.9" M1
            makeCapabilities(ramGB: 16, model: "iPad13,11"),   // iPad Pro M1, 16 GB
            makeCapabilities(ramGB: 4, model: "iPhone12,1"),   // iPhone 11
            makeCapabilities(ramGB: 3, model: "iPhone11,8")    // iPhone XR
        ]
        for identifier in turboVariants {
            guard let turbo = ModelInfo.forIdentifier(identifier) else {
                return XCTFail("\(identifier) is missing from the catalogue")
            }
            for device in devices {
                XCTAssertEqual(turbo.incompatibilityReason(on: device), .hardwareGeneration,
                               "\(identifier) on \(device.deviceModelIdentifier)")
            }
        }
    }

    /// The A15 line and up, from the iPhone 13 family and the SE 3 to a future family.
    func testTurboOfferedOnA15AndNewerWithSixGB() {
        let devices = [
            makeCapabilities(ramGB: 6, model: "iPhone14,2"),   // iPhone 13 Pro
            makeCapabilities(ramGB: 6, model: "iPhone14,3"),   // iPhone 13 Pro Max
            makeCapabilities(ramGB: 6, model: "iPhone14,7"),   // iPhone 14
            makeCapabilities(ramGB: 6, model: "iPhone15,2"),   // iPhone 14 Pro
            makeCapabilities(ramGB: 8, model: "iPhone16,2"),   // iPhone 15 Pro Max
            makeCapabilities(ramGB: 8, model: "iPhone17,1"),   // iPhone 16 Pro
            makeCapabilities(ramGB: 12, model: "iPhone18,1"),  // iPhone 17 Pro
            makeCapabilities(ramGB: 12, model: "iPhone19,1"),  // a family Argmax does not list yet
            makeCapabilities(ramGB: 12, model: "iPhone19,2"),  // iPhone 18 Pro (#897)
            makeCapabilities(ramGB: 12, model: "iPhone19,3"),  // iPhone 18 Pro Max (#897)
            makeCapabilities(ramGB: 8, model: "iPad14,3")      // iPad Pro M2
        ]
        for identifier in turboVariants {
            guard let turbo = ModelInfo.forIdentifier(identifier) else {
                return XCTFail("\(identifier) is missing from the catalogue")
            }
            for device in devices {
                XCTAssertNil(turbo.incompatibilityReason(on: device),
                             "\(identifier) on \(device.deviceModelIdentifier)")
            }
        }
    }

    /// The iPhone 13 and the iPhone SE 3rd gen have the chip and not the memory (4 GB):
    /// the A15 line does not lift the RAM rule, and they are refused on memory, as before.
    func testA15WithFourGBIsStillRefusedOnMemory() {
        for model in ["iPhone14,5", "iPhone14,6"] {
            for identifier in turboVariants {
                XCTAssertEqual(ModelInfo.forIdentifier(identifier)?
                                   .incompatibilityReason(on: makeCapabilities(ramGB: 4, model: model)),
                               .insufficientMemory(requiredGB: 6), "\(identifier) on \(model)")
            }
        }
    }

    /// Identifiers that are neither iPhone nor iPad keep the RAM rule alone, as before
    /// #660: a Mac, a simulator reporting its host architecture, a test placeholder.
    func testNonIPhoneOrIPadIdentifiersKeepTheRamRule() {
        for model in ["arm64", "x86_64", "Mac15,3", "iPhoneTest,1"] {
            XCTAssertNil(ModelInfo.forIdentifier(turbo632)?.incompatibilityReason(on: makeCapabilities(ramGB: 8, model: model)),
                         model)
            XCTAssertEqual(ModelInfo.forIdentifier(turbo632)?.incompatibilityReason(on: makeCapabilities(ramGB: 4, model: model)),
                           .insufficientMemory(requiredGB: 6), model)
        }
    }

    /// An A14 user who installed Turbo under an earlier build keeps dictating with it: the
    /// gate only blocks new downloads (#660, no migration). The identifier still resolves,
    /// so the launch preload keeps Turbo's 300 s budget, and the recommendation is never Turbo.
    func testA14TurboStaysResolvableForUsersWhoHoldIt() {
        let iphone12Pro = makeCapabilities(ramGB: 6, model: "iPhone13,3")
        for identifier in turboVariants {
            XCTAssertNotNil(ModelInfo.forIdentifier(identifier), identifier)
            XCTAssertEqual(ModelInfo.preloadDeadlineSeconds(for: identifier), 300, identifier)
        }
        XCTAssertNotEqual(ModelInfo.recommendedIdentifier(for: iphone12Pro), turbo632)
        XCTAssertNotEqual(ModelInfo.recommendedIdentifier(forSpokenLanguage: "zh", on: iphone12Pro), turbo632)
    }

    /// Whatever the language, a device below the A15 is recommended a model it can run,
    /// and never Turbo (#660).
    func testTheRecommendationOnAPreA15DeviceIsNeverTurboAndAlwaysRunnable() {
        let devices = [("iPhone13,3", 6), ("iPhone13,2", 4), ("iPhone12,1", 4), ("iPad13,4", 8)]
        for (identifier, ram) in devices {
            let capabilities = makeCapabilities(ramGB: ram, model: identifier)
            XCTAssertTrue(capabilities.isPreA15, identifier)
            for language in ["fr", "en", "zh", "ja"] {
                let target = ModelInfo.recommendedIdentifier(forSpokenLanguage: language, on: capabilities)
                XCTAssertFalse(ModelInfo.turboIdentifiers.contains(target), "\(identifier) \(language)")
                XCTAssertEqual(ModelInfo.forIdentifier(target)?.isSupported(on: capabilities), true,
                               "\(identifier) \(language) → \(target)")
            }
        }
    }

    // MARK: - Issue #931: Turbo fails on the iPad Pro M4

    /// The four iPad Pro M4 identifiers (11" and 13", Wi-Fi and cellular), at the RAM they
    /// ship with (8 GB, 16 GB on the 1 TB and 2 TB models). A tester's `iPad16,5` failed
    /// about 29 of 38 Turbo transcriptions with a Core ML prediction error, so the picker
    /// stops offering either Turbo variant there, whatever the memory.
    func testTurboRefusedOnTheIPadProM4() {
        let devices = [
            makeCapabilities(ramGB: 8, model: "iPad16,3"),     // iPad Pro 11" M4, Wi-Fi
            makeCapabilities(ramGB: 8, model: "iPad16,4"),     // iPad Pro 11" M4, cellular
            makeCapabilities(ramGB: 8, model: "iPad16,5"),     // iPad Pro 13" M4, Wi-Fi (#931)
            makeCapabilities(ramGB: 16, model: "iPad16,6")     // iPad Pro 13" M4, cellular
        ]
        for identifier in turboVariants {
            guard let turbo = ModelInfo.forIdentifier(identifier) else {
                return XCTFail("\(identifier) is missing from the catalogue")
            }
            for device in devices {
                XCTAssertEqual(turbo.incompatibilityReason(on: device), .hardwareGeneration,
                               "\(identifier) on \(device.deviceModelIdentifier)")
            }
        }
    }

    /// Only Turbo is refused on the iPad Pro M4: every other catalogue model keeps the
    /// verdict it had, Parakeet included (it works on the reporter's iPad).
    func testOnlyTurboChangesOnTheIPadProM4() {
        let ipadProM4 = makeCapabilities(ramGB: 8, model: "iPad16,5")
        for model in ModelInfo.allIncludingDeprecated where !ModelInfo.turboIdentifiers.contains(model.identifier) {
            XCTAssertNil(model.incompatibilityReason(on: ipadProM4), model.identifier)
        }
    }

    /// Devices #931 must not touch: the reporter's iPad mini, the other `iPad16,*` iPads
    /// (iPad mini A17 Pro, iPad Air M4), the M5 iPad Pro and the A15+ iPhones keep Turbo.
    func testTurboStaysOfferedOutsideTheIPadProM4() {
        let devices = [
            makeCapabilities(ramGB: 8, model: "iPad19,1"),     // iPad mini, where Turbo works (#931)
            makeCapabilities(ramGB: 8, model: "iPad16,1"),     // iPad mini A17 Pro
            makeCapabilities(ramGB: 8, model: "iPad16,8"),     // iPad Air 11" M4
            makeCapabilities(ramGB: 8, model: "iPad16,11"),    // iPad Air 13" M4
            makeCapabilities(ramGB: 12, model: "iPad17,3"),    // iPad Pro 13" M5
            makeCapabilities(ramGB: 8, model: "iPad14,3"),     // iPad Pro M2
            makeCapabilities(ramGB: 6, model: "iPhone14,2"),   // iPhone 13 Pro
            makeCapabilities(ramGB: 8, model: "iPhone16,2"),   // iPhone 15 Pro Max
            makeCapabilities(ramGB: 12, model: "iPhone18,1")   // iPhone 17 Pro
        ]
        for identifier in turboVariants {
            for device in devices {
                XCTAssertNil(ModelInfo.forIdentifier(identifier)?.incompatibilityReason(on: device),
                             "\(identifier) on \(device.deviceModelIdentifier)")
            }
        }
    }

    /// The recommendation agrees with the picker on the iPad Pro M4: never Turbo, always a
    /// model the device can download. An installed Turbo still resolves with its 300 s
    /// preload budget, so a user who holds it keeps dictating with it (no migration).
    func testTheIPadProM4IsNeverRecommendedTurboAndKeepsAnInstalledOne() {
        let ipadProM4 = makeCapabilities(ramGB: 8, model: "iPad16,5")
        for language in ["fr", "en", "zh", "ja", "ko", "ar"] {
            let target = ModelInfo.recommendedIdentifier(forSpokenLanguage: language, on: ipadProM4)
            XCTAssertFalse(ModelInfo.turboIdentifiers.contains(target), language)
            XCTAssertEqual(ModelInfo.forIdentifier(target)?.isSupported(on: ipadProM4), true,
                           "\(language) → \(target)")
        }
        for identifier in turboVariants {
            XCTAssertNotNil(ModelInfo.forIdentifier(identifier), identifier)
            XCTAssertEqual(ModelInfo.preloadDeadlineSeconds(for: identifier), 300, identifier)
        }
        // Unchanged for the iPad mini: a non-Parakeet language is still recommended Turbo.
        XCTAssertEqual(ModelInfo.recommendedIdentifier(forSpokenLanguage: "zh",
                                                       on: makeCapabilities(ramGB: 8, model: "iPad19,1")),
                       turbo632)
    }

    /// The gate's set is exactly the two catalogue variants, both still resolvable (#660).
    func testTurboIdentifiersAreBothCatalogueVariants() {
        XCTAssertEqual(ModelInfo.turboIdentifiers, Set(turboVariants))
        for identifier in ModelInfo.turboIdentifiers {
            XCTAssertNotNil(ModelInfo.forIdentifier(identifier), identifier)
        }
    }

    // MARK: - Issue #408: the Turbo swap and the users left on the old variant

    private let turbo632 = "openai_whisper-large-v3-v20240930_turbo_632MB"
    private let turbo954 = "openai_whisper-large-v3_turbo_954MB"

    /// The swap itself. The byte count is the exact recursive sum of the served
    /// `<identifier>/` directory, re-derived 2026-08-25 by the same method that
    /// reproduces the `_954MB` constant below exactly.
    /// `ModelCatalogueSizeAuditTests` re-measures it against the live repository.
    func testTurboIsTheV20240930VariantAtItsServedSize() {
        guard let turbo = ModelInfo.forIdentifier(turbo632) else {
            XCTFail("\(turbo632) is missing from the catalogue")
            return
        }
        XCTAssertEqual(turbo.sizeBytes, 645_668_913)
        XCTAssertEqual(turbo.sizeLabel(locale: Self.english), "~645 MB")
        XCTAssertEqual(turbo.displayName, "Turbo")
        XCTAssertEqual(turbo.engine, .whisperKit)
        XCTAssertEqual(turbo.visibility, .available)
        // `accuracyScore` is hand-assigned, like every entry's. `speedScore` is not:
        // it comes from a device reading of 8.78x realtime (see the catalogue comment).
        XCTAssertEqual(turbo.accuracyScore, 0.9)
        XCTAssertEqual(turbo.speedScore, 0.75)
    }

    /// The card has to rank Turbo above Medium on speed, because the device says it is.
    ///
    /// Written as an ordering rather than as three constants: the numbers will move
    /// again when the catalogue gets the WER recalibration it is still owed, and this
    /// test should survive that and keep defending the thing #408 measured. #171
    /// predicted the opposite ordering from architecture alone — the encoder is the
    /// bulk of this variant, so it "should" have stayed slower than Medium — and the
    /// measurement falsified it. That is the regression worth pinning.
    func testTurboOutranksMediumOnSpeedAsMeasured() {
        guard let turbo = ModelInfo.forIdentifier(turbo632),
              let medium = ModelInfo.forIdentifier("openai_whisper-medium"),
              let small = ModelInfo.forIdentifier("openai_whisper-small"),
              let old = ModelInfo.forIdentifier(turbo954) else {
            XCTFail("the catalogue must resolve all four")
            return
        }
        // Measured RTF on an iPhone 15 Pro Max: Small 17.3x, turbo632 8.78x,
        // Medium 4.16x, turbo954 2.70x. The scores must carry that same order.
        XCTAssertGreaterThan(small.speedScore, turbo.speedScore)
        XCTAssertGreaterThan(turbo.speedScore, medium.speedScore)
        XCTAssertGreaterThan(medium.speedScore, old.speedScore)
    }

    /// The swap must be a strict size reduction on the model the user downloads —
    /// 39% smaller is half of why #408 was worth doing.
    func testTheNewTurboIsSmallerThanTheOneItReplaces() {
        guard let new = ModelInfo.forIdentifier(turbo632),
              let old = ModelInfo.forIdentifier(turbo954) else {
            XCTFail("both Turbo variants must resolve")
            return
        }
        XCTAssertLessThan(new.sizeBytes, old.sizeBytes)
        XCTAssertEqual(old.sizeBytes, 1_052_848_880, "the superseded entry keeps its measured size")
    }

    /// The migration route, stated as the contract it has to honour: a user who
    /// downloaded 1.05 GB of Turbo on an earlier build keeps that model working.
    /// Every lookup the dictation path makes must still resolve it.
    func testTheSupersededTurboStaysResolvableForUsersWhoHoldIt() {
        guard let old = ModelInfo.forIdentifier(turbo954) else {
            XCTFail("\(turbo954) must stay resolvable — users have it on disk")
            return
        }
        XCTAssertEqual(old.visibility, .deprecated)
        XCTAssertTrue(ModelInfo.supportedIdentifiers.contains(turbo954))
        // The Settings "Downloaded" section filters `allIncludingDeprecated` by
        // download state, so presence here is what keeps the row (and its Delete
        // affordance) reachable.
        XCTAssertTrue(ModelInfo.allIncludingDeprecated.map(\.identifier).contains(turbo954))
    }

    /// The other half of the contract: it stops being offered. No device tier may
    /// surface it as something to download, or a user would pay 1.05 GB for the
    /// variant #171 measured as the worse one.
    func testTheSupersededTurboIsOfferedToNobody() {
        XCTAssertFalse(ModelInfo.all.map(\.identifier).contains(turbo954))
        let devices = [
            makeCapabilities(ramGB: 4, model: "iPhone11,2"),
            makeCapabilities(ramGB: 4, model: "iPhone12,1"),
            makeCapabilities(ramGB: 4, model: "iPhone13,2"),
            makeCapabilities(ramGB: 6, model: "iPhone15,4"),
            makeCapabilities(ramGB: 8, model: "iPhone16,2"),
            makeCapabilities(ramGB: 12, model: "iPhone18,1")
        ]
        for device in devices {
            let offered = ModelInfo.available(on: device).map(\.identifier)
            XCTAssertFalse(offered.contains(turbo954),
                           "\(device.deviceModelIdentifier) is still offered the superseded Turbo")
            XCTAssertTrue(offered.contains(turbo632),
                          "\(device.deviceModelIdentifier) cannot see the current Turbo")
        }
    }

    /// A deprecated entry still has to answer for itself: the "Downloaded" section is
    /// ungated, so an old-variant row on a 4 GB phone renders disabled and must carry
    /// the same reason it carried before the swap (issue #369).
    func testTheSupersededTurboKeepsItsMemoryGate() {
        guard let old = ModelInfo.forIdentifier(turbo954),
              let new = ModelInfo.forIdentifier(turbo632) else {
            XCTFail("both Turbo variants must resolve")
            return
        }
        let a14 = makeCapabilities(ramGB: 4, model: "iPhone13,2")
        let iphoneSE3 = makeCapabilities(ramGB: 4, model: "iPhone14,6")
        let iphone15ProMax = makeCapabilities(ramGB: 8, model: "iPhone16,2")

        // Argmax lists both variants for exactly the same device families, so the
        // gate must not diverge between them.
        XCTAssertEqual(old.incompatibilityReason(on: a14), .hardwareGeneration)
        XCTAssertEqual(new.incompatibilityReason(on: a14), .hardwareGeneration)
        XCTAssertEqual(old.incompatibilityReason(on: iphoneSE3), .insufficientMemory(requiredGB: 6))
        XCTAssertEqual(new.incompatibilityReason(on: iphoneSE3), .insufficientMemory(requiredGB: 6))
        XCTAssertNil(old.incompatibilityReason(on: iphone15ProMax))
        XCTAssertNil(new.incompatibilityReason(on: iphone15ProMax))
    }

    /// Two rows both called "Turbo" is what a user holding both variants would read
    /// in the "Downloaded" section, with only the size to tell them apart.
    func testTheTwoTurboVariantsAreDistinguishableInTheUI() {
        let names = ModelInfo.allIncludingDeprecated.map(\.displayName)
        XCTAssertEqual(Set(names).count, names.count, "two catalogue rows share a display name")
        XCTAssertEqual(ModelInfo.forIdentifier(turbo954)?.displayName, "Turbo (Legacy)")
    }

    /// Issue #665: DictusApp's `localizedDisplayName` translates the qualifier by
    /// matching these two identifiers, and uses these exact English names as its
    /// string catalog keys. A renamed identifier would silently drop the French name
    /// (the switch falls back to `displayName`); a reworded name would orphan the
    /// translation. `displayName` itself stays the unlocalized English form.
    func testQualifiedNamesKeepTheIdentifiersAndKeysTheAppTranslates() {
        XCTAssertEqual(ModelInfo.forIdentifier("openai_whisper-small_216MB")?.displayName, "Small (Quantized)")
        XCTAssertEqual(ModelInfo.forIdentifier(turbo954)?.displayName, "Turbo (Legacy)")
        // No other entry carries a qualifier the app would need to translate.
        let qualified = ModelInfo.allIncludingDeprecated.filter { $0.displayName.contains("(") }
        XCTAssertEqual(Set(qualified.map(\.identifier)), ["openai_whisper-small_216MB", turbo954])
    }

    /// The predicate behind the `modelDownloadSizeMismatch` log line. The 250 MB case
    /// is the bug this issue was filed for: that was the announced size while the
    /// repository served 486 MB, and it has to read as drift.
    func testSizeDriftIsJudgedAgainstTheAnnouncedSize() {
        guard let small = ModelInfo.forIdentifier("openai_whisper-small") else {
            XCTFail("openai_whisper-small is missing from the catalogue")
            return
        }
        XCTAssertFalse(small.sizeHasDrifted(fromMeasured: small.sizeBytes))
        XCTAssertFalse(small.sizeHasDrifted(fromMeasured: Int64(Double(small.sizeBytes) * 1.04)))
        XCTAssertFalse(small.sizeHasDrifted(fromMeasured: Int64(Double(small.sizeBytes) * 0.96)))
        XCTAssertTrue(small.sizeHasDrifted(fromMeasured: Int64(Double(small.sizeBytes) * 1.10)))
        XCTAssertTrue(small.sizeHasDrifted(fromMeasured: 250_000_000))
        // A repository that reports no sizes is a missing measurement, not drift.
        XCTAssertFalse(small.sizeHasDrifted(fromMeasured: 0))
    }

    // MARK: - Per-model prewarm budget (issue #406)

    /// The acceptance criterion, stated as the comparison that motivated the issue.
    ///
    /// When #406 was written the only documented Turbo compile duration was the
    /// "~2 min on a 15 Pro Max" in `ModelLoadingOverlay.swift` — 120s, exactly where
    /// the old global guard sat, and measured on a variant #408 has since replaced. A
    /// budget equal to the compile it is supposed to survive is not a guard, it is a
    /// coin flip, and the field flipped it twice on 2026-08-25.
    ///
    /// Issue #432 replaced that prose with a measurement, so the comparison is now
    /// made against the catalogue's own reading rather than against a remembered
    /// figure. Deliberately written as `>`, not `== 300`: both numbers are expected
    /// to move as more devices report. What must not move is the relationship.
    func testTurboBudgetExceedsItsMeasuredCompileDuration() {
        guard let turbo = ModelInfo.forIdentifier(turbo632) else {
            XCTFail("\(turbo632) is missing from the catalogue")
            return
        }
        guard let measuredCompileSeconds = turbo.firstPreparationSeconds else {
            XCTFail("\(turbo632) no longer carries the measurement the budget is sized against")
            return
        }
        XCTAssertGreaterThan(turbo.prewarmTimeoutSeconds, measuredCompileSeconds)
        XCTAssertEqual(turbo.prewarmTimeoutSeconds, 300)
        // The superseded variant is the one that actually timed out at 120s in the
        // TestFlight report, so it must not be left asserting 120 either.
        XCTAssertEqual(ModelInfo.forIdentifier(turbo954)?.prewarmTimeoutSeconds, 300)
    }

    /// The default exists so that giving Turbo a budget did not silently re-time
    /// every other model. Everything that is not Turbo stays on the Phase 37 value.
    ///
    /// Nemotron is the one other exception (#558), and for Turbo's reason: its first
    /// compile on a phone has never been watched, and the budget must let it finish.
    /// Cohere Nano (#1164) takes the same exception for the same reason.
    func testEveryNonTurboModelKeepsTheDefaultBudget() {
        XCTAssertEqual(ModelInfo.defaultPrewarmTimeoutSeconds, 120)
        let longCompileIdentifiers: Set<String> = [
            turbo632, turbo954, "nemotron-3.5-asr-multilingual-2240ms", "cohere-transcribe-2-nano-q8"
        ]
        for model in ModelInfo.allIncludingDeprecated where !longCompileIdentifiers.contains(model.identifier) {
            XCTAssertEqual(
                model.prewarmTimeoutSeconds,
                ModelInfo.defaultPrewarmTimeoutSeconds,
                "\(model.identifier) should inherit the default budget, not declare its own"
            )
        }
    }

    /// Issue #362 is the reason the global value was not simply doubled: on an
    /// unsupported A13, Whisper Small never finishes compiling, and this guard is the
    /// only thing that ends the SPINNER — it does not end the compile, which nothing
    /// can (issue #427). Widening Turbo must not widen that wait.
    func testWhisperSmallKeepsTheShortBudgetThatEndsTheA13Spinner() {
        XCTAssertEqual(ModelInfo.forIdentifier("openai_whisper-small")?.prewarmTimeoutSeconds, 120)
        XCTAssertEqual(ModelInfo.forIdentifier("openai_whisper-base")?.prewarmTimeoutSeconds, 120)
    }

    /// Issue #422: this field was purely declarative on Parakeet until the Parakeet
    /// prewarm was made to read it, and a catalogue that declares a budget nothing
    /// enforces is a trap for the next reader. The number is deliberately inherited
    /// rather than chosen — see the entry — so what this pins is the provenance: it
    /// must stay the Phase 37 default, and it must stay far above the ~17s Parakeet
    /// Encoder reading that default was calibrated on, because onboarding's default
    /// model is not where a tight budget gets tried out.
    ///
    /// The device measurement #422 was owed has since arrived and agrees: 17252 ms on
    /// an iPhone16,2 at `thermal=serious`, 2026-08-30. `firstPreparationSeconds` stays
    /// nil all the same, and that is now a decision rather than a gap — putting a
    /// duration on the onboarding preparation screen for the default model is a copy
    /// decision (issue #432), not a consequence of having measured one compile.
    func testParakeetKeepsTheInheritedBudgetItsPathNowEnforces() {
        guard let parakeet = ModelInfo.forIdentifier("parakeet-tdt-0.6b-v3") else {
            XCTFail("parakeet-tdt-0.6b-v3 is missing from the catalogue")
            return
        }
        XCTAssertEqual(parakeet.prewarmTimeoutSeconds, ModelInfo.defaultPrewarmTimeoutSeconds)
        let phase37EncoderSeconds = 17
        XCTAssertGreaterThan(parakeet.prewarmTimeoutSeconds, phase37EncoderSeconds * 4)
        // Not promoted to `firstPreparationSeconds`, deliberately — see above. This is
        // the assertion to update if that copy decision is ever made, rather than
        // letting it be quietly outgrown.
        XCTAssertNil(parakeet.firstPreparationSeconds)
    }

    /// Why a five-minute budget is safe to declare at all: no #362-class device can
    /// ever be handed it. Both Turbo variants are gated out on A12/A13 by the Argmax
    /// support matrix and on sub-6 GB devices by RAM, so a prewarm carrying 300s can
    /// only start on hardware where a long compile is the expected outcome.
    func testTheWiderBudgetIsUnreachableFromTheDevicesThatNeedTheShortOne() {
        let constrained = [
            makeCapabilities(ramGB: 4, model: "iPhone12,1"),   // iPhone 11, A13 — issue #362
            makeCapabilities(ramGB: 4, model: "iPhone11,2"),   // iPhone XS, A12
            makeCapabilities(ramGB: 4, model: "iPhone13,2")    // iPhone 12, A14, supported but 4 GB
        ]
        for capabilities in constrained {
            for identifier in [turbo632, turbo954] {
                guard let turbo = ModelInfo.forIdentifier(identifier) else {
                    XCTFail("\(identifier) is missing from the catalogue")
                    return
                }
                XCTAssertFalse(
                    turbo.isSupported(on: capabilities),
                    "\(identifier) must stay gated on \(capabilities.deviceModelIdentifier)"
                )
            }
        }
    }

    /// Every budget has to be a usable deadline. A zero or negative value would make
    /// `withPrewarmTimeout` fire before the compile starts, which since issue #427
    /// means abandoning it the instant it begins.
    func testEveryCatalogueEntryDeclaresAUsableBudget() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertGreaterThan(
                model.prewarmTimeoutSeconds,
                0,
                "\(model.identifier) declares a non-positive prewarm budget"
            )
        }
    }

    // MARK: - Launch preload deadline (issue #428)

    /// The launch preload reads the same per-model budget the download path does. The
    /// point of routing it through one accessor is that Turbo's disagreement with
    /// everything else (issue #406) cannot be true in one place and false in the other.
    func testThePreloadDeadlineIsThePerModelBudget() {
        XCTAssertEqual(ModelInfo.preloadDeadlineSeconds(for: turbo632), 300)
        XCTAssertEqual(ModelInfo.preloadDeadlineSeconds(for: turbo954), 300)
        XCTAssertEqual(ModelInfo.preloadDeadlineSeconds(for: "openai_whisper-medium"), 120)
        XCTAssertEqual(ModelInfo.preloadDeadlineSeconds(for: "openai_whisper-small"), 120)
    }

    /// An identifier the catalogue does not know must still get a deadline. Before #428
    /// this path had none at all, and "no entry" is exactly the shape a model left over
    /// from an older build has — the one case where waiting forever is most likely.
    func testAnUnknownModelStillGetsADeadline() {
        XCTAssertEqual(
            ModelInfo.preloadDeadlineSeconds(for: "openai_whisper-from-a-future-build"),
            ModelInfo.defaultPrewarmTimeoutSeconds
        )
        XCTAssertGreaterThan(ModelInfo.preloadDeadlineSeconds(for: ""), 0)
    }

    /// Every catalogue entry has to be reachable through the accessor, or a model would
    /// silently fall back to the default while declaring something else.
    func testEveryCatalogueEntryResolvesToItsOwnDeadline() {
        for model in ModelInfo.allIncludingDeprecated {
            XCTAssertEqual(
                ModelInfo.preloadDeadlineSeconds(for: model.identifier),
                model.prewarmTimeoutSeconds,
                "\(model.identifier) does not resolve to the budget it declares"
            )
        }
    }

    // MARK: - Measured first preparation (issue #432)

    /// The two readings the preparation screen speaks from. Written as literals rather
    /// than derived from anything, because they are measurements: if one changes it is
    /// because somebody watched a device, and this test is where that gets noticed.
    func testTheCatalogueCarriesTheTwoMeasuredPreparationTimes() {
        XCTAssertEqual(ModelInfo.forIdentifier(turbo632)?.firstPreparationSeconds, 236)
        XCTAssertEqual(ModelInfo.forIdentifier("openai_whisper-medium")?.firstPreparationSeconds, 32)
    }

    /// A measurement is a thing somebody watched happen. Every other entry has to hold
    /// `nil`, including the superseded `_954MB` Turbo, whose every compile was cut
    /// short by the old flat guard before anyone saw one finish.
    func testNoModelClaimsAPreparationTimeNobodyMeasured() {
        let measured: Set<String> = [turbo632, "openai_whisper-medium"]
        for model in ModelInfo.allIncludingDeprecated where !measured.contains(model.identifier) {
            XCTAssertNil(
                model.firstPreparationSeconds,
                "\(model.identifier) declares a first preparation time that no reading supports"
            )
        }
        XCTAssertNil(ModelInfo.forIdentifier(turbo954)?.firstPreparationSeconds)
    }

    /// The budget and the expectation are two different kinds of number (see the field
    /// comment), and this is the relationship that has to hold between them wherever
    /// both exist: a model may not be expected to take longer than it is allowed to.
    func testNoMeasuredPreparationOutlivesItsOwnBudget() {
        for model in ModelInfo.allIncludingDeprecated {
            guard let measured = model.firstPreparationSeconds else { continue }
            XCTAssertGreaterThan(
                model.prewarmTimeoutSeconds,
                measured,
                "\(model.identifier) is expected to take \(measured)s but is only allowed \(model.prewarmTimeoutSeconds)s"
            )
        }
    }
}
