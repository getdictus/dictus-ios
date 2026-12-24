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
        if elapsedMS >= ForegroundAudioRecoveryPolicy.preferredInputWaitMilliseconds { return .timedOut }
        return ready ? .ready : nil
    }

    static func requireSelectedInput(_ microphone: AudioInputPreference, inputs: [AVAudioSession.Port]) throws {
        if microphone == .iPhone && !inputs.contains(.builtInMic) {
            throw AudioEngineError.audioHardwareUnavailable(reason: "built-in microphone not routed")
        }
    }

    /// A successful input request can precede the hardware route change.
    @MainActor
    static func waitForStandby(
        ownsSession: () -> Bool, inputs: () -> [AVAudioSession.Port]
    ) async -> Self {
        let budget = Double(ForegroundAudioRecoveryPolicy.standbyRouteWaitMilliseconds) / 1000
        let deadline = ProcessInfo.processInfo.systemUptime + budget
        while ownsSession() && !Task.isCancelled {
            guard ProcessInfo.processInfo.systemUptime < deadline else { return .timedOut }
            let ports = inputs()
            if !ports.isEmpty && !ports.contains(.bluetoothHFP) { return .ready }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return .cancelled
    }

    /// Only the start that still owns the session may deactivate it after a failed switch.
    @MainActor
    func prepareForRecording(
        microphone: AudioInputPreference,
        inputs: () -> [AVAudioSession.Port],
        resetInput: () throws -> Void,
        ownsSession: () -> Bool,
        deactivate: () -> Void
    ) async throws -> Bool {
        var prepared = false
        defer {
            // Cancellation ends the request, but only a replacement start takes ownership.
            if !prepared && ownsSession() { deactivate() }
        }
        guard ownsSession(), !Task.isCancelled, self != .cancelled else { return false }
        if self == .timedOut { try resetInput() }
        if microphone == .iPhone {
            try Self.requireSelectedInput(microphone, inputs: inputs())
        } else if self == .timedOut {
            switch await Self.waitForStandby(ownsSession: ownsSession, inputs: inputs) {
            case .ready: break
            case .cancelled: return false
            case .timedOut:
                throw AudioEngineError.audioHardwareUnavailable(reason: "unstable input after microphone timeout")
            }
        }
        prepared = true
        return true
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
    func wantsBluetoothInput(
        for purpose: AudioSessionPurpose, microphone: AudioInputPreference, appIsActive: Bool
    ) -> Bool {
        switch purpose {
        case .standby:
            return usesBluetoothInput
        case .dictation:
            guard !isRecording, appIsActive else { return usesBluetoothInput }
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
        guard !isRecording, !keepingVoiceNoteEngine else { return session.preferredInput?.portType.rawValue }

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
        let wasKeepingVoiceNoteEngine = keepingVoiceNoteEngine
        keepingVoiceNoteEngine = false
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
        guard wasKeepingVoiceNoteEngine || microphone.needsSessionChange(route: route, usesBluetoothInput: usesBluetoothInput) else { return }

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

    func prepareInputAfterWait(
        _ result: MicrophoneWait, microphone: AudioInputPreference, ownsSession: () -> Bool
    ) async throws -> Bool {
        let session = AVAudioSession.sharedInstance()
        return try await result.prepareForRecording(
            microphone: microphone,
            inputs: {
                if result == .timedOut && microphone == .bluetooth && session.preferredInput != nil { return [] }
                return session.currentRoute.inputs.map(\.portType)
            },
            resetInput: {
                try session.setPreferredInput(nil)
                if microphone == .bluetooth { try self.restoreStandbyCategory() }
            },
            ownsSession: ownsSession,
            deactivate: deactivateSession
        )
    }

    /// A zero-sample failure can still have the capture flag set after the restart.
    func stopFailedCapture() {
        if isRecording { _ = collectSamples() }
    }

    /// Background category changes can fail (#925). Switch off the HFP route in place
    /// and keep the category until the queue drains or the app returns to the foreground.
    func keepEngineForVoiceNotes(
        inputs: [AVAudioSession.Port],
        currentInputs: @escaping () -> [AVAudioSession.Port],
        request: (AVAudioSession.Port?) throws -> Void
    ) {
        guard !keepingVoiceNoteEngine else { return }
        cancelIdleRelease()
        keepingVoiceNoteEngine = true
        let standby = inputs.contains(.builtInMic) ? .builtInMic : inputs.first { $0 != .bluetoothHFP }
        do {
            try request(standby)
        } catch {
            logMicrophone("voiceNoteRouteFailed", DictationFailureMessage.diagnostic(for: error))
            return releaseBluetoothSession(after: "voiceNoteRouteFailed")
        }
        // A new start or a drained queue cancels this check before reusing the session.
        voiceNoteRouteCheck = Task { [weak self] in
            let result = await MicrophoneWait.waitForStandby(
                ownsSession: { self?.keepingVoiceNoteEngine == true }, inputs: currentInputs)
            guard result == .timedOut, !Task.isCancelled, let self, !self.isRecording else { return }
            self.releaseBluetoothSession(after: "voiceNoteRouteTimeout")
        }
    }

    /// A hardware format change can stop the engine even though the session stayed active.
    func resumeVoiceNoteEngineIfNeeded() {
        guard keepingVoiceNoteEngine, sessionConfigured, !isEngineRunning, !isRecording else { return }
        do {
            try warmUp(forVoiceNote: true)
        } catch {
            logMicrophone("voiceNoteResumeFailed", DictationFailureMessage.diagnostic(for: error))
        }
    }

    func leaveBluetoothInput(after event: String, forVoiceNote: Bool) {
        guard usesBluetoothInput else { return }

        guard UIApplication.shared.applicationState == .active else {
            guard forVoiceNote else { return releaseBluetoothSession(after: event) }
            let session = AVAudioSession.sharedInstance()
            let inputs = session.availableInputs ?? []
            keepEngineForVoiceNotes(inputs: inputs.map(\.portType), currentInputs: {
                let route = session.currentRoute
                guard !route.outputs.contains(where: { $0.portType == .bluetoothHFP }) else { return [] }
                return route.inputs.map(\.portType)
            }, request: { port in
                try session.setPreferredInput(inputs.first { $0.portType == port })
            })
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

    /// Tell both recording screens which microphone records (#1327). Again at each route change:
    /// a headset can leave, or its link come up, while dictating.
    func publishMicrophoneInUse() {
        let input = AVAudioSession.sharedInstance().currentRoute.inputs.first
        MicrophoneInUse.publish(input.map {
            MicrophoneInUse.name(
                portType: $0.portType.rawValue, portName: $0.portName, deviceModel: UIDevice.current.model)
        }, in: AppGroup.defaults)
    }

    /// Log how long the engine took to start and to deliver its first samples: with the
    /// session's own `sessionTiming`, that splits a slow Bluetooth start into its phases (#1327).
    /// `engineMs` is this attempt's, the other times count from the dictation's first start.
    func logBluetoothStart(from started: TimeInterval, attempt: Int) {
        if attempt == 1 { bluetoothDictationStarted = usesBluetoothInput ? started : nil }
        guard let dictationStarted = bluetoothDictationStarted else { return }
        let engineMs = Self.ms(started)
        let epoch = recordingEpoch
        Task { [weak self] in
            let outcome = await FirstSampleProbe.wait(
                samples: { self?.currentSampleCount ?? 0 },
                isStillThisRecording: { self?.isRecording == true && self?.recordingEpoch == epoch },
                elapsedMs: { Self.ms(dictationStarted) }
            )
            switch outcome {
            case let .live(samples, elapsedMs):
                self?.logMicrophone("microphoneLive", "attempt=\(attempt) engineMs=\(engineMs) "
                    + "firstSamplesMs=\(elapsedMs) samples=\(samples)")
            case let .timedOut(elapsedMs):
                self?.logMicrophone("microphoneSilent", "stage=waiting attempt=\(attempt) "
                    + "engineMs=\(engineMs) waitedMs=\(elapsedMs)")
            case .abandoned:
                break
            }
        }
    }

    /// The silence `AudioFlowCheck` acts on. It comes before the probe's deadline, and the
    /// restart ends the probe, so without this line a silent dictation left no trace (#1327).
    func logBluetoothSilence(_ silence: AudioFlowCheck.Silence, attempt: Int) {
        guard let bluetoothDictationStarted else { return }
        logMicrophone("microphoneSilent", "stage=\(silence.rawValue) attempt=\(attempt) "
            + "waitedMs=\(Self.ms(bluetoothDictationStarted)) \(routeStateDescription())")
    }

    func logSessionTiming(purpose: AudioSessionPurpose, started: TimeInterval, category: TimeInterval, active: TimeInterval) {
        logMicrophone("sessionTiming", "purpose=\(purpose.rawValue) "
            + "categoryMs=\(Self.ms(started, category)) activeMs=\(Self.ms(category, active)) inputMs=\(Self.ms(active))")
    }

    private static func ms(_ from: TimeInterval, _ to: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Int {
        Int((to - from) * 1000)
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
