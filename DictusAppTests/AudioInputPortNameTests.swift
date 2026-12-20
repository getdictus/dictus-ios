// DictusAppTests/AudioInputPortNameTests.swift
// The port names DictusCore spells by hand are the ones AVAudioSession uses (#1287).
import AVFoundation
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

    func testHFPArrivingAfterDeadlineCannotWinTheStart() throws {
        XCTAssertNil(MicrophoneWait.result(elapsedMS: 1999, ready: false))
        XCTAssertEqual(MicrophoneWait.result(elapsedMS: 1999, ready: true), .ready)
        let late = try XCTUnwrap(MicrophoneWait.result(elapsedMS: 2001, ready: true))
        XCTAssertEqual(late, .timedOut)
        var steps: [String] = []
        try late.prepareForRecording(
            microphone: .bluetooth, inputs: { [] },
            clearPreference: { steps.append("clear") },
            restoreStandby: { steps.append("standby") },
            hasSafeInput: { true }
        )
        XCTAssertEqual(steps, ["clear", "standby"])
    }

    func testUnsafeFallbackFailsBeforeRecording() {
        XCTAssertThrowsError(try MicrophoneWait.timedOut.prepareForRecording(
            microphone: .bluetooth, inputs: { [] },
            clearPreference: {}, restoreStandby: {}, hasSafeInput: { false }))
        XCTAssertThrowsError(try MicrophoneWait.timedOut.prepareForRecording(
            microphone: .bluetooth, inputs: { [] },
            clearPreference: {}, restoreStandby: { throw CancellationError() }, hasSafeInput: { true }))
        XCTAssertNoThrow(try MicrophoneWait.ready.prepareForRecording(
            microphone: .bluetooth, inputs: { [] },
            clearPreference: { XCTFail() }, restoreStandby: { XCTFail() }, hasSafeInput: { false }))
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

    func testIPhoneNeverFallsBackToAnAccessoryAfterTimeoutOrRejectedPreference() {
        for accessory in [AVAudioSession.Port.carAudio, .headsetMic] {
            // With a rejected preference there is no preferred input to wait for.
            for result in [MicrophoneWait.timedOut, .ready] {
                XCTAssertThrowsError(try result.prepareForRecording(
                    microphone: .iPhone, inputs: { [accessory] },
                    clearPreference: {}, restoreStandby: { XCTFail() }, hasSafeInput: { true }))
            }
            XCTAssertNoThrow(try MicrophoneWait.timedOut.prepareForRecording(
                microphone: .bluetooth, inputs: { [accessory] },
                clearPreference: {}, restoreStandby: {}, hasSafeInput: { true }))
        }
        XCTAssertNoThrow(try MicrophoneWait.ready.prepareForRecording(
            microphone: .iPhone, inputs: { [.builtInMic] },
            clearPreference: { XCTFail() }, restoreStandby: { XCTFail() }, hasSafeInput: { false }))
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
