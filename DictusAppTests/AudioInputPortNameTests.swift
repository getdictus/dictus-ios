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
            clearPreference: { steps.append("clear") },
            restoreStandby: { steps.append("standby") },
            hasSafeInput: { true }
        )
        XCTAssertEqual(steps, ["clear", "standby"])
    }

    func testUnsafeFallbackFailsBeforeRecording() {
        XCTAssertThrowsError(try MicrophoneWait.timedOut.prepareForRecording(
            clearPreference: {}, restoreStandby: {}, hasSafeInput: { false }))
        XCTAssertThrowsError(try MicrophoneWait.timedOut.prepareForRecording(
            clearPreference: {}, restoreStandby: { throw CancellationError() }, hasSafeInput: { true }))
        XCTAssertNoThrow(try MicrophoneWait.ready.prepareForRecording(
            clearPreference: { XCTFail() }, restoreStandby: { XCTFail() }, hasSafeInput: { false }))
    }

    func testVoiceNotesKeepEngineButReturnForegroundBluetoothAfterHandoff() {
        for immediate in [false, true] {
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: true), .restoreStandby)
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false), .keep)
        }
        XCTAssertEqual(WarmEngineAction.afterDictation(
            immediate: true, voiceNotesRunning: false, foreground: true), .release)
    }
}
