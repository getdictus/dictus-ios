import XCTest
@testable import DictusCore

/// #1327: Bluetooth microphone, music playing, keyboard dictations from the background.
final class WarmEngineActionTests: XCTestCase {
    private let hfpRoute = AudioRouteSnapshot(
        inputs: ["BluetoothHFP"], outputs: ["BluetoothHFP"],
        availableInputs: ["MicrophoneBuiltIn", "BluetoothHFP"], preferredInput: "BluetoothHFP")

    /// What the app holds between two keyboard dictations, as far as the start cares.
    private struct Engine {
        var running = true
        var usesBluetoothInput = true

        /// The dictation ended in the background; apply the action the coordinator gets.
        mutating func dictationEnded(immediate: Bool) -> WarmEngineAction {
            let action = WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: false,
                usesBluetoothInput: usesBluetoothInput)
            if action == .release { releaseSession() }
            return action
        }

        /// The Bluetooth hold ran out, or the session was released.
        mutating func releaseSession() {
            running = false
            usesBluetoothInput = false
        }

        /// The keyboard tapped with DictusApp in the background. From there iOS refuses a
        /// category change (#925) and a stopped input (#430), so only a running engine
        /// that needs no session change starts warm; anything else opens DictusApp.
        func keyboardStartIsWarm(route: AudioRouteSnapshot) -> Bool {
            running && !AudioInputPreference.bluetooth.needsSessionChange(
                route: route, usesBluetoothInput: usesBluetoothInput)
        }
    }

    func testBluetoothBurstStartsWarmInsideTheHoldAndColdAfterIt() {
        var engine = Engine()

        // First dictation of the burst is over: the HFP route is held, not released.
        XCTAssertEqual(engine.dictationEnded(immediate: false), .holdBluetooth)
        XCTAssertTrue(engine.keyboardStartIsWarm(route: hfpRoute), "a tap inside the hold must not cold start")

        // And again for the next one: every dictation of the burst re-arms the hold.
        XCTAssertEqual(engine.dictationEnded(immediate: false), .holdBluetooth)
        XCTAssertTrue(engine.keyboardStartIsWarm(route: hfpRoute))

        // The hold runs out: the session is released, the music comes back, and the next
        // tap pays one cold start to switch to HFP in the foreground again.
        engine.releaseSession()
        XCTAssertFalse(engine.keyboardStartIsWarm(route: hfpRoute))
    }

    /// What #1317 shipped, and the log of 2026-12-21 shows: released at the hand-off,
    /// so the next tap found `isEngineDead=true`. Still the behaviour under Immediately.
    func testImmediatelyStillReleasesAtTheHandOff() {
        var engine = Engine()
        XCTAssertEqual(engine.dictationEnded(immediate: true), .release)
        XCTAssertFalse(engine.keyboardStartIsWarm(route: hfpRoute))
    }

    func testHoldIsShortSoTheMusicComesBack() {
        XCTAssertGreaterThanOrEqual(WarmEngineAction.bluetoothHoldSeconds, 10)
        XCTAssertLessThanOrEqual(WarmEngineAction.bluetoothHoldSeconds, 30)
        // Shorter than every timeout the user can pick, Immediately aside.
        for option in WarmEngineTimeoutOption.allCases where option != .immediately {
            XCTAssertLessThan(WarmEngineAction.bluetoothHoldSeconds, option.interval ?? .infinity)
        }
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
