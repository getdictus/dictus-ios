import XCTest
@testable import DictusCore

/// #1327: Bluetooth microphone, music playing, keyboard dictations from the background.
final class WarmEngineActionTests: XCTestCase {

    /// What the app holds between two keyboard dictations, as far as the next start cares.
    private struct Engine {
        var running = true
        var onBluetooth = true

        mutating func dictationEnded(immediate: Bool) -> WarmEngineAction {
            let action = WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: false, usesBluetoothInput: onBluetooth)
            switch action {
            case .rewarmOnBuiltInMicrophone: onBluetooth = false
            case .release: (running, onBluetooth) = (false, false)
            case .keep, .restoreStandby: break
            }
            return action
        }

        func switchesOnTap(_ microphone: AudioInputPreference = .bluetooth) -> Bool {
            microphone.switchesWarmEngineInBackground(
                engineRunning: running, inBackground: true, isRecording: false, onBluetoothInput: onBluetooth)
        }
    }

    func testBluetoothDictationGoesBackToTheBuiltInMicrophoneAndStaysWarm() {
        var engine = Engine()
        XCTAssertEqual(engine.dictationEnded(immediate: false), .rewarmOnBuiltInMicrophone)
        XCTAssertTrue(engine.running, "the next tap must find a warm engine")
        XCTAssertFalse(engine.onBluetooth, "HFP must not hold the music in call quality")
    }

    func testBluetoothBurstSwitchesWarmEveryTime() {
        var engine = Engine()
        for _ in 1...3 {
            XCTAssertEqual(engine.dictationEnded(immediate: false), .rewarmOnBuiltInMicrophone)
            XCTAssertTrue(engine.switchesOnTap(), "a tap in a burst must not open DictusApp")
            engine.onBluetooth = true
        }
    }

    /// Under Immediately nothing stays warm, so the next tap opens DictusApp.
    func testImmediatelyStillReleasesAtTheHandOff() {
        var engine = Engine()
        XCTAssertEqual(engine.dictationEnded(immediate: true), .release)
        XCTAssertFalse(engine.switchesOnTap())
    }

    func testOnlyAWarmBackgroundEngineInBluetoothModeSwitches() {
        let warm = Engine(running: true, onBluetooth: false)
        XCTAssertFalse(warm.switchesOnTap(.iPhone))
        XCTAssertFalse(warm.switchesOnTap(.automatic))
        XCTAssertFalse(Engine(running: false, onBluetooth: false).switchesOnTap(), "a cold engine opens DictusApp")
        XCTAssertFalse(Engine(running: true, onBluetooth: true).switchesOnTap(), "already there: starts as it is")
        for (background, recording) in [(false, false), (true, true)] {
            XCTAssertFalse(AudioInputPreference.bluetooth.switchesWarmEngineInBackground(
                engineRunning: true, inBackground: background, isRecording: recording, onBluetoothInput: false))
        }
    }

    /// iOS refuses a ducking session's change from the background (#925).
    func testOnlyBluetoothModeMixesInsteadOfDucking() {
        XCTAssertEqual(AudioInputPreference.allCases.filter(\.mixesWithOtherAudio), [.bluetooth])
    }

    func testForegroundAndNonBluetoothEndingsAreUnchanged() {
        for immediate in [false, true] {
            // In front the category can change: back to the A2DP standby session.
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: true, usesBluetoothInput: true),
                immediate ? .release : .restoreStandby(forVoiceNote: false))
            // iPhone and Automatic never hold HFP.
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: false, usesBluetoothInput: false),
                immediate ? .release : .restoreStandby(forVoiceNote: false))
        }
    }

    func testVoiceNotesAndMicrophonePreparationKeepTheirRules() {
        for immediate in [false, true] {
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false, usesBluetoothInput: true),
                .restoreStandby(forVoiceNote: true))
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false), .keep)
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: false,
                usesBluetoothInput: true, preparingMicrophone: true), .keep)
        }
    }
}
