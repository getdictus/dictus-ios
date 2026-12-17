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
            AudioInputPreference.bluetoothInputs,
            [AVAudioSession.Port.bluetoothHFP.rawValue, AVAudioSession.Port.bluetoothLE.rawValue]
        )
    }

    func testMusicOverBluetoothCountsAsABluetoothDevice() {
        let route = AudioRouteSnapshot(
            inputs: [AVAudioSession.Port.builtInMic.rawValue],
            outputs: [AVAudioSession.Port.bluetoothA2DP.rawValue],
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
}
