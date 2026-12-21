import XCTest
@testable import DictusCore

/// #1327: Bluetooth microphone, music playing, keyboard dictations from the background.
final class WarmEngineActionTests: XCTestCase {
    private let hfpRoute = AudioRouteSnapshot(
        inputs: ["BluetoothHFP"], outputs: ["BluetoothHFP"],
        availableInputs: ["MicrophoneBuiltIn", "BluetoothHFP"], preferredInput: "BluetoothHFP")

    /// What the app holds between two keyboard dictations, as far as the start cares, on a
    /// clock the test moves. The release timer follows `UnifiedAudioEngine`: each hold
    /// schedules a release at its deadline, and the release only acts if that hold is still
    /// the armed one. Old work items are deliberately kept, not cancelled, so the identity
    /// check is what a replaced hold has to get past.
    private struct Engine {
        var running = true
        var usesBluetoothInput = true
        var keepsEngineForVoiceNotes = false
        var now = Date(timeIntervalSinceReferenceDate: 0)
        /// As `UnifiedAudioEngine.armedBluetoothHold`.
        var armedHold: BluetoothHold?
        private var pending: [(fireAt: Date, hold: BluetoothHold)] = []

        /// The dictation ended in the background; apply the action the coordinator gets.
        mutating func dictationEnded(immediate: Bool) -> WarmEngineAction {
            let action = WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: false,
                usesBluetoothInput: usesBluetoothInput)
            switch action {
            case .release: releaseSession()
            case .holdBluetooth:
                let hold = BluetoothHold(armedAt: now)
                armedHold = hold
                pending.append((now.addingTimeInterval(hold.remaining(at: now)), hold))
            case .keep, .restoreStandby: break
            }
            return action
        }

        /// Move the clock; run every release work item that is due.
        mutating func advance(by seconds: TimeInterval) {
            now.addTimeInterval(seconds)
            let due = pending.filter { $0.fireAt <= now }
            pending.removeAll { $0.fireAt <= now }
            for item in due where item.hold == armedHold && item.hold.isDue(at: now) {
                releaseSession()
            }
        }

        /// A shared voice note starts in the background (#620).
        mutating func voiceNoteStarts() -> BluetoothHold.VoiceNoteJoin {
            let join = BluetoothHold.voiceNoteJoins(releaseArmed: running && !pending.isEmpty, hold: armedHold)
            if join == .leaveBluetoothForVoiceNote {
                // `cancelIdleRelease`, then `leaveBluetoothInput(forVoiceNote: true)`.
                pending.removeAll()
                armedHold = nil
                keepsEngineForVoiceNotes = true
            }
            return join
        }

        mutating func releaseSession() {
            running = false
            usesBluetoothInput = false
            armedHold = nil
        }

        /// The keyboard tapped with DictusApp in the background. From there iOS refuses a
        /// category change (#925) and a stopped input (#430), so only a running engine
        /// that needs no session change starts warm; anything else opens DictusApp.
        func keyboardStartIsWarm(route: AudioRouteSnapshot) -> Bool {
            running && !AudioInputPreference.bluetooth.needsSessionChange(
                route: route, usesBluetoothInput: usesBluetoothInput)
        }
    }

    private let hold = WarmEngineAction.bluetoothHoldSeconds

    func testBluetoothBurstStartsWarmInsideTheHoldAndColdAfterIt() {
        var engine = Engine()

        // First dictation of the burst is over: the HFP route is held, not released.
        XCTAssertEqual(engine.dictationEnded(immediate: false), .holdBluetooth)
        engine.advance(by: hold - 1)
        XCTAssertTrue(engine.keyboardStartIsWarm(route: hfpRoute), "a tap inside the hold must not cold start")

        // The next dictation ends: the hold starts again from there.
        XCTAssertEqual(engine.dictationEnded(immediate: false), .holdBluetooth)

        // The first hold's deadline passes and changes nothing.
        engine.advance(by: 2)
        XCTAssertTrue(engine.keyboardStartIsWarm(route: hfpRoute), "a replaced hold must not release")

        // Just before the refreshed deadline, still warm.
        engine.advance(by: hold - 2.5)
        XCTAssertTrue(engine.keyboardStartIsWarm(route: hfpRoute))

        // The refreshed deadline passes: released, the music comes back, and the next tap
        // pays one cold start to switch to HFP in the foreground again.
        engine.advance(by: 1)
        XCTAssertFalse(engine.running)
        XCTAssertFalse(engine.keyboardStartIsWarm(route: hfpRoute))
    }

    /// A voice note shared during the hold must not stretch it to the user's timeout:
    /// the queue keeps the engine, the HFP hold ends.
    func testVoiceNoteDuringTheHoldLeavesBluetoothInsteadOfExtendingIt() {
        var engine = Engine()
        XCTAssertEqual(engine.dictationEnded(immediate: false), .holdBluetooth)
        engine.advance(by: 5)

        XCTAssertEqual(engine.voiceNoteStarts(), .leaveBluetoothForVoiceNote)
        XCTAssertNil(engine.armedHold)
        XCTAssertTrue(engine.keepsEngineForVoiceNotes)

        // The hold's deadline passes; the queue still has its engine.
        engine.advance(by: hold)
        XCTAssertTrue(engine.running)
    }

    func testVoiceNoteJoinKeepsTheTimeoutRuleOutsideAHold() {
        let hold = BluetoothHold(armedAt: Date())
        XCTAssertEqual(BluetoothHold.voiceNoteJoins(releaseArmed: true, hold: nil), .extendTimeout)
        XCTAssertEqual(BluetoothHold.voiceNoteJoins(releaseArmed: false, hold: nil), .nothing)
        XCTAssertEqual(BluetoothHold.voiceNoteJoins(releaseArmed: false, hold: hold), .nothing)
        XCTAssertEqual(BluetoothHold.voiceNoteJoins(releaseArmed: true, hold: hold), .leaveBluetoothForVoiceNote)
    }

    /// An input iOS refused to mute must not stay open for the hold: release instead.
    func testHoldRequiresARunningMutedEngineNotKeptForVoiceNotes() {
        XCTAssertTrue(BluetoothHold.canHold(engineRunning: true, keepingVoiceNoteEngine: false, inputMuted: true))
        XCTAssertFalse(BluetoothHold.canHold(engineRunning: true, keepingVoiceNoteEngine: false, inputMuted: false))
        XCTAssertFalse(BluetoothHold.canHold(engineRunning: false, keepingVoiceNoteEngine: false, inputMuted: true))
        XCTAssertFalse(BluetoothHold.canHold(engineRunning: true, keepingVoiceNoteEngine: true, inputMuted: true))
    }

    /// The resume re-arms the release the interruption cut short, not one derived from the
    /// Bluetooth category, and never a hold under a voice note that started meanwhile.
    func testInterruptionResumeRearmsTheKindOfReleaseItFound() {
        let hold = BluetoothHold(armedAt: Date())
        for voiceNotes in [false, true] {
            XCTAssertEqual(BluetoothHold.onResume(interruptedHold: nil, voiceNotesRunning: voiceNotes), .timeout)
        }
        XCTAssertEqual(BluetoothHold.onResume(interruptedHold: hold, voiceNotesRunning: false), .hold)
        XCTAssertEqual(
            BluetoothHold.onResume(interruptedHold: hold, voiceNotesRunning: true), .leaveBluetoothForVoiceNote)
    }

    func testHoldDeadlineIsMeasuredFromWhenItWasArmed() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let hold = BluetoothHold(armedAt: start, seconds: 20)
        XCTAssertEqual(hold.remaining(at: start), 20)
        XCTAssertEqual(hold.remaining(at: start.addingTimeInterval(19.5)), 0.5)
        XCTAssertFalse(hold.isDue(at: start.addingTimeInterval(19.9)))
        XCTAssertTrue(hold.isDue(at: start.addingTimeInterval(20)))
        // An interruption resume re-arms from the original start: the time already spent counts.
        XCTAssertEqual(hold.remaining(at: start.addingTimeInterval(30)), 0)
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
