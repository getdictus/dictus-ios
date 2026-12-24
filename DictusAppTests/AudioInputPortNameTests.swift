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
        XCTAssertEqual(MicrophoneInUse.carPlay, AVAudioSession.Port.carAudio.rawValue)
    }

    /// #1327: only the explicit Bluetooth choice may open HFP, whatever is connected.
    @MainActor
    func testOnlyTheBluetoothChoiceOpensABluetoothMicrophone() {
        let engine = UnifiedAudioEngine()
        func opens(_ microphone: AudioInputPreference, appIsActive: Bool) -> Bool {
            engine.wantsBluetoothInput(for: .dictation, microphone: microphone, appIsActive: appIsActive)
        }
        XCTAssertFalse(opens(.automatic, appIsActive: true))
        XCTAssertFalse(opens(.iPhone, appIsActive: true))
        XCTAssertTrue(opens(.bluetooth, appIsActive: true))
        // From the background the session stays as it is, whatever the choice.
        XCTAssertFalse(opens(.bluetooth, appIsActive: false))
        engine.usesBluetoothInput = true
        XCTAssertTrue(opens(.automatic, appIsActive: false))
        XCTAssertFalse(opens(.automatic, appIsActive: true))
    }

    /// #1327: a headset can leave and the engine deliver nothing after it. The caption must
    /// change on the route alone, without waiting for samples to redraw the screen.
    @MainActor
    func testTheCaptionFollowsARouteChangeWithoutSamples() {
        let coordinator = DictationCoordinator.shared
        let engine = coordinator.audioEngine
        defer { engine.microphoneInUse = nil }
        engine.microphoneInUse = "AirPods Pro"
        XCTAssertEqual(coordinator.microphoneInUse, "AirPods Pro")
        var redraws = 0
        let observation = coordinator.objectWillChange.sink { redraws += 1 }
        engine.microphoneInUse = nil
        observation.cancel()
        XCTAssertNil(coordinator.microphoneInUse)
        XCTAssertEqual(redraws, 1)
    }

    /// #1327: a headset's name is often its owner's. It must not stay in the App Group.
    /// Every teardown ends a recording by clearing `isRecording`, checked alone here: the
    /// teardowns that stop a real engine can hang the simulator's audio.
    @MainActor
    func testTheMicrophoneNameLeavesTheAppGroupWithTheRecording() {
        let endings: [(UnifiedAudioEngine) -> Void] = [{ _ = $0.collectSamples() }, { $0.isRecording = false }]
        for end in endings {
            let engine = UnifiedAudioEngine()
            defer { engine.cancelIdleRelease() }
            engine.isRecording = true
            engine.microphoneInUse = "AirPods Pro"
            XCTAssertEqual(MicrophoneInUse.current(in: AppGroup.defaults), "AirPods Pro")
            end(engine)
            XCTAssertNil(MicrophoneInUse.current(in: AppGroup.defaults))
            MicrophoneInUse.publish(nil, in: AppGroup.defaults)
        }
    }

    /// #1327: iOS can kill the app while it records, and the keyboard may have written `idle`
    /// since. The next launch must still remove the name the dead process left.
    @MainActor
    func testLaunchRemovesTheMicrophoneNameOfAKilledRecording() {
        let defaults = AppGroup.defaults
        let coordinator = DictationCoordinator.shared
        let storedStatus = defaults.string(forKey: SharedKeys.dictationStatus)
        defer {
            defaults.set(storedStatus, forKey: SharedKeys.dictationStatus)
            MicrophoneInUse.publish(nil, in: defaults)
        }
        for status: DictationStatus in [.idle, .recording] {
            defaults.set(status.rawValue, forKey: SharedKeys.dictationStatus)
            MicrophoneInUse.publish("AirPods Pro", in: defaults)
            coordinator.reconcileOrphanedDictationState()
            XCTAssertNil(MicrophoneInUse.current(in: defaults), "stored status: \(status.rawValue)")
        }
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

    func testBackgroundVoiceNoteKeepsItsEngineUntilTheQueueDrains() {
        for immediate in [false, true] {
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false, usesBluetoothInput: true),
                .restoreStandby(forVoiceNote: true))
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: false, foreground: false, usesBluetoothInput: true), .release)
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false, usesBluetoothInput: false), .keep)
            XCTAssertEqual(WarmEngineAction.afterDictation(
                immediate: immediate, voiceNotesRunning: true, foreground: false,
                usesBluetoothInput: true, preparingMicrophone: true), .keep)
        }
    }

    @MainActor
    func testVoiceNoteRouteChangeCannotRearmIdleReleaseUntilStandbyReturns() {
        let engine = UnifiedAudioEngine()
        defer { engine.cancelIdleRelease() }
        engine.usesBluetoothInput = true
        engine.scheduleIdleRelease(context: "afterDictation")
        var requested: AVAudioSession.Port?
        engine.keepEngineForVoiceNotes(
            inputs: [.bluetoothHFP, .builtInMic], currentInputs: { [.builtInMic] },
            request: { requested = $0 })
        XCTAssertEqual(requested, .builtInMic)
        XCTAssertNil(engine.lastIdleStartTime)
        engine.scheduleIdleRelease(context: "warmUp")
        XCTAssertNil(engine.lastIdleStartTime)
        engine.usesBluetoothInput = false
        engine.scheduleIdleRelease(context: "standby")
        XCTAssertNotNil(engine.lastIdleStartTime)
    }

    @MainActor
    func testRejectedVoiceNoteInputReleasesBluetoothImmediately() {
        let engine = UnifiedAudioEngine()
        engine.usesBluetoothInput = true
        engine.keepEngineForVoiceNotes(inputs: [.builtInMic], currentInputs: {
            XCTFail("A rejected request must not wait for a route")
            return []
        }, request: { _ in throw AudioEngineError.permissionDenied })
        XCTAssertFalse(engine.usesBluetoothInput)
        XCTAssertFalse(engine.keepingVoiceNoteEngine)
        XCTAssertNil(engine.voiceNoteRouteCheck)
    }

    @MainActor
    func testVoiceNoteReleasesBluetoothWhenRouteStaysOnHFP() async throws {
        let engine = UnifiedAudioEngine()
        engine.usesBluetoothInput = true
        engine.keepEngineForVoiceNotes(inputs: [.builtInMic], currentInputs: { [.bluetoothHFP] }, request: { _ in })
        let check = try XCTUnwrap(engine.voiceNoteRouteCheck)
        await check.value
        XCTAssertFalse(engine.usesBluetoothInput)
        XCTAssertFalse(engine.keepingVoiceNoteEngine)
    }

    @MainActor
    func testVoiceNoteKeepsEngineWhenStandbyArrivesWithinDeadline() async throws {
        let engine = UnifiedAudioEngine()
        engine.usesBluetoothInput = true
        var routes: [[AVAudioSession.Port]] = [[.bluetoothHFP], [], [.builtInMic]]
        engine.keepEngineForVoiceNotes(inputs: [.builtInMic], currentInputs: {
            routes.isEmpty ? [] : routes.removeFirst()
        }, request: { _ in })
        let check = try XCTUnwrap(engine.voiceNoteRouteCheck)
        await check.value
        XCTAssertTrue(routes.isEmpty)
        XCTAssertTrue(engine.keepingVoiceNoteEngine)
        XCTAssertNil(engine.lastIdleStartTime)
    }

    @MainActor
    func testOldVoiceNoteCheckCannotReleaseANewerBluetoothSession() async throws {
        let engine = UnifiedAudioEngine()
        engine.usesBluetoothInput = true
        engine.keepEngineForVoiceNotes(inputs: [.builtInMic], currentInputs: { [.bluetoothHFP] }, request: { _ in })
        let check = try XCTUnwrap(engine.voiceNoteRouteCheck)
        engine.stopIfAnotherMicrophoneIsChosen(.bluetooth)
        await check.value
        XCTAssertTrue(check.isCancelled)
        XCTAssertTrue(engine.usesBluetoothInput)
    }

    @MainActor
    func testDroppedParkedStartReleasesOnceAcrossBothLifecycleExits() {
        let coordinator = DictationCoordinator.shared
        for storedStatus: DictationStatus? in [.idle, nil] {
            coordinator.pendingColdStartDictation = coordinator.dictationGeneration
            coordinator.preparingMicrophoneFor = coordinator.dictationGeneration
            coordinator.isRecoveringAudioSession = true
            var releases = 0
            let result = coordinator.takeParkedStart(storedStatus: storedStatus) { releases += 1 }
            XCTAssertEqual(result, .dropped)
            XCTAssertNil(coordinator.pendingColdStartDictation)
            XCTAssertNil(coordinator.preparingMicrophoneFor)
            XCTAssertFalse(coordinator.isRecoveringAudioSession)
            let secondExit = coordinator.takeParkedStart(storedStatus: .requested) { releases += 1 }
            XCTAssertEqual(secondExit, .none)
            XCTAssertEqual(releases, 1)
        }
    }

    @MainActor
    func testDroppedParkedStartCannotClearNewMicrophoneOwner() {
        let coordinator = DictationCoordinator.shared
        defer { coordinator.endMicrophonePreparation() }
        coordinator.pendingColdStartDictation = coordinator.dictationGeneration - 1
        coordinator.preparingMicrophoneFor = coordinator.dictationGeneration
        coordinator.isRecoveringAudioSession = true
        let result = coordinator.takeParkedStart(storedStatus: .idle) { XCTFail("New owner") }
        XCTAssertEqual(result, .none)
        XCTAssertNil(coordinator.pendingColdStartDictation)
        XCTAssertEqual(coordinator.preparingMicrophoneFor, coordinator.dictationGeneration)
        XCTAssertTrue(coordinator.isRecoveringAudioSession)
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
                var releases = 0
                do {
                    _ = try await result.prepareForRecording(
                        microphone: .iPhone, inputs: { [accessory] }, resetInput: {},
                        ownsSession: { true }, deactivate: { releases += 1 })
                    XCTFail("The accessory cannot satisfy iPhone mode")
                } catch is AudioEngineError {}
                XCTAssertEqual(releases, 1)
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

    @MainActor
    func testCancellingAfterStandbyOnlyDeactivatesTheOwningStart() async throws {
        for superseded in [false, true] {
            var owner = 1
            var reset = false
            var releases = 0
            let start = Task { @MainActor in
                try await MicrophoneWait.timedOut.prepareForRecording(
                    microphone: .bluetooth, inputs: { [] }, resetInput: { reset = true },
                    ownsSession: { owner == 1 }, deactivate: { releases += 1 })
            }
            while !reset { await Task.yield() }
            if superseded { owner = 2 }
            start.cancel()
            let ready = try await start.value
            XCTAssertFalse(ready)
            XCTAssertEqual(releases, superseded ? 0 : 1)
        }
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
