// DictusAppTests/SmartModeFailureCleanupTests.swift
// An in-app Smart Mode failure clears the hand-off keys the success path clears (#391).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the ending lives on `DictationCoordinator`, which is DictusApp's,
/// and what it must not leave behind is App Group state a keyboard reads.
///
/// Before #391 the failure path returned at `guard let text = outcome.text` and stepped
/// over the `removeObject` calls the success path makes, so a previous hand-off's mode
/// and policy survived exactly the case that cleanup was written for.
@MainActor
final class SmartModeFailureCleanupTests: XCTestCase {

    /// Named here rather than read from the app, so the test is an independent oracle
    /// for the list `clearHandOffKeys` holds.
    private let handOffKeys = [
        SharedKeys.lastTranscriptionPolicy,
        SharedKeys.lastTranscriptionEngineRaw,
        SharedKeys.lastTranscriptionDuration,
        SharedKeys.lastTranscriptionSmartMode,
        SharedKeys.lastTranscriptionSmartModeSkipped
    ]

    private let previousText = "a previous hand-off's text"

    override func tearDown() async throws {
        for key in handOffKeys {
            AppGroup.defaults.removeObject(forKey: key)
        }
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
        DictationCoordinator.shared.resetStatus()
        DictationErrorChannel.clear()
    }

    func testAnInAppSmartModeFailureLeavesNoHandOffKeyBehind() {
        let defaults = AppGroup.defaults
        let coordinator = DictationCoordinator.shared
        // What a hand-off no keyboard ever claimed leaves lying in the App Group.
        for key in handOffKeys {
            defaults.set(Data("stale".utf8), forKey: key)
        }
        defaults.set(previousText, forKey: SharedKeys.lastTranscription)

        coordinator.finishInApp(
            outcome: PolishOutcome(failure: SmartModeFailure(
                modeIdentifier: "translate.en",
                modeDisplayName: "\u{2192} EN",
                outcome: PolishMetrics.Outcome.rejectedGuardrail.rawValue,
                reason: "test"
            )),
            transcript: DictationTranscript(engine: "salut ça va", corrected: "salut ça va"),
            languagePolicy: TranscriptionLanguagePolicy(
                mode: .explicit(.french),
                keyboardLanguage: .french,
                engine: .parakeet,
                modelIdentifier: "parakeet-tdt-0.6b-v3"
            ),
            audioDuration: 3,
            session: coordinator.dictationGeneration
        )

        for key in handOffKeys {
            XCTAssertNil(defaults.object(forKey: key), "\(key) survived an in-app Smart Mode failure")
        }
        // The rest of the failure ending is unchanged: a failure the keyboard can show,
        // and no text written in place of the transformation.
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.failed.rawValue)
        XCTAssertNotNil(DictationErrorChannel.current)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.lastTranscription), previousText)
    }
}
