// DictusApp/Audio/UnifiedAudioEngine+Microphone.swift
// The microphone setting's half of the audio session (#1287): which options and input a
// dictation gets, and the way back to the standby session after it.
//
// WHY a file of its own: UnifiedAudioEngine.swift sits at the file_length budget of #146.
// The rules are in DictusCore (`AudioInputPreference`), where they are tested.
import AVFoundation
import UIKit
import DictusCore

/// Why the session is being configured. Raw values go into `audioSessionConfigured`.
enum AudioSessionPurpose: String {
    /// Launch, warm-up, resume. Never opens a Bluetooth microphone, never closes one in use.
    case standby
    /// A dictation is starting.
    case dictation
    /// The dictation is over.
    case afterDictation
}

enum MicrophoneWait {
    case ready, timedOut, cancelled

    // A delayed poll can see a newly connected headset after the deadline.
    static func result(elapsedMS: Int, ready: Bool) -> Self? {
        if elapsedMS >= 2000 { return .timedOut }
        return ready ? .ready : nil
    }

    static func requireSelectedInput(_ microphone: AudioInputPreference, inputs: [AVAudioSession.Port]) throws {
        if microphone == .iPhone && !inputs.contains(.builtInMic) {
            throw AudioEngineError.audioHardwareUnavailable(reason: "built-in microphone not routed")
        }
    }

    func prepareForRecording(
        microphone: AudioInputPreference,
        inputs: () -> [AVAudioSession.Port],
        clearPreference: () throws -> Void,
        restoreStandby: () throws -> Void,
        hasSafeInput: () -> Bool
    ) throws {
        if microphone == .iPhone {
            // A rejected request can leave preferredInput nil, so even "ready" needs a route check.
            if self == .timedOut { try clearPreference() }
            try Self.requireSelectedInput(microphone, inputs: inputs())
            return
        }
        guard self == .timedOut else { return }
        try clearPreference()
        try restoreStandby()
        guard hasSafeInput() else {
            throw AudioEngineError.audioHardwareUnavailable(reason: "unstable input after microphone timeout")
        }
    }
}

extension UnifiedAudioEngine {

    static func categoryOptions(bluetoothInput: Bool) -> AVAudioSession.CategoryOptions {
        var options: AVAudioSession.CategoryOptions = [.allowBluetoothA2DP, .defaultToSpeaker, .duckOthers]
        guard bluetoothInput else { return options }
        // The iOS 26 SDK's name for `.allowBluetooth`: same value, available on iOS 17 too.
        options.insert(.allowBluetoothHFP)
        if #available(iOS 26.0, *) {
            // Full-bandwidth recording on the AirPods that have it; iOS falls back to HFP.
            options.insert(.bluetoothHighQualityRecording)
        }
        return options
    }

    /// Whether the session being configured should offer Bluetooth microphones.
    ///
    /// Only a dictation starting with the app in front turns them on: from the background iOS
    /// refuses `setCategory` with `'!int'` (#925). A recording keeps the session it started on.
    func wantsBluetoothInput(for purpose: AudioSessionPurpose, microphone: AudioInputPreference) -> Bool {
        switch purpose {
        case .standby:
            return usesBluetoothInput
        case .dictation:
            guard !isRecording, UIApplication.shared.applicationState == .active else { return usesBluetoothInput }
            return microphone == .bluetooth
        case .afterDictation:
            return false
        }
    }

    /// Ask the active session for the chosen microphone, and return the port asked for.
    ///
    /// A Bluetooth choice with no Bluetooth microphone connected
    /// goes back to the standby options, so music is not degraded for nothing.
    func requestInput(for microphone: AudioInputPreference) throws -> String? {
        let session = AVAudioSession.sharedInstance()
        guard !isRecording else { return session.preferredInput?.portType.rawValue }

        var wanted: AVAudioSessionPortDescription?
        // Outside a Bluetooth session a Bluetooth choice asks for nothing, like Automatic.
        if microphone == .iPhone || (microphone == .bluetooth && usesBluetoothInput) {
            let available = session.availableInputs ?? []
            let port = microphone.requestedPort(among: available.map(\.portType.rawValue))
            wanted = available.first { $0.portType.rawValue == port }
        }
        do {
            if wanted?.uid != session.preferredInput?.uid { try session.setPreferredInput(wanted) }
            if usesBluetoothInput && wanted == nil {
                try restoreStandbyCategory()
            }
        } catch {
            logMicrophone("inputRequestFailed", "port=\(wanted?.portType.rawValue ?? "none") "
                + "error=\(DictationFailureMessage.diagnostic(for: error)) \(routeStateDescription())")
            if usesBluetoothInput || microphone == .iPhone { throw error }
        }
        return wanted?.portType.rawValue
    }

    /// Before a dictation starts on a warm engine: stop the engine if it would record from
    /// another microphone than the chosen one, so the start takes the cold path and
    /// configures the session first.
    ///
    /// In the background the warm state is released, because only the foreground may change
    /// the session: the keyboard gets no answer, opens Dictus, and the URL start finds the
    /// engine dead, which is what sends the user back to their app (#567).
    func stopIfAnotherMicrophoneIsChosen(_ microphone: AudioInputPreference) {
        guard isEngineRunning && !isRecording else { return }
        let session = AVAudioSession.sharedInstance()
        // Automatic with nothing to undo: today's start, not one more question to iOS.
        guard microphone != .automatic || usesBluetoothInput || session.preferredInput != nil else { return }
        let route = AudioRouteSnapshot(
            inputs: session.currentRoute.inputs.map(\.portType.rawValue),
            outputs: session.currentRoute.outputs.map(\.portType.rawValue),
            availableInputs: (session.availableInputs ?? []).map(\.portType.rawValue),
            preferredInput: session.preferredInput?.portType.rawValue
        )
        guard microphone.needsSessionChange(route: route, usesBluetoothInput: usesBluetoothInput) else { return }

        logMicrophone("engineStoppedForMicrophone", "microphone=\(microphone.rawValue) "
            + "outputs=\(route.outputs.joined(separator: ",")) \(routeStateDescription())")
        if UIApplication.shared.applicationState == .background {
            releaseWarmState(reason: "microphoneChange")
        } else {
            cancelIdleRelease()
            replaceEngine()
        }
    }

    /// Match the wait below by UID, including when switching from CarPlay to the phone.
    var preferredInputPending: Bool {
        let session = AVAudioSession.sharedInstance()
        guard let requested = session.preferredInput else { return false }
        return !session.currentRoute.inputs.contains { $0.uid == requested.uid }
    }

    /// Never change the session while suspended. The coordinator checks ownership on return.
    func waitForRequestedInput() async -> MicrophoneWait {
        let session = AVAudioSession.sharedInstance()
        guard let requested = session.preferredInput else { return .ready }
        let started = ProcessInfo.processInfo.systemUptime
        while !Task.isCancelled {
            let ready = session.currentRoute.inputs.contains { $0.uid == requested.uid }
            let elapsed = Int((ProcessInfo.processInfo.systemUptime - started) * 1000)
            if let result = MicrophoneWait.result(elapsedMS: elapsed, ready: ready) {
                logMicrophone("requestedInputWait", "waitedMs=\(elapsed) ready=\(result == .ready) \(routeStateDescription())")
                return result
            }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return .cancelled
    }

    private func restoreStandbyCategory() throws {
        guard usesBluetoothInput else { return }
        let state = UIApplication.shared.applicationState
        guard state == .active else {
            throw ColdStartOutsideForegroundError(appState: state.sceneMarker.rawValue)
        }
        try AVAudioSession.sharedInstance().setCategory(.playAndRecord, options: Self.categoryOptions(bluetoothInput: false))
        usesBluetoothInput = false
    }

    func prepareInputAfterWait(_ result: MicrophoneWait, microphone: AudioInputPreference) throws {
        let session = AVAudioSession.sharedInstance()
        let bluetooth = usesBluetoothInput
        try result.prepareForRecording(
            microphone: microphone, inputs: { session.currentRoute.inputs.map(\.portType) },
            clearPreference: { try session.setPreferredInput(nil) },
            restoreStandby: restoreStandbyCategory,
            hasSafeInput: {
                let inputs = session.currentRoute.inputs
                return session.preferredInput == nil && !inputs.isEmpty
                    && (!bluetooth || !inputs.contains { $0.portType == .bluetoothHFP })
            }
        )
    }

    /// A zero-sample failure can still have the capture flag set after the restart.
    func stopFailedCapture() {
        if isRecording { _ = collectSamples() }
    }

    /// The dictation is over: give the Bluetooth microphone back, and music its quality.
    ///
    /// In front, the engine restarts on the standby session and stays warm. Behind another app
    /// iOS refuses to start an input (`kAUStartIO`, #430), so the engine cannot survive the
    /// change of route: the warm state is released instead. That costs nothing the next
    /// keyboard dictation would have kept, since it has to come to the foreground anyway.
    ///
    /// Called once the dictation and hand-off are over (`releaseWarmStateIfImmediate`), not when the
    /// recording stops: until the text is delivered, the running engine is what keeps Dictus
    /// alive in the background.
    func leaveBluetoothInput(after event: String, forVoiceNote: Bool) {
        guard usesBluetoothInput else { return }

        guard UIApplication.shared.applicationState == .active else {
            releaseBluetoothSession(after: event)
            return
        }
        do {
            try configureAudioSession(for: .afterDictation)
            try warmUp(forVoiceNote: forVoiceNote)
        } catch {
            logMicrophone("bluetoothReturnFailed", "error=\(DictationFailureMessage.diagnostic(for: error))")
            releaseBluetoothSession(after: event)
        }
    }

    private func releaseBluetoothSession(after event: String) {
        releaseWarmState(reason: "bluetoothInput-\(event)")
        // `releaseWarmState` does nothing when the session never came up. The next
        // configuration must still set the standby options.
        usesBluetoothInput = false
    }

    private func logMicrophone(_ action: String, _ details: String) {
        PersistentLog.log(.diagnosticProbe(
            component: "UnifiedAudioEngine", instanceID: "microphone", action: action, details: details
        ))
    }
}
