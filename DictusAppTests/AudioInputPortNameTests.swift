// DictusAppTests/AudioInputPortNameTests.swift
// The port names DictusCore spells by hand are the ones AVAudioSession uses (#1287).
import AVFoundation
import Combine
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: `AVAudioSession.Port` does not exist on macOS, where DictusCore's
/// tests run. A wrong string there would make the microphone setting do nothing, silently.
final class AudioInputPortNameTests: XCTestCase {

    func testPortNamesMatchAVAudioSession() {
        XCTAssertEqual(AudioInputPreference.builtInMicrophone, AVAudioSession.Port.builtInMic.rawValue)
        XCTAssertEqual(
            AudioInputPreference.bluetoothMicrophone,
            AVAudioSession.Port.bluetoothHFP.rawValue
        )
    }

    func testWarmBluetoothSelectionProbesEvenWithOnlyThePhoneSpeaker() {
        let route = AudioRouteSnapshot(
            inputs: [AVAudioSession.Port.builtInMic.rawValue],
            outputs: [AVAudioSession.Port.builtInSpeaker.rawValue],
            availableInputs: [AVAudioSession.Port.builtInMic.rawValue],
            preferredInput: nil
        )
        XCTAssertTrue(AudioInputPreference.bluetooth.needsSessionChange(route: route, usesBluetoothInput: false))
    }

    /// #85: without the Bluetooth choice, HFP stays off and music keeps its quality.
    @MainActor
    func testStandbyOptionsNeverAllowHFP() {
        XCTAssertEqual(
            UnifiedAudioEngine.categoryOptions(bluetoothInput: false),
            [.allowBluetoothA2DP, .defaultToSpeaker, .duckOthers]
        )
        XCTAssertTrue(UnifiedAudioEngine.categoryOptions(bluetoothInput: true).contains(.allowBluetoothHFP))
    }

    @MainActor
    func testHFPArrivingAfterDeadlineWaitsForStandbyToSettle() async throws {
        XCTAssertNil(MicrophoneWait.result(elapsedMS: 1999, ready: false))
        XCTAssertEqual(MicrophoneWait.result(elapsedMS: 1999, ready: true), .ready)
        let late = try XCTUnwrap(MicrophoneWait.result(elapsedMS: 2001, ready: true))
        XCTAssertEqual(late, .timedOut)
        var routes: [[AVAudioSession.Port]] = [[.bluetoothHFP], [], [.builtInMic]]
        var reset = false
        let ready = try await late.prepareForRecording(
            microphone: .bluetooth,
            inputs: {
                XCTAssertTrue(reset)
                return routes.removeFirst()
            },
            resetInput: { reset = true }, ownsSession: { true },
            deactivate: { XCTFail("The standby route recovered") })
        XCTAssertTrue(ready)
        XCTAssertTrue(routes.isEmpty)
    }

    @MainActor
    func testFailedStandbyDeactivatesEvenAfterClearingHFPWithDefaultTimeout() async {
        XCTAssertEqual(WarmEngineTimeoutOption.defaultOption, .tenMinutes)
        for ports: [AVAudioSession.Port] in [[], [.bluetoothHFP]] {
            var usesHFP = true
            var releases = 0
            do {
                _ = try await MicrophoneWait.timedOut.prepareForRecording(
                    microphone: .bluetooth, inputs: { ports },
                    resetInput: { usesHFP = false }, ownsSession: { true },
                    deactivate: {
                        XCTAssertFalse(usesHFP)
                        releases += 1
                    })
                XCTFail("An empty or HFP route cannot start the fallback")
            } catch {
                XCTAssertEqual(releases, 1)
            }
        }
    }

    @MainActor
    func testStandbyResetErrorDeactivatesButSupersededWaitLeavesNewSessionAlone() async throws {
        var releases = 0
        do {
            _ = try await MicrophoneWait.timedOut.prepareForRecording(
                microphone: .bluetooth, inputs: { [] }, resetInput: { throw AudioEngineError.permissionDenied },
                ownsSession: { true }, deactivate: { releases += 1 })
            XCTFail("A refused reset must fail the start")
        } catch { XCTAssertEqual(releases, 1) }

        var owns = true
        let ready = try await MicrophoneWait.timedOut.prepareForRecording(
            microphone: .bluetooth, inputs: { owns = false; return [] }, resetInput: {},
            ownsSession: { owns }, deactivate: { XCTFail("A newer start owns the session") })
        XCTAssertFalse(ready)
    }

    @MainActor
    func testDeniedColdBluetoothStartClearsHoldBeforeFailureIsPublished() {
        let coordinator = DictationCoordinator.shared
        defer {
            coordinator.resetStatus()
            DictationErrorChannel.clear()
        }
        // A Bluetooth cold start holds host return before asking for permission.
        coordinator.preparingMicrophoneFor = coordinator.dictationGeneration
        coordinator.isRecoveringAudioSession = true
        var heldAtFailure: Bool?
        let observation = coordinator.$status.dropFirst().sink { status in
            if status == .failed { heldAtFailure = coordinator.isRecoveringAudioSession }
        }
        coordinator.handleError(DictationFailureMessage.microphonePermissionDenied)
        observation.cancel()
        XCTAssertEqual(heldAtFailure, false)
        XCTAssertNil(coordinator.preparingMicrophoneFor)
        XCTAssertEqual(ForegroundAudioRecoveryPolicy.returnAtCeiling(
            sessionNeedsRecovery: coordinator.isRecoveringAudioSession), .openNow)
    }

    func testVoiceNotesKeepEngineButReturnForegroundBluetoothAfterHandoff() {
        for immediate in [false, true] {
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: true), .restoreStandby(forVoiceNote: true))
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false), .keep)
        }
        XCTAssertEqual(WarmEngineAction.afterDictation(
            immediate: true, voiceNotesRunning: false, foreground: true), .release)
    }

    func testBackgroundVoiceNoteKeepsOrdinaryStandbyButReleasesHFPAfterHandoffOrCancel() {
        for immediate in [false, true] {
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false, usesBluetoothInput: true), .release)
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false, usesBluetoothInput: false), .keep)
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false,
                usesBluetoothInput: true, preparingMicrophone: true), .keep)
        }
    }

    func testImmediateRestartsTheReplacementForAVoiceNoteUntilTheQueueDrains() {
        let action = WarmEngineAction.afterDictation(
            immediate: true, voiceNotesRunning: true, foreground: true, usesBluetoothInput: true)
        guard case .restoreStandby(let forVoiceNote) = action else { return XCTFail("Expected HFP teardown") }
        XCTAssertTrue(WarmEngineTimeoutOption.immediately.shouldWarmUp(forVoiceNote: forVoiceNote))
        XCTAssertEqual(WarmEngineAction.afterDictation(
            immediate: true, voiceNotesRunning: false, foreground: true), .release)
    }

    @MainActor
    func testIPhoneNeverFallsBackToAnAccessoryAfterTimeoutOrRejectedPreference() async throws {
        for accessory in [AVAudioSession.Port.carAudio, .headsetMic] {
            for result in [MicrophoneWait.timedOut, .ready] {
                do {
                    _ = try await result.prepareForRecording(
                        microphone: .iPhone, inputs: { [accessory] }, resetInput: {},
                        ownsSession: { true }, deactivate: { XCTFail() })
                    XCTFail("The accessory cannot satisfy iPhone mode")
                } catch is AudioEngineError {}
            }
            let fallback = try await MicrophoneWait.timedOut.prepareForRecording(
                microphone: .bluetooth, inputs: { [accessory] }, resetInput: {},
                ownsSession: { true }, deactivate: { XCTFail() })
            XCTAssertTrue(fallback)
        }
        let ready = try await MicrophoneWait.ready.prepareForRecording(
            microphone: .iPhone, inputs: { [.builtInMic] }, resetInput: { XCTFail() },
            ownsSession: { true }, deactivate: { XCTFail() })
        XCTAssertTrue(ready)
    }

    func testVoiceNoteCompletionDuringMicrophonePreparationKeepsSession() {
        for immediate in [false, true] {
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: true,
                preparingMicrophone: true), .keep)
        }
    }

    @MainActor
    func testSilentBluetoothFailureAllowsImmediateRelease() {
        let engine = UnifiedAudioEngine()
        engine.usesBluetoothInput = true
        engine.isRecording = true
        XCTAssertEqual(engine.currentSampleCount, 0)
        engine.stopFailedCapture()
        XCTAssertFalse(engine.isRecording)
        XCTAssertEqual(WarmEngineAction.afterDictation(
            immediate: true, voiceNotesRunning: false, foreground: true), .release)
        XCTAssertTrue(IdleReleasePolicy.canRelease(isWarm: true, isRecording: engine.isRecording))
    }
}
