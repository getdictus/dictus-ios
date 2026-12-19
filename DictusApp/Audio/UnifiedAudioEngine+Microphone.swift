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

extension UnifiedAudioEngine {

    /// How long a start waits for the requested input, a Bluetooth link above all.
    private static let requestedInputWaitMilliseconds = 2000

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
    /// Not a failure when iOS refuses: the dictation records from the microphone iOS picked,
    /// which the log line names. A Bluetooth choice with no Bluetooth microphone connected
    /// goes back to the standby options, so music is not degraded for nothing.
    func requestInput(for microphone: AudioInputPreference) -> String? {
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
                try session.setCategory(.playAndRecord, options: Self.categoryOptions(bluetoothInput: false))
                usesBluetoothInput = false
            }
        } catch {
            logMicrophone("inputRequestFailed", "port=\(wanted?.portType.rawValue ?? "none") "
                + "error=\(DictationFailureMessage.diagnostic(for: error)) \(routeStateDescription())")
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
    func stopIfAnotherMicrophoneIsChosen() {
        guard isEngineRunning && !isRecording else { return }
        let session = AVAudioSession.sharedInstance()
        let microphone = AudioInputPreference.current()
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

    /// Let the requested input come up before the engine builds its node. Returns at once
    /// when nothing was requested (Automatic) or the route is already there.
    ///
    /// `setPreferredInput` can return before the route has changed, a Bluetooth link above
    /// all, and a route changing under a started engine stops it. Past the limit the start
    /// goes on with the route it has.
    func waitForRequestedInput() async {
        let session = AVAudioSession.sharedInstance()
        guard let requested = session.preferredInput?.portType else { return }
        func isReady() -> Bool { session.currentRoute.inputs.contains { $0.portType == requested } }
        guard !isReady() else { return }

        let started = Date()
        var waited = 0
        while !isReady() && waited < Self.requestedInputWaitMilliseconds && !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 20_000_000)
            waited = Int(Date().timeIntervalSince(started) * 1000)
        }
        logMicrophone("requestedInputWait", "waitedMs=\(waited) ready=\(isReady()) \(routeStateDescription())")
    }

    /// The dictation is over: give the Bluetooth microphone back, and music its quality.
    ///
    /// In front, the engine restarts on the standby session and stays warm. Behind another app
    /// iOS refuses to start an input (`kAUStartIO`, #430), so the engine cannot survive the
    /// change of route: the warm state is released instead. That costs nothing the next
    /// keyboard dictation would have kept, since it has to come to the foreground anyway.
    ///
    /// Called once nothing needs the engine (`releaseWarmStateIfImmediate`), not when the
    /// recording stops: until the text is delivered, the running engine is what keeps Dictus
    /// alive in the background.
    func leaveBluetoothInput(after event: String) {
        guard usesBluetoothInput else { return }
        // A dictation that failed on a silent engine is over but was never collected.
        if isRecording { _ = collectSamples() }

        guard UIApplication.shared.applicationState == .active else {
            releaseBluetoothSession(after: event)
            return
        }
        do {
            try configureAudioSession(for: .afterDictation)
            try warmUp()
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
